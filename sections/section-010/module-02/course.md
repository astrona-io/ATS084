---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Ports, Traffic Policies And Session Affinity

A Service address is only half of the contract. The Service must also say which port the client uses, which port the Pod listens on, and which protocol the connection speaks. Once that works, you can still change where a connection goes: to any Pod, to a Pod on the same node, or always to the same Pod for one client. This module explains the port fields and the fields that steer traffic.

Keep one sentence in mind: **`port` is what the client connects to, `targetPort` is what the Pod listens on, and the traffic policy fields only choose among the endpoints that already exist.**

The module has two parts. The first part covers the port fields, named ports, multi-port Services and protocols. The second part covers `externalTrafficPolicy`, `internalTrafficPolicy`, `trafficDistribution` and session affinity.

## Learning objectives

After this module you can:

- Explain `port`, `targetPort` and `nodePort`, and write a Service that uses a named port.
- Write a multi-port Service with correct port names.
- Choose the protocol for TCP, UDP and SCTP traffic and set `appProtocol`.
- Explain what `externalTrafficPolicy: Local` does to load balancing and to the client source address.
- Configure `internalTrafficPolicy`, `trafficDistribution` and client IP session affinity.

## Before you start

You need the Service basics: a Service selects Pods with a label selector and the EndpointSlice objects list the Pod addresses. A traffic policy is a Service field that restricts which endpoints a connection may use.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin and kube-proxy.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) | A podinfo HTTP server on port 9898 with a named container port `http`, plus a metrics port 9797 named `metrics` |
| `starfleet` | Service `probe` | A ClusterIP Service for `probe` |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
