# Prerequisites

- The `astrona` command-line tool, installed and working.
- A container engine that kind can use (Podman or Docker) with about 4 GiB of free memory, because the cluster has two nodes.
- `kubectl`.
- Basic knowledge of Pods, Deployments, Services and namespaces.

The environment is a two-node kind cluster (Kubernetes v1.35.0). The Service `probe` has a wrong selector and a wrong target port. A Pod `legacy-backend` runs in `outpost` and has no Service. No report exists.
