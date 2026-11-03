---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Summary

The Kubernetes network model fixes the result: every Pod has its own address, Pods reach each other without address translation and every Service works. It leaves the implementation to a CNI plugin and, for Services, to kube-proxy or to the plugin itself. The container runtime calls the plugin with `ADD` when a Pod starts and with `DEL` when it stops, and the plugin creates the interface, assigns the address and connects the Pod to the network.

## What you learned

Plugins differ in how they connect nodes and what else they enforce. Flannel uses a VXLAN overlay and does not enforce NetworkPolicy. Calico routes Pods, can share routes with BGP and enforces policy. Cilium uses an eBPF data path, enforces policy by identity and can replace kube-proxy. kindnet is a small plugin for test clusters. A change of plugin is a migration of the whole cluster.

An eBPF plugin serves Services with maps in the kernel. For connections from Pods it chooses the backend at the `connect()` call, so packets carry the Pod address from the start. For node ports and outside traffic it translates packets at the network device. A cluster without kube-proxy needs the kube-proxy phase skipped at creation, and the plugin needs a direct address for the API server because the Service for the API server does not work before the plugin runs.

You check the replacement with the agent status and the list of Services that the agent knows. You also confirm that no kube-proxy DaemonSet and no `KUBE-SVC` chains exist. Debugging moves from iptables or nftables rules to the tools of the plugin.

- A CNI plugin connects Pods and does not create Services.
- Running both kube-proxy and a replacement gives two components on the same packets.
- `kubeProxyReplacement=true` stops the agent when the kernel lacks a feature.
- The kernel version limits which plugins and modes can run.

<!-- astrona:playground:destroy -->
