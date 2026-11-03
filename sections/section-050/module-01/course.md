---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Probes And Endpoint Readiness

A Service sends traffic only to Pods that are ready. The kubelet decides readiness by running probes that you define, and a wrong probe either sends traffic to a Pod that cannot serve it or removes a healthy Pod from the Service. This module explains the three probes and how their results change the endpoints.

Keep one sentence in mind: **a liveness probe decides whether a container is restarted, a readiness probe decides whether a Pod receives traffic, and a startup probe holds back the other two while the application starts.**

The module has two parts. The first part describes the probe types, mechanisms and timing fields. The second part follows a readiness result into the EndpointSlices and covers the settings that go wrong.

## Learning objectives

After this module you can:

- State what the kubelet does when each of the three probes fails.
- Choose between the HTTP, TCP, command and gRPC probe mechanisms.
- Explain the timing fields and compute how long a failure takes to act.
- Explain the `ready`, `serving` and `terminating` conditions of an endpoint.
- Recognize probe settings that cause restart loops or empty endpoints.

## Before you start

You need to know what a Service and an EndpointSlice are. A probe is a check that the kubelet runs against a container on a fixed interval.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 with a readiness probe |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
