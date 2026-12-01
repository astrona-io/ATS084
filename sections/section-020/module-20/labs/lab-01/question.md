# Verify Services Without kube-proxy

The cluster has no kube-proxy: Cilium serves every Service with eBPF programs. The team needs the `probe` pods in `starfleet-084-020-02-01` on a node port, and a record that proves which component serves Services.

1. Create a NodePort Service `probe-node` in `starfleet-084-020-02-01` that selects the `probe` pods, listens on TCP port 9898, forwards to container port 9898 and uses node port 30081.
2. Make sure `shuttle` reaches `probe-node` at `http://<node address>:30081/healthz` through the InternalIP address of each node, and that the Cilium agent lists the node port 30081 frontend.
3. Create the ConfigMap `datapath-report` in `starfleet-084-020-02-01` with the keys `kube-proxy-pods` (the number of pods with the label `k8s-app=kube-proxy` in `kube-system`), `cilium-agents-ready` (the ready pods of the DaemonSet `cilium`) and `kube-proxy-replacement` (the first word after `KubeProxyReplacement:` in `cilium-dbg status`).

Do not install kube-proxy, and do not change the Cilium installation, the Deployment `probe` or the Service `probe`.
