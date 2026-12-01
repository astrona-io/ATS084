# Replacing kube-proxy With eBPF

A cluster with thousands of Services spends a lot of effort on the rule lists that kube-proxy writes, and every packet still passes through netfilter. An eBPF datapath serves Services with hash table lookups, and for traffic from pods it makes the choice before the first packet exists. This page explains how Cilium does that, how a cluster without kube-proxy is built, and how you prove that the replacement works.

## Prove that Services work without kube-proxy

Start with the result. The playground has no kube-proxy, yet the `probe` Service answers. Call it from `shuttle`, then list the DaemonSets in `kube-system`:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n kube-system get daemonset
```

The request prints `200`, and the DaemonSet list holds `cilium` and no `kube-proxy`. The Cilium agent, one pod per node, serves the Service.

## What eBPF adds

eBPF programs run inside the kernel at defined hooks. The kernel verifier checks each program before it loads, so a program cannot crash the kernel. Programs keep state in maps, kernel data structures such as hash tables that programs in user space can also read and write.

The Cilium agent watches the same Services and EndpointSlices that kube-proxy reads, and writes them into maps: each Service address and port is a frontend, and each pod address and port behind it is a backend. Cilium attaches programs at two kinds of hooks that read those maps. A socket hook runs when an application calls `connect()` or sends a UDP message. A traffic control (tc) hook runs on a network device when a packet arrives or leaves.

![Diagram: Cilium serves a Service at the socket hook for pod traffic and at the tc hook of the node device for node port traffic](images/socket-lb-and-tc.svg)

Traffic from a pod is redirected once, at the socket, while traffic from outside the cluster is translated packet by packet at the network device of the node.

## Socket-level load balancing

For a connection from a pod to a cluster IP, Cilium chooses the backend at the `connect()` call. The program replaces the destination of the socket with the address of a backend pod before the first packet exists. The application still believes it talks to the Service address, but the packets carry the pod address from the start, so no per-packet translation happens lower down. Cilium calls this feature Socket LB.

Some workloads need the original cluster IP inside the pod, for example a service mesh sidecar that redirects traffic by Service address. The Helm value `socketLB.hostNamespaceOnly=true` limits socket load balancing to the host network namespace, and pod traffic then falls back to translation at the tc hook of the pod interface.

For traffic from outside, such as a connection to a node port, there is no socket of the cluster to hook. Cilium uses the tc hook on the network device of the node: the program translates the destination to a backend and forwards the packet.

## Building a cluster without kube-proxy

Replacement needs two decisions when the cluster is built. First, kube-proxy must not run, because two components would handle the same packets. In kind this is the setting `kubeProxyMode: none`, which the playground uses. With kubeadm you skip the phase `addon/kube-proxy` when you run `kubeadm init`.

Second, Cilium must reach the API server without a Service. The `kubernetes` Service in the `default` namespace does not work until Cilium itself runs. The Helm values `k8sServiceHost` and `k8sServicePort` give the agent a direct address. The playground installs the chart with a command of this form, with `<API_SERVER_HOST>` set to the name of the control-plane node container:

```sh
helm upgrade --install cilium ./cilium-1.21.0-pre.4.tgz --namespace kube-system \
  --set kubeProxyReplacement=true \
  --set k8sServiceHost=<API_SERVER_HOST> \
  --set k8sServicePort=6443
```

`kubeProxyReplacement=true` turns full replacement on: cluster IPs, node ports, external IPs and load balancer addresses. With the Helm default, `false`, Cilium only load-balances ClusterIP Services per packet inside the cluster, and kube-proxy must serve everything else. With `true`, the agent stops at start when the kernel lacks a needed feature, which is better than a half-working cluster.

## Check the agent status

The agent has a command-line tool named `cilium-dbg`. Read the status of the agent with full details:

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg status --verbose
```

Find the line that starts with `KubeProxyReplacement:`. Its first word is the status, and it lists the network devices that Cilium attached to. The block `KubeProxyReplacement Details` below it shows whether Socket LB is enabled, the protocols, and the backend selection method. `daemonset/cilium` picks one agent pod; to read a specific node, name the agent pod on that node.

## List the Services and the maps

The agent keeps its own view of every Service. List it:

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg service list
```

Each entry is a frontend, an address and port with its type, such as `ClusterIP` or `NodePort`, followed by its backends. Find the cluster IP of `probe` and compare its backends with the endpoint addresses of the EndpointSlice:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}'
```

`cilium-dbg service list` shows what the agent wants. `cilium-dbg bpf lb list` reads the eBPF load balancer maps in the kernel directly, which is what the programs actually use:

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg bpf lb list
```

The two views must agree. A frontend in the service list that is missing from the map means the agent has not programmed the kernel of that node. Options such as `--frontends` and `--backends` limit the output to one part of the map.

## Serve a node port without kube-proxy

With replacement on, Cilium also serves node ports. The Service object is the same as on any other cluster; only the component that serves it changes. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30080
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

Read the InternalIP addresses of the nodes, then call the node port from `shuttle` on each address. Replace `<NODE_IP>` with an address:

```sh
kubectl get nodes -o wide
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://<NODE_IP>:30080/healthz
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg service list | grep 30080
```

Each address answers with `200`, and the service list shows `NodePort` frontends on port 30080 that lead to the `probe` pods.

## Watch the flows with Hubble

Hubble is the observability layer of Cilium. Its server runs inside each agent and records the flows that the eBPF programs see: source, destination, verdict and the Service that translated them. The agent container also holds the `hubble` command-line tool, which reads the flows of its own node. Send a request, then read the last flows of the `starfleet` namespace:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- hubble observe --namespace starfleet --last 20
```

Each line is one flow event, with the source and destination pods and a verdict such as `FORWARDED`. Because the command talks to one agent, it shows flows of one node only. A cluster-wide view needs Hubble Relay, which collects the flows of every agent, and a browser view needs Hubble UI, which reads from Hubble Relay. The playground installs both with the Helm values `hubble.relay.enabled=true` and `hubble.ui.enabled=true`. Open the **Hubble UI** tab, pick the `starfleet` namespace and send the request again: the page shows a service map of the namespace and the list of flows of both nodes. Options such as `--pod` and `--verdict DROPPED` narrow the output when you look for a fault.

## What you gain and what you give up

You gain lookups that do not grow with the number of Services, socket-level load balancing without per-packet translation, flow visibility, and one component that serves Services and enforces policy. You give up reading Service rules with `iptables-save` or `nft`: debugging moves to `cilium-dbg` and Hubble. You also depend on the kernel, which must meet the version that the Cilium release documents.

A cluster that never ran kube-proxy has no kube-proxy rules. Count the `KUBE-SVC` chains on the worker node; the node is a container, and with Docker you write `docker` instead of `podman`:

```sh
podman exec astro-ats-084-playground-020-02-worker sh -c 'iptables-save 2>/dev/null | grep -c KUBE-SVC'
```

The count is `0`. Cilium may add its own chains for other features, with other names. On a cluster that you converted from kube-proxy, a count above zero means leftover rules; remove them with `kube-proxy --cleanup` on each node, or restart the nodes.

## Failure modes

When the agent on one node is down, the programs it loaded stay in the kernel and keep forwarding, but changes to Services and endpoints no longer reach that node. When the agent starts and finds a missing kernel feature, it exits with an error that names the feature, and the pod restarts in a loop; read the agent log.

A mixed cluster is a source of confusion. If one node still runs kube-proxy and the others run Cilium replacement, the same Service is served by two designs, and a fault can appear on one node only.

## Common pitfalls

> [!WARNING]
> Leaving kube-proxy running while replacement is on gives two components that handle the same packets. Remove kube-proxy and its rules.
>
> Do not set `k8sServiceHost` to a Service name. Before Cilium runs, no Service works; use a node address or a name that resolves outside the cluster.
>
> `cilium-dbg` and `hubble observe` run against one agent. When a fault appears on one node only, exec into the agent pod on that node.
