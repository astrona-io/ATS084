---
exam_objectives:
- Configuring L4 Services
---
# Starting Environment

The cluster is a two-node kind cluster that runs Kubernetes v1.37.0 with kube-proxy. The namespace `starfleet-084-010-01-01` runs the Deployment `probe` with two pods. Each pod carries the label `app: probe` and runs podinfo, a small HTTP server on port 9898 with the paths `/healthz` and `/readyz`. The namespace also runs the pod `shuttle`, a client with `curl`.

The Service `probe` exists, but its selector asks for the label `app: probe-api`, which no pod has, so its EndpointSlice lists no address. The Services `probe-node`, `probe-direct` and `probe-alias` do not exist.
