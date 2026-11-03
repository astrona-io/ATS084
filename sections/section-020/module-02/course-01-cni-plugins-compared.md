---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# CNI Plugins Compared

Kubernetes has no built-in Pod network. A fresh cluster has Pods that cannot get an address until a network plugin is installed, and the choice of the plugin decides how Services and policy work. This part explains the contract that every plugin follows and compares the plugins that you meet most often.

## The plugin contract

The Container Network Interface (CNI) is a specification. When the kubelet starts a Pod, the container runtime creates a network namespace for it and calls the plugin binary with the operation `ADD`. The plugin must create an interface in that namespace, give it an IP address and connect it to the Pod network. When the Pod stops, the runtime calls `DEL`, and the plugin removes the interface and frees the address. The runtime reads the plugin name from a file in `/etc/cni/net.d` and runs the binary from `/opt/cni/bin`.

The plugin also performs IP Address Management (IPAM). IPAM is the allocation of Pod addresses from a range. Many clusters give each node a slice of the Pod range, so the plugin allocates addresses from the slice of its node.

A plugin must satisfy the Kubernetes network rules: every Pod has its own address, and Pods reach each other without address translation. How it does this is its own choice.

## How plugins connect Pods

There are three common data path designs.

An overlay wraps the Pod packet in another packet and sends it to the node of the destination Pod. Virtual Extensible LAN (VXLAN) is the most common wrapper. An overlay works on any underlying network, but it adds a header to every packet and costs some performance.

Routing without a wrapper sends the Pod packet unchanged. The nodes need routes to each other's Pod ranges. These routes come from a static setup, from the cloud network, or from a routing protocol such as the Border Gateway Protocol (BGP).

A cloud-native design uses the addresses of the cloud network directly for Pods. The plugin then needs the cloud API, and Pods use the limited number of network interface addresses of each virtual machine.

## Common plugins

Flannel is a small plugin that focuses on the Pod network only. It gives each node a subnet and connects nodes with a VXLAN overlay by default. It does not enforce NetworkPolicy, so a cluster that needs policy must add another component.

Calico connects Pods with routing and can use BGP to share routes. It can also use an overlay (IP in IP or VXLAN). Calico enforces NetworkPolicy, and it has its own policy objects. Its data plane can be iptables, nftables or eBPF.

Cilium builds its data path with eBPF programs. It enforces policy by security identity instead of by address, and it can replace kube-proxy. It can use an overlay or native routing.

kindnet is the small plugin that the kind project installs by default. It sets up routes between the nodes of a kind cluster and is meant for testing, not for production.

| Plugin | Default way to connect nodes | NetworkPolicy | Can replace kube-proxy |
| --- | --- | --- | --- |
| Flannel | VXLAN overlay | No | No |
| Calico | Routing, optional BGP or overlay | Yes | Yes, with the eBPF data plane |
| Cilium | Overlay or native routing | Yes | Yes |
| kindnet | Routes between kind nodes | Depends on the release | No |

Check the documentation of the version you run before you rely on a feature, because plugins change their defaults between releases.

## Plugin and kube-proxy together

On a cluster with Flannel, kube-proxy handles Services and Flannel handles Pod connectivity. The two do not know each other. A Service packet is translated by kube-proxy rules, and then Flannel sends the translated packet to the Pod.

When a plugin takes over Services, the plugin and the kube-proxy rules must not both act on the same packet. The usual approach is to run the cluster without kube-proxy. With kubeadm you skip the kube-proxy add-on phase when you create the cluster.

## Try it

Read what the playground cluster uses. The cluster has no kube-proxy and Cilium is the plugin.

<!-- astrona:playground:renew -->

```sh
kubectl -n kube-system get daemonset
kubectl get nodes -o wide
```

The list of DaemonSets holds `cilium` and has no `kube-proxy`. Now read the CNI configuration that the plugin wrote on a node.

```sh
docker exec astro-ats-084-playground-020-02-worker ls /etc/cni/net.d
docker exec astro-ats-084-playground-020-02-worker ls /opt/cni/bin
```

The first directory holds the configuration file that the runtime reads. The second holds the plugin binaries. If you use Podman, replace `docker` with `podman`. Only use the node containers of this playground.

## Choosing a plugin

Choose by requirement. If you need NetworkPolicy, exclude a plugin that does not enforce it. If your network cannot carry routes between nodes, use an overlay. If you need to remove kube-proxy or want identity-based policy, look at a plugin with an eBPF data path. If you run on a cloud, check whether the cloud-native plugin of your provider fits your Pod count.

The next question is how an eBPF plugin serves a Service without any rules from kube-proxy.

## What a plugin does not do

A CNI plugin does not decide which Pods run on which node, because the scheduler does that. It does not create Services or DNS names. It does not set the Service address range, which belongs to the API server.

The plugin also does not control what runs inside the Pod. It sees the interface and the packets. For encryption of Pod traffic, some plugins offer an option, such as WireGuard or IPsec between nodes, and it is off by default.

## Reading plugin state on a node

Every plugin leaves traces on the node. The configuration file in `/etc/cni/net.d` names the plugin and holds its settings. The binaries in `/opt/cni/bin` are the executables that the runtime starts. The command `ip link` on the node lists the virtual interfaces, one for each Pod in most designs.

If a Pod stays in `ContainerCreating` and the events mention the network, the plugin is the first suspect. Read the events of the Pod, then the logs of the plugin Pod on that node.

## Common pitfalls

> [!WARNING]
> Changing the network plugin of a running cluster is a migration and not a setting. Pods keep the addresses and interfaces of the old plugin until they are recreated. Also, two plugins that both write files into `/etc/cni/net.d` conflict: the runtime uses the first file in alphabetical order.
