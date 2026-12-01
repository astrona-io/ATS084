# The kube-proxy Modes

A Service sends each new connection to one of its pods, and that choice must happen in the kernel. A program in user space could not touch every packet fast enough. kube-proxy solves this by writing rules once and letting the kernel apply them to every packet. This page describes what kube-proxy reads, the three rule back ends it can use on Linux, and the structure that each one builds.

## What kube-proxy does

Start with the playground. kube-proxy runs as a DaemonSet in `kube-system`, so it has one pod on every node. List the pods with the node they run on:

```sh
kubectl -n kube-system get daemonset kube-proxy
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide
```

The DaemonSet wants one pod for each node, and the second list shows one pod on the control-plane node and one on the worker. kubeadm, the tool that kind uses to build the cluster, sets the label `k8s-app=kube-proxy` on these pods.

Each kube-proxy pod uses the network of its node and runs with privileges, because it changes kernel rules. It watches the API server for Services and EndpointSlices. An EndpointSlice is the object that lists the addresses and ports of the pods behind a Service. For every change, kube-proxy computes the full set of rules its node needs and applies the difference.

kube-proxy handles Services of every type on its node: cluster IPs, node ports, external IPs and load balancer addresses. It does not build the pod network, it does not run DNS and it does not enforce NetworkPolicy. The network plugin and CoreDNS own those jobs.

```mermaid
flowchart LR
    A["API server"] -->|"watch Services and EndpointSlices"| K["kube-proxy on a node"]
    K -->|"write rules"| N["Kernel packet rules"]
    P["Packet to a cluster IP"] --> N
    N -->|"DNAT to a pod IP"| D["Pod"]
```

Destination network address translation (DNAT) is the step in the diagram where the kernel replaces the destination address of the packet, the cluster IP, with the address of one pod.

## The three Linux modes

kube-proxy has three modes on Linux nodes. Each mode writes the same Service behaviour into a different part of the kernel, so the lookup cost and the debugging tools differ. The drawing shows how a packet to a cluster IP finds a pod in each mode.

![Diagram: how a packet to a cluster IP finds a pod in the iptables, IPVS and nftables modes of kube-proxy](images/kube-proxy-modes.svg)

The iptables mode walks a list of rules, while IPVS and nftables find the Service with one lookup in a hash table or a map.

### iptables mode

iptables is the classic back end, and it is still the default mode in Kubernetes v1.37. kube-proxy creates chains in the `nat` table. The chain `KUBE-SERVICES` is the entry point. For each Service port it holds one rule that matches the cluster IP, the protocol and the port, and that rule jumps to a chain named `KUBE-SVC-` followed by a hash.

The `KUBE-SVC-` chain holds one rule for each endpoint. Each rule uses the `statistic` match with a probability, which gives a random spread that is close to even. Each rule jumps to a chain named `KUBE-SEP-` followed by a hash, which stands for one Service endpoint and performs the DNAT to the pod address and port. A separate `KUBE-NODEPORTS` chain handles node ports, and `KUBE-MARK-MASQ` marks packets that need source address translation.

The cost of iptables is that the rules form a list. The kernel checks them in order, so the time to match a packet grows with the number of Services.

### IPVS mode

IP Virtual Server (IPVS) is a layer 4 load balancer inside the Linux kernel. In this mode kube-proxy creates one virtual server for each Service port, with the cluster IP as its address, and adds one real server for each endpoint. IPVS keeps them in a hash table, so the lookup time does not grow with the number of Services. IPVS offers scheduling algorithms such as round robin, least connections and source hashing, and kube-proxy uses the one in its configuration.

kube-proxy still uses iptables and ipset for a few jobs, such as masquerade marks. It also creates a dummy interface named `kube-ipvs0` and binds the cluster IPs to it, so the kernel accepts packets for those addresses. The node needs the IPVS kernel modules.

The IPVS mode has been deprecated since Kubernetes v1.37. The Kubernetes documentation says it will be disabled by default from v1.40, where the `KubeProxyIPVS` feature gate can turn it back on, and fully removed in v1.43. It never handled every Service edge case correctly. Use nftables mode instead, or iptables mode on a node whose kernel is too old for nftables.

### nftables mode

nftables is the successor of iptables inside the kernel. In nftables mode kube-proxy creates its own table, named `kube-proxy`, and uses maps and sets instead of long chains. One map lookup finds the Service from the destination address and port, and the chain of that Service picks an endpoint. Updates change only the entries that changed, so they are fast.

The nftables mode is generally available (GA), that is stable, since Kubernetes v1.33. It was alpha in v1.29 and beta in v1.31. It runs on Linux nodes only and needs a kernel of version 5.13 or newer. The playground runs this mode. Read the table from the kube-proxy pod on the worker, whose image contains the `nft` tool that the mode itself uses:

```sh
PROXY="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --field-selector spec.nodeName=astro-ats-084-playground-020-01-worker -o name)"
kubectl -n kube-system exec "$PROXY" -- nft list table ip kube-proxy | head -40
```

The first command stores the name of the kube-proxy pod on the worker node. The second prints the start of the IPv4 table, with its maps, sets and chains. Because the pod shares the network of its node, the table you read is the table of the worker node.

| Mode | Where Service rules live | Lookup cost | Status in v1.37 |
| --- | --- | --- | --- |
| iptables | `nat` chains `KUBE-SERVICES`, `KUBE-SVC-*`, `KUBE-SEP-*` | Grows with the number of Services | Default mode |
| IPVS | IPVS virtual servers and the `kube-ipvs0` interface | Hash table | Deprecated, needs kernel modules |
| nftables | Table `kube-proxy` with maps and sets | Map lookup | GA since v1.33, needs kernel 5.13 or newer |

## Choosing and setting the mode

kube-proxy reads its mode from the `--proxy-mode` command-line option or from the `mode` field of its configuration file. When neither sets a mode, kube-proxy uses the recommended default, which is `iptables` in v1.37. The Kubernetes documentation says that a future release will change the default to `nftables`. Set the mode explicitly on every cluster, so that an upgrade cannot change the back end without you noticing.

On a kubeadm cluster, kind included, the configuration file comes from the ConfigMap `kube-proxy` in `kube-system`. Print its `mode` line:

```sh
kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -n 'mode'
```

The `mode` line names `nftables`, the mode that the playground asked for. kube-proxy reads the file only when its pod starts, so a change to the ConfigMap needs a restart of the DaemonSet.

## Moving from iptables to nftables

The Service behaviour that clients see is the same in both modes, but a few details differ. Check each of them before you switch a cluster.

- **Node port addresses.** In iptables mode a node port answers on every local address of the node by default. nftables mode defaults to `--nodeport-addresses primary`, so a node port answers only on the primary IPv4 or IPv6 address of the node. Set an explicit range, for example `0.0.0.0/0`, to listen on all local IPv4 addresses.
- **Firewalls.** iptables mode adds a rule that accepts inbound traffic on each node port, in case a local firewall would block it. nftables mode adds nothing. If the node has a local firewall, open the node port range there yourself.
- **Long-lived connections.** Linux kernels before 6.1 have a bug that can reset long-lived TCP connections to Service addresses with "Connection reset by peer". iptables mode installs a workaround, and nftables mode does not by default. kube-proxy reports the metric `iptables_ct_state_invalid_dropped_packets_total`, which shows whether the cluster depends on the workaround. If it does, run kube-proxy with `--conntrack-tcp-be-liberal`.
- **Node ports on localhost.** iptables mode can serve a node port on `127.0.0.1`. In nftables mode this needs the `KubeProxyNFTablesLocalhostNodePorts` feature gate and `--nodeport-addresses` set to `primary,localhost`.

## How the even spread is computed

The iptables rules cannot count connections, so they use probabilities. With three endpoints, the first rule matches with a probability of one third. If it does not match, the second rule matches with a probability of one half, and the last rule matches every packet that is left. Each endpoint gets one third of the new connections. nftables mode reaches the same result with a random number and a map of endpoints.

The choice happens once for each new connection. The kernel stores the result in its connection tracking table, so the later packets of the same connection follow it. The spread is therefore a spread of connections, not of requests. A client that keeps one connection open, such as a gRPC client, sends all its requests to one pod.

## Node ports and source translation

For node ports, kube-proxy adds rules that match the node port on the node addresses that `nodePortAddresses` allows. This field of the kube-proxy configuration, or the `--nodeport-addresses` option, limits node ports to chosen address ranges. That is useful when a node has a public and a private interface.

When a connection enters at one node and goes to a pod on another node, the first node also rewrites the source address to its own address, so the reply returns through the same node. kube-proxy marks such packets and a later rule applies the masquerade. With `externalTrafficPolicy: Local`, kube-proxy sends outside traffic only to pods on the receiving node and skips this rewrite, so the pod sees the real client address.

## What kube-proxy does not do

kube-proxy has no view of which connections are healthy. It uses the ready endpoints from the EndpointSlices, and those depend on the readiness probes of the pods. It does not retry a connection on another pod when the first pod refuses it, so the client sees the error. It also does not balance by load: it does not know the CPU use of a pod, and only the IPVS mode with a scheduler such as least connections counts open connections.

## Common pitfalls

> [!WARNING]
> Rules that you edit by hand on a node do not last. kube-proxy owns its chains and tables and rewrites them on the next sync.
>
> A rule in the kernel proves nothing about the Service object. Read the EndpointSlice first and the rules second.
>
> A cluster that does not set its mode runs iptables today and may run nftables after an upgrade. Write the mode into the configuration, and check node ports and local firewalls before you switch to nftables.
