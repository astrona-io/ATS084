# The Gateway API Resource Model

Clients outside a cluster need one entry point that sends each request to the right Service. The Gateway API describes that entry point with several separate resources, so that the team that runs the entry point and the teams that own applications can each change only their own part. This module explains those resources and how they connect.

Keep one sentence in mind: **a GatewayClass names a controller, a Gateway asks that controller for listeners, and a route attaches to a listener to say where the traffic goes.**

## What you will learn

After this module, you can:

- name the resource that each role owns and what the resource declares;
- explain how a GatewayClass selects a controller through `controllerName`;
- describe a listener by its name, port, protocol and hostname;
- explain how `parentRefs` (with `sectionName` or `port`) and `allowedRoutes` decide whether a route attaches;
- explain why a backend in another namespace needs a ReferenceGrant;
- read the `Accepted`, `Programmed` and `ResolvedRefs` conditions.

## How the module is laid out

You start with **Roles And Resources Of The Gateway API**, which explains why the API is split and what the GatewayClass and the Gateway declare. **Listeners, Route Attachment And References** then shows how a route attaches to a listener, how a listener limits which routes may attach, how a ReferenceGrant allows a reference into another namespace, and how Envoy Gateway turns these objects into a running proxy. A graded lab follows the second part.

## Before you start

You should know what a Service and an EndpointSlice are, and you should be able to use `kubectl get`, `kubectl apply` and `kubectl exec`. A Custom Resource Definition (CRD) is an object that adds a new resource type to the Kubernetes API. The Gateway API resources are CRDs, and a controller must run in the cluster to act on them.

## Your playground

Your playground is a `kind` cluster with one control-plane node and one worker that runs Kubernetes v1.37, with Envoy Gateway 1.10.0 as the controller. The cluster has no cloud load balancer, so the proxy Service of every Gateway has the type `ClusterIP`, and you reach it from a pod inside the cluster. The cluster already runs these objects:

| Namespace | Object | What it is |
| --- | --- | --- |
| `envoy-gateway-system` | Deployment `envoy-gateway` | The Envoy Gateway controller |
| none (cluster-wide) | GatewayClass `eg` | Names the Envoy Gateway controller |
| `starfleet` | Gateway `edge` | One HTTP listener `http` on port 80 |
| `starfleet` | HTTPRoute `web` | Sends requests for `web.lab.test` to the Service `web-blue` |
| `starfleet` | Deployments and Services `web-blue` and `web-green` | Two copies of a small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client pod with `curl` |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
