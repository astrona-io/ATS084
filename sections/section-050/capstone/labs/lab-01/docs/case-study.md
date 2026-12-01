---
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Starting Environment

The cluster is a two-node kind cluster running Kubernetes 1.37. The namespace `starfleet-084-050-cap` runs the Deployment `api` with three replicas of podinfo, a small HTTP server on TCP port 9898, and the Service `api` on port 9898. The container is named `api`. podinfo answers `/healthz` while the process runs and `/readyz` while it is ready to serve.

The container has a liveness probe on the path `/not-a-real-path`, which podinfo does not serve, so the kubelet restarts the containers again and again. The pods have no readiness probe, no readiness gate, the default grace period of 30 seconds and no `preStop` hook. No PodDisruptionBudget exists.

The team plans to put the pods behind an external load balancer. Its controller is not installed yet; until it is, an operator sets the pod condition `starfleet.io/lb-registered` by hand. The pod `shuttle` in `starfleet-084-050-cap` and the pod `drifter` in `outpost-084-050-cap` are client pods with `curl`.
