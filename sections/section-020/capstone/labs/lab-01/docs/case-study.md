---
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Starting Environment

The cluster is a two-node kind cluster (Kubernetes v1.37.0) created without the default network plugin and without kube-proxy. Cilium 1.21.0-pre.4 is the network plugin and runs with `kubeProxyReplacement: true`. The Cilium agent runs as the DaemonSet `cilium` in `kube-system`; its container `cilium-agent` contains the `cilium-dbg` tool. Hubble Relay and Hubble UI run in `kube-system`; the **Hubble UI** browser tab shows the flows of both nodes.

The namespace `starfleet-084-020-cap` runs the Deployment `probe` with two replicas (label `app: probe`, HTTP on the container port named `http`, TCP 9898, health path `/healthz`) and the client pod `shuttle`, which has `curl`. The Service `probe` exists but selects `app: probe-api` and lists only port 80, so it has no endpoints. No Service `probe-node` and no ConfigMap `datapath-report` exist.
