# Summary

The Gateway API splits the entry point of a cluster into resources with separate owners. A GatewayClass names a controller, a Gateway uses a class and declares listeners, and routes describe which Service receives each request. Because each layer is its own object, permissions can follow the split: an operator controls the Gateway, and developers control their routes.

A controller claims a GatewayClass when `spec.controllerName` matches its own name. Envoy Gateway then builds a data plane for every accepted Gateway: an Envoy proxy Deployment and a Service in `envoy-gateway-system`, configured over xDS. The proxy sends requests straight to the pod addresses from the EndpointSlices. The controller reports its result in conditions: `Accepted` and `Programmed` on the Gateway, `Accepted` and `ResolvedRefs` on each route.

A route attaches only when both sides agree. The route asks with `parentRefs`, where `sectionName` selects a listener by name and `port` selects it by port. The listener allows with `allowedRoutes`, which limits namespaces with `Same`, `All` or `Selector` and can limit route kinds. A refused route shows a fixed reason such as `NotAllowedByListeners`, `NoMatchingListenerHostname` or `NoMatchingParent`.

A reference to a Service in another namespace needs a ReferenceGrant in the namespace of the Service. Without it, `ResolvedRefs` is `False` with `RefNotPermitted`. Attachment to a Gateway in another namespace is controlled by `allowedRoutes`, not by a grant.

- Read the conditions before you debug traffic.
- Install the controller and its CRDs before you create Gateways.
- Use `allowedRoutes` to control which namespaces may use a shared Gateway.
- Create a ReferenceGrant in the namespace that owns the target.
- Send test requests with the Host header that the route expects.

<!-- astrona:playground:destroy -->
