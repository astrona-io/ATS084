---
exam_objectives:
- Configuring L4 Services
---
# Starting Environment

The cluster is a two-node kind cluster that runs Kubernetes v1.37.0 with kube-proxy. The namespace `starfleet-084-010-02-01` runs the Deployment `probe` with two pods labelled `app: probe`. Each pod runs podinfo, an HTTP server. It serves the application on the container port named `http` (9898) and Prometheus metrics on the container port named `metrics` (9797). The namespace also runs the pod `shuttle`, a client with `curl`.

The Service `probe` selects the `probe` pods and has one unnamed port, 80, with no `targetPort`. Kubernetes therefore sends the traffic to port 80 of the pods, where nothing listens. Session affinity is `None`. The Service `probe-node` does not exist.
