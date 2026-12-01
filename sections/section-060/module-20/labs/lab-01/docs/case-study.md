---
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Starting Environment

Envoy Gateway 1.10.0 runs in `envoy-gateway-system`, and the GatewayClass `eg` gives every proxy Service the type `ClusterIP`. The namespace `starfleet-084-060-02-01` has the Gateway `edge` with one listener `http` (HTTP, port 80, routes from the same namespace), and the HTTPRoute `web`, which sends every request for `web.lab.test` to the Service `web-blue` on port 9898. The Deployments `web-blue` and `web-green` run podinfo; their answers contain `blue-backend` and `green-backend`. `web-blue` also serves gRPC on port 9999 behind the Service `web-grpc` (port 9999); its gRPC services include `echo.EchoService` with the method `Echo`. The pod `shuttle` has `curl`. No GRPCRoute exists.
