---
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Starting Environment

The cluster is a two-node kind cluster running Kubernetes 1.37. The namespace `starfleet-084-050-01-01` runs the Deployment `web` with two replicas of podinfo, a small HTTP server on TCP port 9898, and the Service `web` on port 9898. The container is named `web` and has no probes, so the kubelet treats it as ready as soon as it starts. podinfo answers `/healthz` while the process runs and `/readyz` while it is ready to serve.

The pod `shuttle` in `starfleet-084-050-01-01` and the pod `drifter` in `outpost-084-050-01-01` are client pods with `curl`. No other Service selects the `web` pods.
