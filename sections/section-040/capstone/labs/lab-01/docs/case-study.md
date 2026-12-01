---
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Starting Environment

The cluster is a two-node kind cluster running Kubernetes 1.37 with its default network plugin. kube-proxy runs in iptables mode on both nodes. The namespace `starfleet-084-040-cap` runs the Deployments `shipping` (two replicas), `inventory` and `returns` (one replica each). Every pod runs podinfo, a small HTTP server, on TCP port 9898 with a readiness probe on `/readyz`, and carries the label `app: <name>`. Each Deployment has a Service of the same name on port 9898. The namespace also runs the client pod `shuttle` with `curl`.

The namespace `outpost-084-040-cap` runs the client pod `drifter` with `curl`. No request from `drifter` to any of the three Services returns HTTP 200, and no ConfigMap `fault-report` exists.
