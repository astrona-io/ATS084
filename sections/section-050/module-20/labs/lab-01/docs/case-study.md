---
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Starting Environment

The cluster is a two-node kind cluster running Kubernetes 1.35. The namespace `starfleet-084-050-02-01` runs the Deployment `web` with three replicas of podinfo, a small HTTP server on TCP port 9898, and the Service `web` on port 9898. The container is named `web` and has a readiness probe on `/readyz`.

The Deployment uses the default rolling update settings (`maxUnavailable: 25%`, `maxSurge: 25%`) and no `minReadySeconds`. The pods use the default grace period of 30 seconds and have no `preStop` hook. No PodDisruptionBudget exists. The pod `shuttle` in `starfleet-084-050-02-01` and the pod `drifter` in `outpost-084-050-02-01` are client pods with `curl`.
