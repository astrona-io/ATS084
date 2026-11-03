# Overview: Probes And Endpoint Readiness (Playground)

This is a playground, not a lab. It starts a fresh two-node kind cluster (Kubernetes v1.35.0), creates the example workloads, and waits. There is no task, no `astrona submit` and no pass or fail.

Connect to it first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-050-01)"
```

## What is in the cluster

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 with a readiness probe |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |


## Practice tasks

- Read the readiness probe of the Deployment `probe` and the `Ready` condition of its Pods.
- Switch one Pod to not ready with `/readyz/disable` and watch the EndpointSlice change.
- Switch it back with `/readyz/enable` and confirm the endpoint returns.
- Read the Events of a Pod with `kubectl describe pod`.
