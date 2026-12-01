# Overview: Cilium Without kube-proxy (Playground)

This is a playground, not a lab. It starts a fresh two-node kind cluster (Kubernetes v1.35.0), creates the example workloads, and waits. There is no task, no `astrona submit` and no pass or fail.

Connect to it first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-020-02)"
```

## What is in the cluster

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |


## Practice tasks

- Confirm that no `kube-proxy` DaemonSet exists.
- Read `cilium-dbg status --verbose` and find the KubeProxyReplacement line.
- List the Services with `cilium-dbg service list` and match the backends of `probe` to its Pod addresses.
- Create a NodePort Service and call it through a node address from `shuttle`.
