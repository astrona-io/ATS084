# CNI Plugins And kube-proxy Replacement

kube-proxy is one way to serve Services, and it is not the only one. A network plugin that runs its own datapath in the kernel can serve Services by itself, and then the cluster needs no kube-proxy at all. The Kubernetes network model fixes the result, that every pod has an address and every Service works, but each cluster chooses the components that do the work.

This module explains what a Container Network Interface (CNI) plugin is responsible for, how common plugins differ, and how Cilium replaces kube-proxy with eBPF programs. eBPF is a Linux kernel feature that runs small, verified programs at hooks inside the kernel.

## What you will learn

After this module, you can:

- state what a CNI plugin does when a pod starts and stops, and what it never does;
- compare Flannel, Calico, Cilium and kindnet by how they connect pods, enforce policy and serve Services;
- explain how socket-level load balancing and the programs on the network devices serve a Service without kube-proxy;
- check that kube-proxy replacement is active with `cilium-dbg status`, `cilium-dbg service list` and `cilium-dbg bpf lb list`;
- serve a NodePort Service on a cluster with no kube-proxy and watch its flows with `hubble observe`.

## How the module is laid out

**CNI Plugins Compared** describes the contract between the container runtime and a plugin, the three common ways to connect nodes, and the plugins you meet most often. **Replacing kube-proxy With eBPF** shows how Cilium serves Services from eBPF maps, how a cluster without kube-proxy is built, and how to prove that the replacement works. A lab follows it, in which you expose a Service on a node port and record which component serves it.

## Before you start

You should know what kube-proxy does: it watches Services and EndpointSlices and writes packet rules on every node. An EndpointSlice is the object that lists the addresses of the pods behind a Service. You should be able to use `kubectl get`, `kubectl apply` and `kubectl exec`.

## Your playground

Your playground is a `kind` cluster with one control-plane node and one worker. It runs Kubernetes v1.37 with no default network plugin and no kube-proxy. The playground installs Cilium 1.21.0-pre.4 with Helm, with kube-proxy replacement, Hubble Relay and Hubble UI turned on. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | A small web server (podinfo) that listens on port 9898 |
| `starfleet` | `probe` Service | Port 9898, forwards to port 9898 of the `probe` pods |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |
| `kube-system` | `cilium` DaemonSet | The Cilium agent on every node, with the `cilium-dbg` and `hubble` tools |
| `kube-system` | `hubble-relay` and `hubble-ui` Deployments | Hubble Relay collects the flows of every node; Hubble UI shows them in the **Hubble UI** browser tab |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
