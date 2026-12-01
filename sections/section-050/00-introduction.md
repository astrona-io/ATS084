# Configuring Pod Endpoint Availability

Picture a rollout that replaces every pod of a busy web Service. The new pods start, the old pods stop, and for a few seconds some clients get errors: a connection refused here, a reset there. Nothing in the cluster is broken. The Service simply sent traffic to a pod that could not answer yet, or kept sending it to a pod that had already stopped.

A Service sends traffic to its endpoints, the pod addresses that the EndpointSlice controller lists for it. Whether a pod is a usable endpoint depends on its readiness, which the kubelet, the agent on each node, decides by running probes. Whether a pod leaves the list cleanly depends on its shutdown settings. Whether enough pods stay in the list during planned work depends on the rollout settings of the Deployment and on PodDisruptionBudgets.

This section follows a pod through that whole life: from the moment it starts and proves that it can serve, through the moment it is asked to stop, to the limits that keep a Service available while a node is drained.

## What you will learn

The section has two topics:

- **Probes And Endpoint Readiness.** The startup, liveness and readiness probes, their mechanisms (including gRPC) and timing fields, how the readiness result turns into the `ready`, `serving` and `terminating` conditions of an endpoint, and two ways to change that result: readiness gates that an outside controller sets, and Services that publish pods that are not ready.
- **Graceful Termination And Disruption.** The order of events when a pod is deleted, the race between endpoint removal and the stop signal, `preStop` hooks and the grace period, rolling update settings, PodDisruptionBudgets and node drains.

## How this section works

Each module has its own playground: a private `kind` cluster that runs Kubernetes v1.35. Start it from the first page of the module and keep it running while you read, because the pages have commands to try.

When a page teaches a skill you can be graded on, a lab comes right after it. A lab gives you a short task in a fresh cluster and checks your result. The section ends with a capstone lab that combines the skills and a short knowledge check.

## By the end of this section

You will be able to:

- choose the right probe for a container and compute how long a failure takes to act;
- explain how a readiness result reaches the EndpointSlices of a Service and the node rules;
- add a readiness gate and publish not-ready addresses for peer discovery;
- set a `preStop` hook and a grace period that close the gap between endpoint removal and `SIGTERM`;
- set `maxSurge`, `maxUnavailable` and `minReadySeconds` for a safe rollout;
- write a PodDisruptionBudget that lets a node drain finish without taking the Service down.
