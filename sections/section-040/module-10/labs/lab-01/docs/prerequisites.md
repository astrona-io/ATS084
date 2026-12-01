---
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Prerequisites

Use a host shell with astrona and kubectl. The lab is a two-node kind cluster, so the container engine that kind uses (Podman or Docker) needs about 4 GiB of free memory.

Use a host shell with this lab's private kubeconfig. A kubeconfig is the file that tells kubectl, the Kubernetes command-line tool, which cluster to use and with which credentials. This lab runs in its own cluster, separate from the playground.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-040-01-01)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-lab-040-01-01" || exit 1
```

Keep this connection for the whole task. Every script of the lab refuses to run against another context.
