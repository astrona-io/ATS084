# Prerequisites

- The `astrona` command-line tool, installed and working.
- A container engine that kind can use (Podman or Docker) with about 4 GiB of free memory, because the cluster has two nodes.
- `kubectl`, `helm` and internet access to download the Gateway API definitions and Envoy Gateway.
- Basic knowledge of Pods, Deployments, Services and namespaces.

The environment is a two-node kind cluster (Kubernetes v1.35.0). The route catalog in outpost does not attach: the Gateway allows only its own namespace, there is no ReferenceGrant and the backend port is wrong.
