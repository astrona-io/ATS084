# Repair A Cross-Namespace Route

The HTTPRoute `catalog` in namespace `outpost-084-060-cap` must publish the Services `catalog-stable` and `catalog-canary` of namespace `starfleet-084-060-cap` through the Gateway `edge` for the hostname `catalog.lab.test`. The route carries no traffic. Repair it.

1. Let the listener `http` of `edge` accept routes from all namespaces. Keep its name, protocol and port.
2. Create the ReferenceGrant `allow-outpost` in `starfleet-084-060-cap` that lets HTTPRoutes of `outpost-084-060-cap` refer to every Service of that namespace.
3. Send the route's traffic to both Services on port 9898: `catalog-stable` with the weight 90 and `catalog-canary` with the weight 10. `ResolvedRefs` must be `True`.
4. Answer requests for the path prefix `/legacy` with a `RequestRedirect` filter to `/`, status code 301. The rule has no backend.
5. A request from pod `shuttle` through the proxy Service of `edge` with the Host header `catalog.lab.test` reaches one of the catalog backends.

Do not move the route to another namespace, and do not change the Deployments or the Services.
