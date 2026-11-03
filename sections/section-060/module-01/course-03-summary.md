---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Summary

The Gateway API splits traffic entry into resources with separate owners. A GatewayClass names a controller, a Gateway declares listeners, and routes describe where requests go. Controllers write conditions into the status of each object, and the status is where to look first.

## What you learned

A GatewayClass is claimed by the controller whose name matches `spec.controllerName`. A Gateway uses a class and lists listeners with a name, port, protocol and optional hostname. Envoy Gateway starts an Envoy proxy Deployment and a Service for each accepted Gateway and sends the configuration to it over xDS.

A route attaches only when both sides agree. The route asks through `parentRefs`, and the listener allows through `allowedRoutes`. The result is in `status.parents`, with reasons such as `NotAllowedByListeners`. A backend or Secret in another namespace needs a ReferenceGrant in the namespace of the target, and its absence shows as `RefNotPermitted` in `ResolvedRefs`.

- Read the `Accepted`, `Programmed` and `ResolvedRefs` conditions before you debug traffic.
- Install the controller and the CRDs before you create Gateways.
- Use `allowedRoutes` to control which namespaces may use a shared Gateway.
- Create a ReferenceGrant in the namespace that owns the target.

<!-- astrona:playground:destroy -->
