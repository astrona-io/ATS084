---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Replacing kube-proxy With eBPF

A cluster with thousands of Services spends effort on rule lists that kube-proxy rewrites, and every packet of a connection still passes through netfilter. An eBPF data path can serve Services with hash table lookups at earlier points in the kernel. This part explains how Cilium does it, how to build a cluster without kube-proxy and how to check that the replacement works.

## What eBPF adds

eBPF programs run inside the kernel at defined hooks. The kernel verifier checks every program before it loads, so a program cannot crash the kernel. Programs keep state in maps, which are kernel data structures such as hash tables that user-space programs can also read and write.

Cilium loads programs at two kinds of hooks. A socket hook runs when an application calls `connect()`. A traffic control (tc) hook runs on a network interface when a packet arrives or leaves. For Services, the maps hold the Service frontends and their backends. Cilium agents fill the maps from the same Services and EndpointSlices that kube-proxy reads.

## Socket-level load balancing

For traffic from a Pod to a cluster IP, Cilium can choose the backend at the `connect()` call. The program replaces the destination of the socket with the address of a backend Pod before the first packet exists. After that, packets carry the Pod address from the start, so no per-packet translation and no connection tracking entry for the translation are needed.

```mermaid
flowchart LR
    A["Application connect() to cluster IP"] --> B["Socket hook program"]
    B -->|"map lookup: frontend to backends"| C["Socket now targets a Pod IP"]
    C --> D["Packets go directly to the Pod"]
```

This works for connections that start inside the Pods of the cluster. For traffic from outside, such as a node port connection, Cilium uses the tc hook on the network device, performs the translation there and forwards the packet.

## Building a cluster without kube-proxy

Replacement needs two decisions at install time. First, kube-proxy must not run, because two components would write competing rules. In kind this is the setting `kubeProxyMode: none`, which the playground uses, and with kubeadm it is `--skip-phases=addon/kube-proxy`.

Second, Cilium needs to reach the API server without a Service, because the Service for the API server (`kubernetes`, in the `default` namespace) does not work before Cilium itself runs. The Helm values `k8sServiceHost` and `k8sServicePort` give it a direct address.

```sh
helm upgrade --install cilium ./cilium-1.20.2.tgz --namespace kube-system \
  --set kubeProxyReplacement=true \
  --set k8sServiceHost=<API_SERVER_HOST> \
  --set k8sServicePort=6443
```

The value of `kubeProxyReplacement` is `true` for full replacement. The default is `false`, which gives only in-cluster load balancing of ClusterIP Services. With `true`, the agent stops at start when the kernel lacks a needed feature, which is better than a half-working cluster. The playground fills in the API server host from the name of the control-plane node container.

## Try it

Check that the replacement is active. The agent has a command-line tool named `cilium-dbg`.

<!-- astrona:playground:renew -->

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg status --verbose
```

Look for the line that starts with `KubeProxyReplacement`. It shows whether the feature is on and lists the devices that Cilium watches. Next, list the Services that Cilium knows.

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg service list
```

The list shows each frontend address with its backend addresses. Find the cluster IP of `probe` and confirm that its backends match the Pod addresses of the EndpointSlice. Finally, call the Service from `shuttle`.

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
```

A `200` answer proves that Services work with no kube-proxy in the cluster. Confirm the absence of kube-proxy with `kubectl -n kube-system get daemonset`.

## Node ports without kube-proxy

With replacement on, Cilium also serves node ports and external addresses. It attaches programs to the node network devices and translates a packet for a node port to a backend Pod. The Service objects are the same as before, and the learner does not change anything in the manifest.

```sh
kubectl -n starfleet expose deployment probe --name=probe-node --type=NodePort --port=9898
kubectl get nodes -o wide
```

Read the node IP address and the node port, and call `http://<NODE_IP>:<NODE_PORT>/healthz` from `shuttle`. The call reaches a `probe` Pod through the eBPF programs.

## What you gain and what you give up

You gain lookups that do not grow with the number of Services, socket-level load balancing without per-packet translation, and one component that provides Services and policy. You give up the ability to read Service rules with `iptables-save` or `nft`. Debugging uses `cilium-dbg` and the eBPF maps instead.

You also depend on the kernel. A kernel that is too old cannot run the programs. The environment must meet the documented kernel version of the plugin.

## Checking that no iptables Service rules remain

kube-proxy leaves rules behind when it is removed from a running cluster. A new cluster that never ran kube-proxy has none. On such a node, a search of the nat table for the kube-proxy chain names finds nothing.

```sh
docker exec astro-ats-084-playground-020-02-worker sh -c 'iptables-save 2>/dev/null | grep -c KUBE-SVC'
```

The count should be `0`. Cilium may still add its own chains for other features, and those have different names. If the count is higher than zero on a cluster that you converted, remove the leftover rules with `kube-proxy --cleanup` on each node or restart the nodes.

## Failure modes

When the agent of one node is down, the programs it loaded stay in the kernel and keep forwarding, but changes to Services and endpoints do not reach that node until the agent returns. When the agent starts and finds missing kernel features, it exits with an error that names the feature, and the Pod restarts in a loop. Read the agent log in that case.

Mixed clusters are a source of confusion. If one node still runs kube-proxy and the others run Cilium replacement, the same Service is served by two designs, and a fault can appear on one node only.

## Common pitfalls

> [!WARNING]
> Leaving kube-proxy running while replacement is on gives two components that both handle Services. Remove kube-proxy and its rules. Also, do not set `k8sServiceHost` to a Service name: before Cilium runs, the Service address does not work, so use a node address or a name that resolves outside the cluster.
