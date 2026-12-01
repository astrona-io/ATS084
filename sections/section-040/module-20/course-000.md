# Packet And Node-Level Tools

Some Service faults do not show up in `kubectl get`. The Service, its EndpointSlice and the pods all look healthy, and the request still fails, or fails only from one node or for one client. To find these faults, you have to look where the traffic really passes: inside the network namespace of a pod, and on the node where kube-proxy has written its rules.

Keep one sentence in mind: choose the tool for the layer you suspect, and run it in the place where the traffic passes.

## What you will learn

After this module, you can:

- add an ephemeral debug container to a running pod and choose its image, target container and profile;
- start a debug pod on a node, reach the node's file system and commands, and remove the pod afterwards;
- read listening sockets, connections, addresses and routes with `ss`, `netstat` and `ip`;
- capture packets with `tcpdump` inside a pod and on a node, and tell where a packet was lost;
- follow the kube-proxy rules for a cluster IP with `iptables-save` or `nft list ruleset`, and read the connection tracking table with `conntrack`;
- explain why a pod can fail to reach itself through its own Service, and why `externalTrafficPolicy: Local` makes a Service answer on some nodes only.

## How the module is laid out

You start with **Debug Containers And Node Access**, which brings tools to a pod that has none and opens a shell on a node. **Reading Connections, Routes And Packets** then uses those shells to read sockets, routes and captured packets. **kube-proxy Rules And Traffic Policies** closes the module on the node: the chains kube-proxy writes for a Service, connection tracking, hairpin traffic and the `Local` traffic policies.

A lab follows the last part, so you can practise collecting evidence with these tools right away.

## Before you start

You should know how a Service sends traffic to ready pods through its EndpointSlice, and how to read a pod, a Service and an EndpointSlice with `kubectl`. You should be able to use `kubectl exec` and to read basic Linux network terms: an interface, an IP address, a route and a TCP port.

## Your playground

Your playground is a two-node kind cluster that runs Kubernetes v1.35 with the default network plugin and kube-proxy in iptables mode. The control-plane node does not run normal workloads, so every pod below runs on the worker node:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, one pod, label `app: probe` | podinfo, a small HTTP server on TCP port 9898 |
| `starfleet` | `probe` Service | Type `ClusterIP`, port 9898 to port 9898 of the `probe` pod |
| `starfleet` | `probe-edge` Service | Type `LoadBalancer` with `externalTrafficPolicy: Local`, same pod and port |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
