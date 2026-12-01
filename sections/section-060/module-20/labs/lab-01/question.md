# Route By Header, Redirect A Path And Add A GRPCRoute

In namespace `starfleet-084-060-02-01`, the HTTPRoute `web` sends every request for `web.lab.test` through the Gateway `edge` to the Service `web-blue`. Extend the routing of `edge`.

1. In the HTTPRoute `web`, send requests with the header `x-env: canary` to the Service `web-green` on port 9898, and keep a last rule without matches that sends all other requests to `web-blue` on port 9898.
2. In the same route, answer requests for the path prefix `/old` with a `RequestRedirect` filter, status code 301, that replaces the prefix with `/`, so `/old/items` redirects to `/items`. The rule has no backend.
3. Create the GRPCRoute `web-grpc` that attaches to `edge` for the hostname `grpc.lab.test`, has one rule that matches only the method `Echo` of the gRPC service `echo.EchoService`, and sends it to the Service `web-grpc` on port 9999. `Accepted` and `ResolvedRefs` must be `True`.

Do not change the Gateway `edge`, the Deployments or the Services.
