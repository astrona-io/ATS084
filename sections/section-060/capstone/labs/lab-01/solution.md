# Repair A Cross-Namespace Route — Solution

The route `catalog` lives in one namespace, and the Gateway and the Services live in another. Two permissions are missing, one on each side: the Gateway must accept routes from other namespaces, and the namespace of the Services must allow the route to refer to them. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: read why the route fails

The status of the route says what is wrong:

```sh
kubectl -n outpost-084-060-cap get httproute catalog -o jsonpath='{range .status.parents[0].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
kubectl -n starfleet-084-060-cap get gateway edge -o jsonpath='{.spec.listeners[0].allowedRoutes}{"\n"}'
kubectl -n starfleet-084-060-cap get referencegrant
```

`Accepted` is `False` because the listener allows routes from its own namespace only. No ReferenceGrant exists yet, and the route points to port 80, which the Services do not have.

## Step 2: open the listener to all namespaces (check `listener-allows-routes`)

`allowedRoutes.namespaces.from: All` lets routes from any namespace attach to the listener. Save the full Gateway as `gateway-edge.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: edge
  namespace: starfleet-084-060-cap
spec:
  gatewayClassName: eg
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    allowedRoutes:
      namespaces:
        from: All
```

Apply it:

```sh
kubectl apply -f gateway-edge.yaml
```

The route is now `Accepted`, but its `ResolvedRefs` condition stays `False` until the next two steps are done.

## Step 3: allow the references (check `grant-created`)

A route may refer to a Service in another namespace only when that namespace allows it with a ReferenceGrant. The grant lives in the namespace of the target, so the owner of the Services decides. `from` names who may refer; `to` names what they may refer to. Without a `name` in `to`, the grant covers every Service in the namespace.

Save this as `referencegrant-allow-outpost.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1beta1
kind: ReferenceGrant
metadata:
  name: allow-outpost
  namespace: starfleet-084-060-cap
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: outpost-084-060-cap
  to:
  - group: ""
    kind: Service
```

Apply it:

```sh
kubectl apply -f referencegrant-allow-outpost.yaml
```

The group `""` is the core API group, the group of Services. Gateway API 1.6.1 also serves ReferenceGrant as `v1`; both versions work here.

## Step 4: set the weights and add the redirect (checks `weights` and `legacy-redirect`)

Both changes live in the route, so write the whole route once. Each backend carries the Service port 9898 and the namespace of the Service. The weights split the requests in proportion: 90 of every 100 go to `catalog-stable`, 10 go to `catalog-canary`. The `/legacy` rule answers with a 301 redirect and has no backend.

Save this as `httproute-catalog.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: catalog
  namespace: outpost-084-060-cap
spec:
  parentRefs:
  - name: edge
    namespace: starfleet-084-060-cap
  hostnames:
  - catalog.lab.test
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /legacy
    filters:
    - type: RequestRedirect
      requestRedirect:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /
        statusCode: 301
  - backendRefs:
    - name: catalog-stable
      namespace: starfleet-084-060-cap
      port: 9898
      weight: 90
    - name: catalog-canary
      namespace: starfleet-084-060-cap
      port: 9898
      weight: 10
```

Apply it, then read the conditions again:

```sh
kubectl apply -f httproute-catalog.yaml
kubectl -n outpost-084-060-cap get httproute catalog -o jsonpath='{range .status.parents[0].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

Both `Accepted` and `ResolvedRefs` must be `True`.

## Step 5: test through the proxy (check `traffic`)

Find the proxy Service of `edge` and send a normal request and a `/legacy` request from `shuttle`:

```sh
PROXY_SERVICE=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet-084-060-cap -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet-084-060-cap exec shuttle -- curl -s -H 'Host: catalog.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
kubectl -n starfleet-084-060-cap exec shuttle -- curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' -H 'Host: catalog.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/legacy"
```

The first answer contains `stable-backend` most of the time and `canary-backend` now and then. The second prints `301` and an address that ends in `/`.

## Step 6: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not put the ReferenceGrant in the route's namespace. The grant belongs to the namespace of the target, here `starfleet-084-060-cap`.
>
> Do not leave out `namespace` on the backends. Without it, the route looks for the Services in its own namespace, where they do not exist.
>
> Do not expect one change to fix the route. `allowedRoutes` controls attachment to the Gateway; the ReferenceGrant controls references to the Services. A cross-namespace route needs both.
