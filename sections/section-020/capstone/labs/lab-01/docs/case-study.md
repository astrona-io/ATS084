---
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Starting Environment

The cluster is a two-node kind cluster (Kubernetes v1.35.0) created without the default network plugin and without kube-proxy. Cilium 1.20.2 is the network plugin and runs with `kubeProxyReplacement: true`. The Cilium agent runs as the DaemonSet `cilium` in `kube-system`; its container `cilium-agent` contains the `cilium-dbg` tool.

The namespace `starfleet-084-020-cap` runs the Deployment `probe` with two replicas (label `app: probe`, HTTP on the container port named `http`, TCP 9898, health path `/healthz`) and the client pod `shuttle`, which has `curl`. The Service `probe` exists but selects `app: probe-api` and lists only port 80, so it has no endpoints. No Service `probe-node` and no ConfigMap `datapath-report` exist.
