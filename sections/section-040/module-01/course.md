---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# A Method For Service Faults

A failed call to a Service has many possible causes: the name, the Service object, the endpoints, the Pods, the port, the protocol or the path between nodes. Checking them in a random order wastes time. This module gives one order of checks that moves from the cheapest and most common cause to the rarest.

Keep one sentence in mind: **a Service works only when the name resolves, the Service selects ready Pods, the ports line up and a packet can travel from the client to the Pod.**

The module has two parts. The first part describes the order of checks and the commands for each step. The second part lists the faults that occur most often and the symptom that each one causes.

## Learning objectives

After this module you can:

- Say which check comes first and which result lets you skip the next ones.
- Read the output of `kubectl get service`, `kubectl get endpointslices` and `kubectl describe` for a fault.
- Tell a resolution failure from a refused connection and from a timeout.
- Match a symptom to a selector, port, readiness, protocol or namespace fault.

## Before you start

You need to know what a Service, an EndpointSlice and a readiness probe are. A readiness probe is a check that the kubelet runs to decide whether a Pod receives Service traffic.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin. It starts with a working Service `probe` that you can break and repair as you read.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
