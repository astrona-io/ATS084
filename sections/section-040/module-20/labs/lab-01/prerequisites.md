# Prerequisites

- The `astrona` command-line tool, installed and working.
- A container engine that kind can use (Podman or Docker) with about 4 GiB of free memory, because the cluster has two nodes.
- `kubectl`.
- Basic knowledge of Pods, Deployments, Services and namespaces.

The environment is a two-node kind cluster (Kubernetes v1.35.0). A single probe Pod serves the Service probe. No debug container and no evidence exist.
