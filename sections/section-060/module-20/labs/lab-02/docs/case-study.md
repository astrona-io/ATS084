---
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Starting Environment

Envoy Gateway 1.10.0 runs in `envoy-gateway-system`, and the GatewayClass `eg` gives every proxy Service the type `ClusterIP`. The namespace `starfleet-084-060-02-02` has the Gateway `edge` with one listener `http` (HTTP, port 80) that allows routes from its own namespace only. The same namespace runs the Deployments and Services `catalog-stable` and `catalog-canary` (podinfo on port 9898; their answers contain `stable-backend` and `canary-backend`) and the client pod `shuttle` with `curl`. The namespace `outpost-084-060-02-02` holds the HTTPRoute `catalog` for `catalog.lab.test`. It names `edge` as its parent and sends every request to `catalog-stable` in `starfleet-084-060-02-02` on port 80. No ReferenceGrant exists.
