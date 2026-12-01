---
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Starting Environment

The cluster is a two-node kind cluster (Kubernetes v1.37.0) with the default kind network plugin. kube-proxy runs as the DaemonSet `kube-proxy` in `kube-system`, one pod on each node, in iptables mode. It reads its settings from the file `config.conf` in the ConfigMap `kube-proxy`.

The namespace `starfleet-084-020-01-01` runs the Deployment `probe` with two replicas (label `app: probe`, HTTP on TCP port 9898, health path `/healthz`), the ClusterIP Service `probe` on port 9898, and the client pod `shuttle`, which has `curl`. No NodePort Service exists.
