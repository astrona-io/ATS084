# Publish A Service Through A Gateway

The Service `web` in namespace `starfleet-084-060-01-01` serves HTTP on port 9898, but no Gateway publishes it. The GatewayClass `eg` belongs to Envoy Gateway.

1. Create the Gateway `edge` in `starfleet-084-060-01-01` with the class `eg` and one listener named `http` for protocol HTTP on port 80 that allows routes from its own namespace only. It must become `Accepted` and `Programmed`.
2. Create the HTTPRoute `web` in the same namespace that attaches to the listener `http` of `edge`, handles only the hostname `web.lab.test` and sends every request to the Service `web` on port 9898. Both `Accepted` and `ResolvedRefs` must be `True`.
3. A request from pod `shuttle` through the proxy Service of `edge` with the Host header `web.lab.test` returns 200; any other hostname returns 404.

Do not change the GatewayClass `eg`, the Deployment `web` or the Service `web`.
