---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Matches, Filters And Backends

An HTTPRoute is a list of rules. Each rule has matches that select requests, optional filters that change them, and backend references that receive them. This part explains each piece and the order in which the controller chooses between rules.

## The shape of an HTTPRoute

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
    - path:
        type: PathPrefix
        value: /green
    backendRefs:
    - name: web-green
      port: 9898
  - backendRefs:
    - name: web-blue
      port: 9898
```

`parentRefs` names the Gateway. `hostnames` limits the route to requests whose Host header matches one of the names. A name can start with a wildcard label, such as `*.lab.test`. Without `hostnames`, the route accepts every host that the listener accepts.

The second rule has no `matches`. A rule without matches uses one default match: the path prefix `/`. It catches every request that the other rules do not take.

## Match types

A match can combine four kinds of conditions. All the conditions inside one match must be true. Several matches in one rule are alternatives, and a request needs to fit only one of them.

| Condition | Field | Types |
| --- | --- | --- |
| Path | `path` | `Exact`, `PathPrefix`, `RegularExpression` |
| Header | `headers` | `Exact`, `RegularExpression` |
| Query parameter | `queryParams` | `Exact`, `RegularExpression` |
| Method | `method` | An HTTP method such as `GET` |

A `PathPrefix` of `/green` matches the paths `/green` and `/green/one`. It does not match `/greenhouse`, because the prefix is compared by whole path elements, separated by slashes. An `Exact` path matches only that full path. The `RegularExpression` type depends on the implementation and is the least portable choice.

A header match looks like this:

```yaml
matches:
- headers:
  - name: x-env
    value: canary
```

The header name is not case sensitive. The default type is `Exact` and compares the value. A match with both a path and a header requires both.

## Precedence between rules

Several rules can match one request. The API defines the order, so that two controllers choose the same rule. The order, from first to last:

1. The match with an `Exact` path wins over every other path type.
2. Among prefix matches, the one with the longest path wins.
3. A match with a method wins over one without.
4. A match with more header conditions wins.
5. A match with more query parameter conditions wins.

If two matches are still tied, the route that was created earlier wins. If the creation time is also equal, the route that comes first in the alphabetical order of `namespace/name` wins. Inside one route, the rule that is written first wins a tie.

An example: a rule with the prefix `/green` and a rule with the prefix `/` both match the path `/green/one`. The longer prefix wins, so the request goes to the first rule. A rule with the prefix `/` and a header match for `x-env: canary` and a rule with only the prefix `/` both match a request that has the header. The header condition makes the first one more specific, so it wins.

When no rule matches, the proxy answers with the status 404.

## Filters

A filter changes a request or a response, or ends the request early. Filters sit under `filters` in a rule, and they run before the request goes to a backend.

| Filter | What it does |
| --- | --- |
| `RequestHeaderModifier` | Sets, adds or removes headers of the request |
| `ResponseHeaderModifier` | Sets, adds or removes headers of the response |
| `RequestRedirect` | Answers with a redirect and does not send the request to a backend |
| `URLRewrite` | Changes the hostname or the path of the request before it goes to the backend |
| `RequestMirror` | Sends a copy of the request to another backend and ignores its answer |

A redirect:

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

A request for `/old/item` receives the status 301 and a `Location` header with the path `/new/item`. The rule has no `backendRefs`, because the redirect ends the request.

A rewrite changes the request that the backend sees and not the address of the client. The filter `URLRewrite` with `path.type: ReplacePrefixMatch` replaces the matched prefix. A route that matches `/api` and rewrites the prefix to `/` sends `/api/items` to the backend as `/items`.

## Backends and weights

`backendRefs` lists the targets. Each entry names a Service and a port. The `port` is the Service port, not the target port of the Pod. A wrong port makes the reference unresolved.

```yaml
backendRefs:
- name: web-blue
  port: 9898
  weight: 90
- name: web-green
  port: 9898
  weight: 10
```

With several backends, each receives a share of requests equal to its weight divided by the sum of weights. The default weight is 1. Here 90 of every 100 requests go to `web-blue` on average, and the split is statistical, not exact for small counts. A weight of 0 sends no traffic. A Service without ready endpoints fails its share of requests, so the weights do not rescue a backend that has no ready Pods.

## Try it

Send requests with different paths and headers from the client Pod. Replace `$svc` with the proxy Service name:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' http://$svc.envoy-gateway-system/
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' http://$svc.envoy-gateway-system/green
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' -H 'Host: other.lab.test' http://$svc.envoy-gateway-system/
```

The first request uses the default rule. The second uses a path that you add to the route in the playground. The third uses a host that no route claims, so the proxy has no route for it.

## Common mistakes

- Using the Pod port in `backendRefs` instead of the Service port.
- Writing a prefix without the leading slash.
- Expecting the order of the rules in the file to decide, when the precedence rules decide.
- Forgetting that a redirect rule has no backend.
- Using weights on backends whose Pods are not ready.
