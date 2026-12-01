# Summary

An HTTPRoute is a list of rules. Each rule has matches that select requests, filters that change them, and backend references that receive them. The controller reports the result for each parent Gateway in `status.parents` of the route.

A match combines path, header, query parameter and method conditions, and all of them must be true. When several rules fit one request, an `Exact` path beats a prefix, a longer prefix beats a shorter one, a method beats none, and more header and query conditions beat fewer. A remaining tie goes to the older route, then to the alphabetical order of `namespace/name`, then to the first rule in the route. A request that fits no rule gets a 404 from the proxy.

Filters run in the proxy before the request reaches a backend. `RequestHeaderModifier` sets, adds or removes request headers. `RequestRedirect` answers the client with a new address and allows no backends in its rule. `URLRewrite` changes the path or hostname that the backend sees, and `RequestMirror` sends a copy of a share of requests to another backend. Backends receive requests by weight, and the port in a backend reference is the Service port.

The status names the cause of most failures. `Accepted` covers attachment, with reasons such as `NotAllowedByListeners`, `NoMatchingListenerHostname` and `NoMatchingParent`. `ResolvedRefs` covers references, with `BackendNotFound`, `RefNotPermitted` and `InvalidKind`. An unresolved backend makes the proxy answer 500, and a backend without ready pods gives 503. The `timeouts` of a rule limit the whole request and each backend attempt.

Other traffic uses other route kinds. A GRPCRoute matches a gRPC service and method and attaches to an HTTP listener; it needs a hostname that no HTTPRoute on that listener uses. A TLSRoute sends encrypted connections to a backend by their SNI hostname through a `TLS` listener in `Passthrough` mode. An Ingress maps onto a GatewayClass, a Gateway and an HTTPRoute, but its controller annotations need a manual translation.

- Read the Gateway conditions first, then the route, then the Service endpoints.
- Send test requests with the Host header that the route expects.
- Roll out a new version with a small weight and raise it in steps.
- Run a migrated route next to the old Ingress until it works.

<!-- astrona:playground:destroy -->
