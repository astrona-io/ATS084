# Overview: kube-proxy In nftables Mode (Playground)

This is a playground, not a lab. It starts a fresh two-node kind cluster (Kubernetes v1.35.0), creates the example workloads, and waits. There is no task, no `astrona submit` and no pass or fail.

Connect to it first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-020-01)"
```

## What is in the cluster

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |


## Practice tasks

- Read the `mode` line of the ConfigMap `kube-proxy`.
- Read the cluster IP and endpoints of `probe` and find them in the nftables table of a node container.
- Scale `probe` to 4 replicas and compare the table before and after.
- Read the kube-proxy logs of one node.
