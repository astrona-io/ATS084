---
exam_objectives:
- Configuring L4 Services
---
# Starting Environment

The cluster is a two-node kind cluster that runs Kubernetes v1.37.0 with kube-proxy. All workload pods run on the worker node.

The namespace `starfleet-084-010-cap` runs the Deployment `probe` with two pods labelled `app: probe`. Each pod runs podinfo, an HTTP server, with the container ports `http` (9898) and `metrics` (9797). The namespace also runs the pod `shuttle`, a client with `curl`.

The Service `probe` selects `app: probe-api` and forwards port 80 to target port 8080, so it has no endpoints and nothing listens on that port. The Services `legacy` and `probe-node` and the ConfigMap `service-report` do not exist.

The namespace `outpost-084-010-cap` runs the pod `legacy-backend`, a podinfo server on port 9898, with no Service.
