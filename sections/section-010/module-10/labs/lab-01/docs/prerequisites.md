---
exam_objectives:
- Configuring L4 Services
---
# Prerequisites

Use a host shell with `astrona` and `kubectl`, the Kubernetes command-line tool. You need a container engine that kind can use (Podman or Docker) with about 4 GiB of free memory, because the cluster has two nodes.

Use this lab's private kubeconfig. A kubeconfig is the file that tells `kubectl` which cluster to use and with which credentials. This lab runs in its own cluster, separate from the playground.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-010-01-01)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-lab-010-01-01" || exit 1
```

Keep this connection for the whole task. Every script of the lab refuses to run against another context.
