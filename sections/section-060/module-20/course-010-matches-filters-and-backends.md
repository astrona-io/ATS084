# Matches, Filters And Backends

An attached route still has to decide what happens to each request. An HTTPRoute does that with a list of rules. Each rule has matches that select requests, optional filters that change them, and backend references that receive them. This part builds a route rule by rule, explains how the controller chooses between rules, and shows how weights split traffic.

## The shape of an HTTPRoute

The fastest way to learn the object is to run one. The route below replaces the HTTPRoute `web` in the playground. It has three rules: requests with the header `x-env: canary` go to `web-green`, requests under the path `/green` go to `web-green` with the prefix removed, and every other request goes to `web-blue` with an extra request header.

Save this as `httproute-web.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web
  namespace: starfleet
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
        value: /green
    filters:
    - type: URLRewrite
      urlRewrite:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /
    backendRefs:
    - name: web-green
      port: 9898
  - filters:
    - type: RequestHeaderModifier
      requestHeaderModifier:
        set:
        - name: x-gateway
          value: edge
    backendRefs:
    - name: web-blue
      port: 9898
```

Apply it:

```sh
kubectl apply -f httproute-web.yaml
```

`parentRefs` names the Gateway `edge`. `hostnames` limits the route to requests whose Host header is `web.lab.test`; a name can also start with a wildcard label, such as `*.lab.test`. Without `hostnames`, the route takes every hostname that the listener takes. The last rule has no `matches`. A rule without matches gets one default match, the path prefix `/`, so it takes every request that no more specific rule takes.

Then check the result. Find the proxy Service of `edge` and send three requests from the `shuttle` pod:

```sh
PROXY_SERVICE=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' -H 'x-env: canary' "http://$PROXY_SERVICE.envoy-gateway-system/"
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/green"
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/headers"
```

The first two answers contain `green-backend`: the header rule and the `/green` rule both send to `web-green`. The third request takes the default rule. It asks podinfo for `/headers`, which returns the request headers that the pod received, and the list includes `X-Gateway` with the value `edge`, which the proxy added.

## Match types

The route above used two kinds of conditions. A match can combine four kinds, listed in the table. All conditions inside one match must be true. Several matches in one rule are alternatives, and a request needs to fit only one of them.

| Condition | Field | Types |
| --- | --- | --- |
| Path | `path` | `Exact`, `PathPrefix`, `RegularExpression` |
| Header | `headers` | `Exact`, `RegularExpression` |
| Query parameter | `queryParams` | `Exact`, `RegularExpression` |
| Method | `method` | An HTTP method such as `GET` or `POST` |

A `PathPrefix` of `/green` matches `/green` and `/green/one`. It does not match `/greenhouse`, because the prefix is compared by whole path elements, the parts between slashes. An `Exact` path matches only that full path. The `RegularExpression` type depends on the controller and is the least portable choice. Header names are not case sensitive, and the default type of a header or query match is `Exact`.

The match below needs all three conditions at once: a `POST` request, to the exact path `/api/orders`, with the query parameter `version=2`:

```yaml
matches:
- path:
    type: Exact
    value: /api/orders
  method: POST
  queryParams:
  - name: version
    value: "2"
```

## Precedence between rules

Several rules can match one request, from one route or from several routes attached to the same listener. The Gateway API defines which one wins, so that every controller chooses the same rule. The order, from strongest to weakest:

1. An `Exact` path match wins over every other path type.
2. Among prefix matches, the longest prefix wins.
3. A match with a method wins over one without.
4. A match with more header conditions wins.
5. A match with more query parameter conditions wins.

If two matches are still tied, the route created first wins. If the creation time is also equal, the route that comes first in the alphabetical order of `namespace/name` wins. Inside one route, the rule written first wins a tie.

![Diagram: three requests to web.lab.test and the rule each one selects, with the reason from the precedence order](images/rule-precedence.svg)

The diagram follows the three requests you just sent. A request for `/green` with the header `x-env: canary` fits both the header rule and the `/green` rule. The `/green` prefix is longer than the default prefix `/` of the header rule, so the `/green` rule wins, even though the header rule comes first in the file. When no rule matches a request, the proxy answers with the status 404.

## Filters

A filter changes a request or a response, or ends the request early. Filters sit under `filters` in a rule, and the proxy runs them before it sends the request to a backend. These are the filters of the standard channel:

| Filter | What it does |
| --- | --- |
| `RequestHeaderModifier` | Sets, adds or removes headers of the request |
| `ResponseHeaderModifier` | Sets, adds or removes headers of the response |
| `RequestRedirect` | Answers with a redirect and sends nothing to a backend |
| `URLRewrite` | Changes the hostname or the path before the request goes to the backend |
| `RequestMirror` | Sends a copy of the request to another backend and ignores its answer |
| `CORS` | Answers cross-origin checks from browsers with the configured rules |
| `ExtensionRef` | Calls a filter that the controller defines in its own resource |

`RequestHeaderModifier` has three lists. `set` replaces a header or adds it, `add` adds a value next to existing ones, and `remove` deletes headers by name. The default rule above used `set`.

A redirect ends the request at the proxy. The rule below answers a request for `/old/item` with the status 301 and a `Location` header that points to `/new/item`:

```yaml
rules:
- matches:
  - path:
      type: PathPrefix
      value: /old
  filters:
  - type: RequestRedirect
    requestRedirect:
      path:
        type: ReplacePrefixMatch
        replacePrefixMatch: /new
      statusCode: 301
```

The rule has no `backendRefs`, and the API server rejects a rule that has both a `RequestRedirect` filter and backends. `ReplacePrefixMatch` also needs exactly one `PathPrefix` match in the rule, because it replaces that prefix.

A rewrite is different: it changes the request that the backend sees and keeps the client unaware. The `/green` rule above used `URLRewrite` with `ReplacePrefixMatch` to send `/green` to `web-green` as `/`. A rewrite to `/` turns `/green/items` into `/items`.

`RequestMirror` copies requests to a second backend, for example to test a new version with real traffic. The proxy sends the copy, ignores the answer and returns only the answer of the main backend. `percent` limits the copy to a share of requests; without it, every request is copied:

```yaml
filters:
- type: RequestMirror
  requestMirror:
    backendRef:
      name: web-green
      port: 9898
    percent: 10
```

## Backends and weights

`backendRefs` lists the targets of a rule. Each entry names a Service and a port. The `port` is the Service port, not the container port of the pod; a port that the Service does not have makes the reference unresolved. With several backends, the proxy splits requests by weight:

```yaml
backendRefs:
- name: web-blue
  port: 9898
  weight: 90
- name: web-green
  port: 9898
  weight: 10
```

Each backend receives a share equal to its weight divided by the sum of the weights. The default weight is 1. Here about 90 of every 100 requests go to `web-blue`; the split is statistical, so a handful of requests can differ from it. A weight of 0 sends no traffic. A backend without ready pods fails its share of requests, so weights do not rescue a backend that is down.

You can now write rules that select requests, change them and spread them across Services. The open question is how to tell, when a request does not arrive, which of these pieces failed.

## Common pitfalls

> [!WARNING]
> - **Using the container port in `backendRefs`.** The reference takes the Service port.
> - **Writing a path without the leading slash.** Every path value starts with `/`.
> - **Expecting the order in the file to decide.** The precedence rules decide; file order only breaks a tie inside one route.
> - **Adding backends to a redirect rule.** The API server rejects a rule with both a `RequestRedirect` filter and `backendRefs`.
> - **Mixing up redirect and rewrite.** A redirect sends the client to a new address; a rewrite changes only what the backend sees.
