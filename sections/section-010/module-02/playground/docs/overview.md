# Overview: Ports And Traffic Policies (Playground)

This is a playground, not a lab. It starts a fresh two-node kind cluster (Kubernetes v1.35.0), creates the example workloads, and waits. There is no task, no `astrona submit` and no pass or fail.

Connect to it first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-010-02)"
```

## What is in the cluster

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | podinfo with container ports `http` (9898) and `metrics` (9797) |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |


## Practice tasks

- Change the Service `probe` to port 80 with the named `targetPort` `http` and call it.
- Create a two-port Service and read the ports of its EndpointSlice.
- Patch `sessionAffinity` to `ClientIP` and call the Service six times.
- Create a NodePort Service with `externalTrafficPolicy: Local` and read the field back.
