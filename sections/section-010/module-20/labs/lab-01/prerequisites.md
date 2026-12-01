# Prerequisites

- The `astrona` command-line tool, installed and working.
- A container engine that kind can use (Podman or Docker) with about 4 GiB of free memory, because the cluster has two nodes.
- `kubectl`.
- Basic knowledge of Pods, Deployments, Services and namespaces.

The environment is a two-node kind cluster (Kubernetes v1.35.0). The Service `probe` listens on port 80 but has no `targetPort`, so it sends traffic to port 80 of the Pods. No metrics Service and no NodePort Service exist.
