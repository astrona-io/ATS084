# Graceful Termination And Disruption

Pods end all the time. A rollout replaces them, a node is drained for an upgrade, an autoscaler removes capacity. A Service stays available through all of this only when two things hold: each pod finishes its requests before it stops, and never too many pods are missing at once.

Keep one sentence in mind while you read: **the removal of a pod from the endpoints and the stop signal to its containers start at the same time, so the pod must keep serving for a short while after it is told to stop.**

## What you will learn

After this module, you can:

- list the steps from a delete request to the end of a pod, and say which component runs each one;
- explain the race between endpoint removal and `SIGTERM`, and close it with a `preStop` hook;
- size `terminationGracePeriodSeconds` so that it covers the hook and the shutdown of the application;
- read the endpoint conditions of a pod that is terminating;
- set `maxSurge`, `maxUnavailable` and `minReadySeconds` for a rolling update;
- write a PodDisruptionBudget with `minAvailable` or `maxUnavailable` and `unhealthyPodEvictionPolicy`, and explain how it shapes a node drain.

## How the module is laid out

You start with **The Pod Shutdown Sequence**, which follows one pod from the delete request to its last process and shows where requests get lost. **Rollouts, Disruption Budgets And Drains** then moves from one pod to the whole set: how many pods a rolling update and a drain may take away, and how the Eviction API enforces a budget. A graded lab follows the last part.

## Before you start

You should know what a readiness probe and an EndpointSlice are: the kubelet marks a pod ready when its readiness probe passes, and the EndpointSlice of a Service lists each selected pod with the conditions `ready`, `serving` and `terminating`. A PodDisruptionBudget (PDB) is an object that limits how many pods of a set may be evicted on purpose at the same time.

## Your playground

Your playground is a two-node `kind` cluster that runs Kubernetes v1.35 with the default network plugin. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | podinfo, a small HTTP server on port 9898, with a readiness probe on `/readyz` |
| `starfleet` | `probe` Service | Port 9898, forwards to port 9898 of the `probe` pods |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
