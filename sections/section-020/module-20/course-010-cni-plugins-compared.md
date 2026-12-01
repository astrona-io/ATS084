# CNI Plugins Compared

Kubernetes has no built-in pod network. In a fresh cluster, pods cannot get an address until a network plugin is installed, and the plugin you choose decides how pods connect, whether NetworkPolicy works and who serves Services. This page explains the contract that every plugin follows and compares the plugins you meet most often.

## Look at the playground first

The playground cluster runs Cilium and no kube-proxy. List the DaemonSets in `kube-system` and the nodes:

```sh
kubectl -n kube-system get daemonset
kubectl get nodes -o wide
```

The DaemonSet list holds `cilium` and has no `kube-proxy`. Both nodes are `Ready`, which the kubelet reports only after a network plugin has written its configuration on the node.

## The plugin contract

The Container Network Interface (CNI) is a specification for the call between a container runtime and a network plugin. When the kubelet starts a pod, the container runtime creates a network namespace for it and runs the plugin binary with the operation `ADD`. The plugin creates an interface in that namespace, gives it an IP address and connects it to the pod network. When the pod stops, the runtime runs the plugin with `DEL`, and the plugin removes the interface and frees the address. The specification also defines `CHECK`, which asks the plugin whether the network of a container is still as it set it up, along with `STATUS` and `GC` in its newer versions.

The runtime finds the plugin through files on the node. It reads the network configuration from `/etc/cni/net.d` and runs the binary with the plugin name from `/opt/cni/bin`. Look at both directories on the worker node of the playground. The nodes are containers; the commands use `podman`, and with Docker you write `docker` instead:

```sh
podman exec astro-ats-084-playground-020-02-worker ls /etc/cni/net.d
podman exec astro-ats-084-playground-020-02-worker ls /opt/cni/bin
```

The first directory holds the configuration file that the Cilium agent wrote when it started. The second holds the plugin binaries, including the one that file names.

The plugin also performs IP address management (IPAM), the allocation of pod addresses from a range. Many clusters give each node a slice of the pod range, so the plugin allocates addresses from the slice of its own node. The playground runs Cilium with `ipam.mode: kubernetes`, which takes the slice from the `podCIDR` field of each node object.

Whatever the plugin does inside, it must give the Kubernetes network model: every pod has its own address, and pods reach each other without address translation.

## How plugins connect nodes

Pods on different nodes need a path between them. There are three common designs, and each plugin supports one or more of them.

An overlay wraps the pod packet in another packet and sends it to the node of the destination pod. Virtual Extensible LAN (VXLAN) is the most common wrapper. An overlay works on any underlying network, but it adds a header to every packet and costs some performance.

Native routing sends the pod packet unchanged. Each node needs a route to the pod range of every other node. The routes come from a static setup, from the cloud network, or from a routing protocol such as the Border Gateway Protocol (BGP).

A cloud-native design gives pods addresses from the cloud network itself. The plugin then talks to the cloud API, and the number of pods per node is limited by the network interface addresses of each virtual machine.

## Common plugins

Flannel focuses on the pod network only. It gives each node a subnet and connects the nodes with a VXLAN overlay by default. It does not enforce NetworkPolicy, so a cluster that needs policy must add another component.

Calico connects pods with routing and can share routes with BGP. It can also use an overlay, IP in IP or VXLAN. Calico enforces NetworkPolicy and adds its own policy objects. Its data plane can be iptables, nftables or eBPF, and with the eBPF data plane it can replace kube-proxy.

Cilium builds its data path with eBPF programs. It enforces policy by security identity, a number that stands for a set of pod labels, instead of by address. It can use an overlay or native routing, and it can replace kube-proxy. Its observability layer, Hubble, shows the flows that the eBPF programs see.

kindnet is the small plugin that the kind project installs by default. It sets up routes between the nodes of a kind cluster and is meant for test clusters.

| Plugin | Default way to connect nodes | NetworkPolicy | Can replace kube-proxy |
| --- | --- | --- | --- |
| Flannel | VXLAN overlay | No | No |
| Calico | Routing, optional BGP or overlay | Yes | Yes, with the eBPF data plane |
| Cilium | Overlay or native routing | Yes | Yes |
| kindnet | Routes between kind nodes | Depends on the release | No |

Plugins change their defaults between releases. Check the documentation of the version you run before you rely on a feature.

## Plugin and kube-proxy together

On a cluster with Flannel, kube-proxy serves Services and Flannel connects the pods. The two do not know each other. kube-proxy rules translate the Service address to a pod address, and then Flannel carries the translated packet to the pod.

When a plugin takes over Services, the plugin and kube-proxy must not both act on the same packet. The usual approach is a cluster without kube-proxy. With kubeadm you skip the kube-proxy add-on when you create the cluster, and in kind you set `kubeProxyMode: none`, as the playground does.

## Choosing a plugin

Choose by requirement. If you need NetworkPolicy, rule out a plugin that does not enforce it. If your network cannot carry routes between the nodes, use an overlay. If you want to remove kube-proxy, need identity-based policy or want flow visibility, look at a plugin with an eBPF data path. On a cloud, check whether the cloud-native plugin of your provider fits your pod count.

## What a plugin does not do

A CNI plugin does not decide which pods run on which node; the scheduler does. It does not create Services or DNS names, and it does not set the Service address range, which belongs to the API server. It sees the pod interface and its packets, not what runs inside the pod. Some plugins can encrypt pod traffic between nodes, with WireGuard or IPsec, and that option is off by default.

## Reading plugin state on a node

Every plugin leaves traces on the node. The file in `/etc/cni/net.d` names the plugin and holds its settings, and the binaries in `/opt/cni/bin` are what the runtime starts. `ip link` on the node lists the virtual interfaces, one for each pod in most designs.

If a pod stays in `ContainerCreating` and its events mention the network, the plugin is the first suspect. Read the events of the pod, then the logs of the plugin pod on the same node.

## Common pitfalls

> [!WARNING]
> Changing the network plugin of a running cluster is a migration, not a setting. Pods keep the addresses and interfaces of the old plugin until they are recreated.
>
> Two plugins that both write files into `/etc/cni/net.d` conflict. The runtime uses the first file in alphabetical order.
>
> A plugin that does not enforce NetworkPolicy still lets the API server store policies. Nothing is blocked, and nothing warns you.
