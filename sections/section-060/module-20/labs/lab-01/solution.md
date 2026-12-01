# Route By Header, Redirect A Path And Add A GRPCRoute — Solution

You solve this lab by replacing the HTTPRoute `web` with a three-rule version and adding one GRPCRoute. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the route, the Gateway and the Services:

```sh
kubectl -n starfleet-084-060-02-01 get gateway,httproute,grpcroute
kubectl -n starfleet-084-060-02-01 get httproute web -o yaml
kubectl -n starfleet-084-060-02-01 get service
```

The route `web` has one rule without matches, so every request for `web.lab.test` goes to `web-blue`. The Service `web-grpc` listens on port 9999, the gRPC port of the `web-blue` pods. No GRPCRoute exists.

## Step 2: add the header rule and keep the default rule (check `header-match`)

A header match selects requests that carry `x-env: canary`. A rule without matches gets the default match, the path prefix `/`, so it takes every request that no more specific rule takes. A match with a header condition is more specific than one without, so the canary rule wins for requests that have the header, whatever the order of the rules.

The redirect rule of the next step goes into the same file. Save this as `httproute-web.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web
  namespace: starfleet-084-060-02-01
spec:
  parentRefs:
  - name: edge
  hostnames:
  - web.lab.test
  rules:
  - matches:
    - headers:
      - name: x-env
        value: canary
    backendRefs:
    - name: web-green
      port: 9898
  - matches:
    - path:
        type: PathPrefix
        value: /old
    filters:
    - type: RequestRedirect
      requestRedirect:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /
        statusCode: 301
  - backendRefs:
    - name: web-blue
      port: 9898
```

Apply it:

```sh
kubectl apply -f httproute-web.yaml
```

Then test both paths of the header rule from `shuttle`:

```sh
PROXY_SERVICE=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet-084-060-02-01 -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet-084-060-02-01 exec shuttle -- curl -s -H 'Host: web.lab.test' -H 'x-env: canary' "http://$PROXY_SERVICE.envoy-gateway-system/"
kubectl -n starfleet-084-060-02-01 exec shuttle -- curl -s -H 'Host: web.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
```

The answer to the first request contains `green-backend`. The answer to the second contains `blue-backend`.

## Step 3: check the redirect rule (check `redirect`)

The second rule in the file matches the path prefix `/old`. Its `RequestRedirect` filter makes the proxy answer at once with status 301 and a `Location` header; the request never reaches a backend, so the rule has no `backendRefs`. `ReplacePrefixMatch` replaces the matched prefix `/old` with `/` and keeps the rest of the path.

The route is already applied. Ask for `/old/items` and print the status code and the redirect address that `curl` reads from the `Location` header:

```sh
kubectl -n starfleet-084-060-02-01 exec shuttle -- curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' -H 'Host: web.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/old/items"
```

The status code must be `301`, and the address must end in `/items`.

## Step 4: create the GRPCRoute (check `grpc-route`)

A GRPCRoute routes gRPC calls. gRPC sends each call as an HTTP/2 request to the path `/<service>/<method>`, and a GRPCRoute matches on those two names instead of on a path. It attaches to an HTTP listener, like an HTTPRoute. Use a hostname that the HTTPRoute does not use, so the two routes do not compete for the same requests.

Save this as `grpcroute-web-grpc.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: GRPCRoute
metadata:
  name: web-grpc
  namespace: starfleet-084-060-02-01
spec:
  parentRefs:
  - name: edge
    sectionName: http
  hostnames:
  - grpc.lab.test
  rules:
  - matches:
    - method:
        service: echo.EchoService
        method: Echo
    backendRefs:
    - name: web-grpc
      port: 9999
```

Apply it:

```sh
kubectl apply -f grpcroute-web-grpc.yaml
```

Then read the conditions that Envoy Gateway wrote for the parent Gateway:

```sh
kubectl -n starfleet-084-060-02-01 get grpcroute web-grpc -o jsonpath='{range .status.parents[0].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

Both `Accepted` and `ResolvedRefs` must be `True`. The lab has no gRPC client, so the status is the evidence that the controller took the route.

## Step 5: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not delete the rule without matches. Without it, requests with no header and no `/old` path find no rule, and the proxy answers 404 instead of sending them to `web-blue`.
>
> Do not put `backendRefs` on the redirect rule. The redirect ends the request, and the task asks for a rule without a backend.
>
> Do not write the gRPC method as a path such as `/echo.EchoService/Echo`. A GRPCRoute takes the service and the method as two separate fields.
>
> Do not give the GRPCRoute the hostname `web.lab.test`. An HTTPRoute and a GRPCRoute on the same listener must not claim the same hostname.
