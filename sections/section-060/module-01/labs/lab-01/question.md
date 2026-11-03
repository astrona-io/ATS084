---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Publish A Service Through A Gateway

Solve this question on: `terminal`

The GatewayClass `eg` is claimed by Envoy Gateway. The Deployment and Service `web` in `starfleet` are running, but no Gateway and no route exist. Publish the Service.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-060-01-01)"
```

1. Create the Gateway `edge` in `starfleet` with the class `eg` and one listener named `http` for protocol HTTP on port 80. Allow routes from the same namespace only.
2. Create the HTTPRoute `web` in `starfleet` that attaches to the Gateway `edge`, handles the hostname `web.lab.test` and sends every request to the Service `web` on port 9898.
3. Create the ConfigMap `gateway-report` in `starfleet` with the keys `class-controller` (the controller name of the class `eg`) and `route-accepted` (the live `Accepted` status of the route).

A request from `shuttle` through the proxy Service of the Gateway with the Host header `web.lab.test` must return 200.
