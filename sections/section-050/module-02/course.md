---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Graceful Termination And Disruption

Pods end all the time: a rollout replaces them, a node drains, an autoscaler removes capacity. A Service that stays available during these events needs a Pod that finishes its requests before it stops and a limit on how many Pods may be missing at once. This module explains the sequence of a Pod shutdown and the settings that make it safe.

Keep one sentence in mind: **the removal of a Pod from the endpoints and the stop signal to its container happen at the same time, so the Pod must keep serving for a short while after it gets the signal.**

The module has two parts. The first part follows the shutdown sequence. The second part covers rollout settings, PodDisruptionBudgets and node drains.

## Learning objectives

After this module you can:

- List the steps from a delete request to the end of a Pod and the order in which they run.
- Explain why a `preStop` delay prevents dropped requests.
- Set the grace period so that it covers the delay and the shutdown time of the application.
- Explain terminating endpoints.
- Use `maxSurge`, `maxUnavailable` and a PodDisruptionBudget to keep a minimum number of ready Pods.

## Before you start

You need to know what a readiness probe and an EndpointSlice are. A PodDisruptionBudget (PDB) is an object that limits how many Pods of a set may be taken down voluntarily at the same time.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 with a readiness probe |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
