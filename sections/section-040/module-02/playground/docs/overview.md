# Overview: Debug Containers And Node Tools (Playground)

This is a playground, not a lab. It starts a fresh two-node kind cluster (Kubernetes v1.35.0), creates the example workloads, and waits. There is no task, no `astrona submit` and no pass or fail.

Connect to it first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-040-02)"
```

## What is in the cluster

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (1 replica) and Service `probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |


## Practice tasks

- Add an ephemeral container with `busybox:1.36.1` to the `probe` Pod and run `netstat -tln` in it.
- Resolve the full name of `probe` from the ephemeral container with `nslookup`.
- Compare the address from `hostname -i` in the ephemeral container with `kubectl get pod -o wide`.
- Start a debug Pod on a node with `kubectl debug node/...` and list `/host`, then delete it.
