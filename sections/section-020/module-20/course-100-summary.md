# Summary

The Kubernetes network model fixes the result: every pod has its own address, pods reach each other without address translation, and every Service works. It leaves the work to a Container Network Interface (CNI) plugin and, for Services, to kube-proxy or to the plugin itself. The container runtime calls the plugin with `ADD` when a pod starts and with `DEL` when it stops, finds it through the configuration in `/etc/cni/net.d` and the binaries in `/opt/cni/bin`, and the plugin creates the interface, assigns the address and connects the pod.

Plugins differ in how they connect nodes and what else they do. Flannel uses a VXLAN overlay and does not enforce NetworkPolicy. Calico routes pods, can share routes with BGP, enforces policy and can replace kube-proxy with its eBPF data plane. Cilium uses an eBPF data path, enforces policy by identity, shows flows through Hubble and can replace kube-proxy. kindnet is the small default plugin of kind test clusters. Changing the plugin of a running cluster is a migration, not a setting.

Cilium serves Services from eBPF maps that its agent fills from the same Services and EndpointSlices that kube-proxy reads. For connections from pods, Socket LB chooses the backend at the `connect()` call, so the packets carry the pod address from the start; `socketLB.hostNamespaceOnly` moves pod traffic back to translation at the tc hook when a workload needs the original cluster IP. Node port and other outside traffic is translated at the tc hook of the node device. A cluster without kube-proxy is built without the kube-proxy add-on, and the agent gets a direct API server address through `k8sServiceHost` and `k8sServicePort`.

You prove the replacement with the `KubeProxyReplacement` line of `cilium-dbg status`, the frontends in `cilium-dbg service list`, the kernel maps in `cilium-dbg bpf lb list`, and a request that succeeds while no kube-proxy pod and no `KUBE-SVC` chain exist. `hubble observe` in an agent shows the flows of its node, and a cluster-wide or browser view needs Hubble Relay and Hubble UI. All of these tools talk to one agent, so a fault on one node is read on that node.

<!-- astrona:playground:destroy -->
