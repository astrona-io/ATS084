---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Routing With HTTPRoute

An HTTPRoute is the object that application owners write to say how HTTP requests reach their Services. It matches on hostname, path, headers, query parameters and method, it can change a request on the way, and it can split traffic between several backends. This module explains each part of the object and how the controller reports its result.

Keep one sentence in mind: **a request picks the most specific matching rule of the routes attached to its listener, the filters of that rule run, and the request goes to one of the backends of the rule by weight.**

The module has two parts. The first part covers matches, precedence, filters and backends. The second part covers route status, the reasons that traffic fails and the order of checks.

## Learning objectives

After this module you can:

- Write a rule with a path match, a header match and a backend reference.
- Predict which rule handles a request when several rules match.
- Use `RequestRedirect`, `URLRewrite` and header modifiers.
- Split traffic by weight between two Services.
- Read `status.parents` of a route and name the cause of a failed attachment or backend.

## Before you start

You need to know what a Gateway, a listener and `parentRefs` are. A weight is a whole number that sets the share of requests that a backend receives out of the sum of all weights.

Your playground is a two-node kind cluster running Kubernetes 1.35 with Envoy Gateway as the controller. The proxy Service of the Gateway uses the type `ClusterIP`.

| Namespace | Object | What it is |
| --- | --- | --- |
| none | GatewayClass `eg` | Names the Envoy Gateway controller |
| `starfleet` | Gateway `edge` | One HTTP listener on port 80 |
| `starfleet` | HTTPRoute `web` | Sends `web.lab.test` to the Service `web-blue` |
| `starfleet` | Deployments and Services `web-blue` and `web-green` | Two copies of a small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
