---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# The Gateway API Resource Model

A cluster needs a way to let outside clients reach Services. The Gateway API describes that entry point with several separate resources, so that the team that runs the load balancer and the team that owns an application can each change only their own part. This module explains the resources and how they connect.

Keep one sentence in mind: **a GatewayClass names a controller, a Gateway asks that controller for listeners, and a route attaches to a listener to say where the traffic goes.**

The module has two parts. The first part describes the resources and their roles. The second part covers listeners, route attachment, cross-namespace references and the way the Envoy Gateway controller turns these objects into a running proxy.

## Learning objectives

After this module you can:

- Name the resource that each role owns and what the resource declares.
- Explain how a GatewayClass selects a controller through `controllerName`.
- Describe a listener by its name, port, protocol and hostname.
- Explain how `parentRefs` and `allowedRoutes` decide whether a route attaches.
- Explain why a ReferenceGrant is needed for a backend in another namespace.
- Read the `Accepted`, `Programmed` and `ResolvedRefs` conditions.

## Before you start

You need to know what a Service and an EndpointSlice are. A Custom Resource Definition (CRD) is an object that adds a new resource type to the Kubernetes API. The Gateway API resources are CRDs, and a controller must be installed to act on them.

Your playground is a two-node kind cluster running Kubernetes 1.35 with Envoy Gateway as the controller. The cluster has no cloud load balancer, so the proxy Service of the Gateway uses the type `ClusterIP` and you reach it from a Pod.

| Namespace | Object | What it is |
| --- | --- | --- |
| `envoy-gateway-system` | Deployment `envoy-gateway` | The Envoy Gateway controller |
| none | GatewayClass `eg` | Names the Envoy Gateway controller |
| `starfleet` | Gateway `edge` | One HTTP listener on port 80 |
| `starfleet` | HTTPRoute `web` | Sends `web.lab.test` to the Service `web-blue` |
| `starfleet` | Deployments and Services `web-blue` and `web-green` | Two copies of a small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
