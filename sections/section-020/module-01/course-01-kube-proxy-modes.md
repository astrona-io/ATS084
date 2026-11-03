---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# The kube-proxy Modes

Service load balancing needs a decision made for every new connection, and the decision must happen in the kernel, because a user-space program cannot forward every packet at wire speed. kube-proxy solves this by writing rules once and letting the kernel apply them. This part describes what kube-proxy reads, the three rule back ends and the structure that each one builds.

## What kube-proxy does

kube-proxy runs as a DaemonSet in `kube-system`, with one Pod on every node. It uses the host network and runs with privileges, because it changes kernel rules. It watches the API server for Services, EndpointSlices and, in newer releases, node information. For every change it computes the full set of rules that the node needs and applies the difference.

kube-proxy handles Services of all types on its node: cluster IPs, node ports, external IPs and load balancer addresses. It does not create Pod networking. It does not run a DNS server. It does not enforce NetworkPolicy. Those jobs belong to the network plugin and to CoreDNS.

```mermaid
flowchart LR
    A["API server"] -->|"watch Services and EndpointSlices"| K["kube-proxy on a node"]
    K -->|"write rules"| N["Kernel packet rules"]
    P["Packet to a cluster IP"] --> N
    N -->|"DNAT to a Pod IP"| D["Pod"]
```

## iptables mode

iptables is the classic back end. kube-proxy creates chains in the `nat` table. The chain `KUBE-SERVICES` is the entry point. For each Service port it holds one rule that matches the cluster IP, the protocol and the port, and it jumps to a chain named `KUBE-SVC-` followed by a hash. That chain holds one rule for each endpoint. Each rule uses the `statistic` match with a probability, so the first endpoint takes a share, the next takes a share of the rest, and the last takes what remains. This gives a random, close to even spread.

Each rule jumps to a chain named `KUBE-SEP-` followed by a hash, which stands for one Service endpoint. That chain performs the DNAT to the Pod address and port. A separate `KUBE-NODEPORTS` chain handles node ports, and `KUBE-MARK-MASQ` marks packets that need source translation.

The cost of iptables is that rules form a list.

The kernel checks them in order, so the time to match a packet grows with the number of Services. An update also rewrites the whole table in older designs, which is slow on clusters with thousands of Services.

## IPVS mode

IP Virtual Server (IPVS) is a layer 4 load balancer in the Linux kernel. In this mode kube-proxy creates one virtual server for each Service port, with the cluster IP as its address, and it adds one real server for each endpoint. IPVS stores them in a hash table, so the lookup time does not grow with the number of Services. IPVS offers several scheduling algorithms, such as round robin, least connections and source hashing, and kube-proxy sets the one in its configuration.

kube-proxy still uses iptables or ipset for a few jobs, such as masquerade marks. It also creates a dummy interface named `kube-ipvs0` and binds the cluster IPs to it, so the kernel accepts packets for those addresses. This mode needs the IPVS kernel modules on the node. Kubernetes has deprecated it in favour of nftables, so new clusters should not choose it.

## nftables mode

nftables is the successor of iptables in the kernel. kube-proxy in nftables mode creates its own table, named `kube-proxy`, and it uses maps and sets instead of long chains. A map lookup finds the Service from the destination address and port in one step, and a second map selects the endpoint. Updates change only the entries that changed, so they are fast and atomic.

The mode is available in Kubernetes 1.31 and later and needs a kernel of version 5.13 or newer. The playground uses this mode, so you can read the table directly.

| Mode | Where Service rules live | Lookup cost | Notes |
| --- | --- | --- | --- |
| iptables | `nat` chains `KUBE-SERVICES`, `KUBE-SVC-*`, `KUBE-SEP-*` | Grows with the number of Services | Default on many clusters |
| IPVS | IPVS virtual servers and a `kube-ipvs0` interface | Hash table, constant | Deprecated, needs kernel modules |
| nftables | Table `kube-proxy` with maps and sets | Map lookup, constant | Needs kernel 5.13 or newer |

## Try it

Read the mode and the Pods of kube-proxy.

<!-- astrona:playground:renew -->

```sh
kubectl -n kube-system get daemonset kube-proxy
kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -n 'mode'
```

The DaemonSet shows one Pod for each node. The second command prints the `mode` line of the kube-proxy configuration file. Now look at the rules inside one node container. The node is a container of the container engine, so use the engine command that matches your setup. The name below comes from the playground name.

```sh
docker exec astro-ats-084-playground-020-01-control-plane nft list tables
```

The list contains a table that belongs to kube-proxy. If you use Podman, replace `docker` with `podman`. Only run commands against node containers of this playground.

## Why the mode matters

The mode changes how you debug. In iptables mode you read chains with `iptables-save`. In nftables mode you read tables with `nft`. In IPVS mode you use `ipvsadm`. The Service behaviour that clients see does not change, so an application never learns which mode runs. The performance and the update speed do.

All three modes keep one rule set per node, which they compute from the same API objects. They give the same answer to the question where a connection to a cluster IP goes.

## How the even spread is computed

The iptables rules cannot count connections, so they use probabilities. With three endpoints, the first rule matches with a probability of one third. If it does not match, the second rule matches with a probability of one half, and the last rule matches every packet that is left. Each endpoint ends up with one third of the new connections.

The choice happens once for each new connection. The kernel stores the result in the connection tracking table, so later packets of the same connection follow it. The spread is therefore a spread of connections and not of requests. A client that keeps one connection open, such as a gRPC client, sends all its requests to one Pod.

## Node ports and external traffic

For node ports, kube-proxy adds rules that match the node port on the node addresses. By default the rules accept any local address of the node. The field `nodePortAddresses` in the kube-proxy configuration limits this to chosen address ranges, which is useful when a node has a public and a private interface.

When a connection enters at a node and leaves to a Pod on another node, the node also rewrites the source address to its own address, so the reply returns through the same node. kube-proxy marks such packets in `KUBE-MARK-MASQ` and a later rule applies the masquerade. The same rule is skipped when the traffic policy of the Service is `Local`.

## What kube-proxy does not do

kube-proxy has no view of which connections are healthy. It uses the ready endpoints from the slices, and it depends on the readiness probes of the Pods for that. It does not retry a connection to another Pod when the first Pod refuses it. The client sees the error.

kube-proxy also does not balance by load. It does not know the CPU use of a Pod or the number of open connections, except in IPVS mode with a scheduler that counts connections.

## Common pitfalls

> [!WARNING]
> Editing rules by hand on a node does not last. kube-proxy owns its chains and tables and rewrites them on the next sync. Also, a rule that exists in the kernel proves nothing about the Service object: always read the EndpointSlice first and then the rules.
