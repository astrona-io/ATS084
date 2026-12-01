---
exam_objectives:
- Configuring L4 Services
---
# Starting Environment

The cluster is a two-node kind cluster that runs Kubernetes v1.37.0 with kube-proxy. All workload pods run on the worker node.

The namespace `starfleet-084-010-01-02` runs the Deployment `probe` with two pods labelled `app: probe`. Each pod runs podinfo, an HTTP server, with the container ports `http` (9898) and `metrics` (9797). The Service `probe` selects these pods and forwards port 80, named `http`, to the container port named `http`. The namespace also runs the pod `shuttle`, a client with `curl`.

The namespace `outpost-084-010-01-02` runs the pod `legacy-backend`, a podinfo server on port 9898, with no Service. The Service `legacy`, its EndpointSlice and the ConfigMap `service-report` do not exist.
