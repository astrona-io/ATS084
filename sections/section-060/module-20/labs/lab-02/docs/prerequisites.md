---
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Prerequisites

Use a host shell with astrona and kubectl.

Use a host shell with this lab's private kubeconfig. A kubeconfig is the file that tells kubectl, the Kubernetes command-line tool, which cluster to use and with which credentials. This lab runs in its own cluster, separate from the playground.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-060-02-02)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-lab-060-02-02" || exit 1
```

Keep this connection for the whole task. Every script of the lab refuses to run against another context.
