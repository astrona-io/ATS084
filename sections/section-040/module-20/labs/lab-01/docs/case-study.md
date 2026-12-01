---
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Starting Environment

The cluster is a two-node kind cluster running Kubernetes 1.37 with its default network plugin. kube-proxy runs in iptables mode on both nodes. The namespace `starfleet-084-040-02-01` runs the Deployment `probe` with one replica: a podinfo HTTP server in the container `probe`, with the label `app: probe` and container port 9898. The Service `probe` sends its port 9898 to that pod. The namespace also runs the client pod `shuttle` with `curl`.

The `probe` pod has no ephemeral containers, and no ConfigMap `evidence` exists.
