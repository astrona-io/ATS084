---
exam_objectives:
- Configuring L4 Services
---
# Starting Environment

The cluster is a two-node kind cluster that runs Kubernetes v1.35.0 with kube-proxy. The control-plane node has the label `topology.kubernetes.io/zone=zone-a` and the worker node has `topology.kubernetes.io/zone=zone-b`. The control-plane node keeps its taint, so all workload pods run on the worker node.

The namespace `starfleet-084-010-02-02` runs the Deployment `probe` with two pods labelled `app: probe`. Each pod runs podinfo, an HTTP server on the container port named `http` (9898). The namespace also runs the pod `shuttle`, a client with `curl`.

The Service `probe` selects the `probe` pods on port 9898 and carries the annotation `service.kubernetes.io/topology-mode: Auto`. It has no `trafficDistribution`. The Services `probe-nearby` and `probe-local` do not exist.
