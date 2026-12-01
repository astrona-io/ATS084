---
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Starting Environment

The cluster is a two-node kind cluster (Kubernetes v1.37.0) created without the default network plugin and without kube-proxy. Cilium 1.21.0-pre.4 is the network plugin and runs with `kubeProxyReplacement: true`, so its eBPF programs serve every Service. The Cilium agent runs as the DaemonSet `cilium` in `kube-system`; its container `cilium-agent` contains the `cilium-dbg` tool. Hubble Relay and Hubble UI run in `kube-system`; the **Hubble UI** browser tab shows the flows of both nodes.

The namespace `starfleet-084-020-02-01` runs the Deployment `probe` with two replicas (label `app: probe`, HTTP on TCP port 9898, health path `/healthz`), the ClusterIP Service `probe` on port 9898, and the client pod `shuttle`, which has `curl`. No NodePort Service and no ConfigMap `datapath-report` exist.
