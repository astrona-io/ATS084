# Prerequisites

- The `astrona` command-line tool, installed and working.
- A container engine that kind can use (Podman or Docker) with about 4 GiB of free memory, because the cluster has two nodes.
- `kubectl`, `helm` and internet access to download Cilium.
- Basic knowledge of Pods, Deployments, Services and namespaces.

The environment is a two-node kind cluster (Kubernetes v1.35.0). Cilium replaces kube-proxy. The Service `probe` has a wrong selector and no target port. No NodePort Service and no report exist.
