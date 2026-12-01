# Routing With HTTPRoute

An HTTPRoute is the object that application owners write to say how HTTP requests reach their Services. It matches requests by hostname, path, header, query parameter and method, changes them with filters, and splits them between several backends by weight. This module explains each part of the object, how the controller reports its result, and the other route types: GRPCRoute for gRPC calls, TLSRoute for encrypted traffic that passes through, and the older Ingress object.

Keep one sentence in mind: **a request picks the most specific matching rule of the routes attached to its listener, the filters of that rule run, and the request goes to one of the backends of the rule by weight.**

## What you will learn

After this module, you can:

- write a rule with path, header, query parameter and method matches and a backend reference;
- predict which rule handles a request when several rules match;
- use the `RequestHeaderModifier`, `RequestRedirect`, `URLRewrite` and `RequestMirror` filters;
- split traffic by weight between two Services and limit a request with timeouts;
- read `status.parents` of a route and name the cause of a failed attachment or backend;
- route a gRPC method with a GRPCRoute, explain TLS passthrough with a TLSRoute, and map an Ingress onto Gateway API objects.

## How the module is laid out

You start with **Matches, Filters And Backends**, which builds an HTTPRoute rule by rule. **Route Status And Common Failures** then reads the status that the controller writes and gives an order of checks for a failed request, and it adds timeouts. **GRPCRoute, TLSRoute And Ingress** closes the module with the other route types and with the migration from Ingress. A graded lab follows the last part.

## Before you start

You should know what a Gateway, a listener and `parentRefs` are. A Gateway is the object that opens listeners on a proxy; a listener is one port and protocol; `parentRefs` is the field with which a route names the Gateway it attaches to. A weight is a whole number that sets the share of requests that a backend receives, out of the sum of all weights in the rule.

## Your playground

Your playground is a `kind` cluster with one control-plane node and one worker that runs Kubernetes v1.37, with Envoy Gateway 1.10.0 as the controller. The proxy Service of the Gateway has the type `ClusterIP`, so you send test requests from a pod. The cluster already runs these objects:

| Namespace | Object | What it is |
| --- | --- | --- |
| none (cluster-wide) | GatewayClass `eg` | Names the Envoy Gateway controller |
| `starfleet` | Gateway `edge` | One HTTP listener `http` on port 80 |
| `starfleet` | HTTPRoute `web` | Sends requests for `web.lab.test` to the Service `web-blue` |
| `starfleet` | Deployments and Services `web-blue` and `web-green` | Two copies of a small HTTP server (podinfo) on port 9898; their answers contain `blue-backend` and `green-backend` |
| `starfleet` | Service `web-grpc` | Port 9999, the gRPC port of the `web-blue` pods |
| `starfleet` | Pod `shuttle` | A client pod with `curl` |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
