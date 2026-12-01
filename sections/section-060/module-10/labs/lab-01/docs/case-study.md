---
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Starting Environment

Envoy Gateway 1.10.0 runs in the namespace `envoy-gateway-system`. The GatewayClass `eg` names its controller, `gateway.envoyproxy.io/gatewayclass-controller`, and points to the EnvoyProxy `edge-proxy`, which gives every proxy Service the type `ClusterIP`. The namespace `starfleet-084-060-01-01` runs the Deployment `web` (podinfo, HTTP on port 9898), the Service `web` on port 9898 and the client pod `shuttle` with `curl`. No Gateway and no route exist.
