# Managing Traffic with the Gateway API (Gateway, HTTPRoutes)

Clients outside a cluster need a way in. A Service of type `ClusterIP` is reachable only from inside the cluster, and a Service of type `LoadBalancer` gives every application its own address without any routing by hostname or path. The Gateway API is the Kubernetes answer to this problem: a set of resource types that describe one shared entry point and the rules that send each request to the right Service.

This section teaches the Gateway API from the objects up. You start with the resource model: the GatewayClass that names a controller, the Gateway that opens listeners, and the routes that attach to those listeners. You learn why the API splits the work between the team that runs the entry point and the teams that own applications, and how the two sides agree before a route carries traffic. You also learn how a route in one namespace may use a Service in another, and why the owner of the Service must allow it with a ReferenceGrant.

Then you write routes. An HTTPRoute matches requests by hostname, path, header, query parameter and method, changes them with filters, and splits them between Services by weight. You read the status that the controller writes on every route, and you use it to find why a request fails before you touch the application. The section closes with the other route types and the older Ingress object: a GRPCRoute for gRPC calls, a TLSRoute that passes encrypted traffic through untouched, and how an Ingress maps onto a Gateway and an HTTPRoute when you migrate.

All hands-on work runs on Envoy Gateway, an open-source controller that implements the Gateway API with the Envoy proxy. Certificates for HTTPS listeners are not part of this section.

## What you will be able to do

- Explain what a GatewayClass, a Gateway, a listener, a route and a ReferenceGrant each declare, and who owns each one.
- Attach a route to a listener with `parentRefs`, `sectionName` and `port`, and control which routes may attach with `allowedRoutes`.
- Write HTTPRoute rules with path, header, query parameter and method matches, and predict which rule handles a request.
- Use the `RequestHeaderModifier`, `RequestRedirect`, `URLRewrite` and `RequestMirror` filters, weighted backends and timeouts.
- Read the `Accepted` and `ResolvedRefs` conditions of a route and name the cause of a failure from its reason.
- Route gRPC calls with a GRPCRoute, explain TLS passthrough with a TLSRoute, and map an Ingress onto Gateway API objects.
