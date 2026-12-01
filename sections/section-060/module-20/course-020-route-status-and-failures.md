# Route Status And Common Failures

A route that does not carry traffic almost always says why in its status. Reading that status is faster than reading proxy logs or guessing at the application. This part explains where the controller writes its answer, which conditions and reasons matter, what the client sees in each case, and an order of checks that finds the cause of a failed request. It ends with timeouts, which limit how long a request may take.

## Where the answer is

The controller writes the result for each parent Gateway of a route into `status.parents`. Each entry names the parent and the controller, and it holds two conditions:

- `Accepted` says whether the route is attached to the parent. It covers the parent, the listener and the hostnames.
- `ResolvedRefs` says whether every reference in the route could be resolved. It covers the backends and any objects that filters refer to.

The Gateway has its own conditions, and so does each listener under `status.listeners`. A Gateway that is not accepted or not programmed serves no route at all, so the checks always start at the Gateway.

You can see an unresolved reference in the playground. The route below sends requests for `broken.lab.test` to a Service `web-red`, which does not exist. Save this as `httproute-broken.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: broken
  namespace: starfleet
spec:
  parentRefs:
  - name: edge
  hostnames:
  - broken.lab.test
  rules:
  - backendRefs:
    - name: web-red
      port: 9898
```

Apply it:

```sh
kubectl apply -f httproute-broken.yaml
```

Then check the result:

```sh
kubectl -n starfleet get httproute broken -o jsonpath='{range .status.parents[*].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

`Accepted` is `True`: the listener took the route. `ResolvedRefs` is `False` with the reason `BackendNotFound`, because Envoy Gateway found no Service `web-red`. The API server accepted the object, because a Service name is only a string to the schema; only the controller can tell that the target is missing.

## Reasons that matter

Each `False` condition carries a reason, a fixed string from the API definition, so it is the same in every conforming controller. The `message` field adds text from the controller itself.

| Where | Condition and reason | Cause |
| --- | --- | --- |
| Route | `Accepted` `False`, `NotAllowedByListeners` | `allowedRoutes` of the listener excludes the namespace or kind of the route |
| Route | `Accepted` `False`, `NoMatchingListenerHostname` | The hostnames of the route do not overlap with the hostname of the listener |
| Route | `Accepted` `False`, `NoMatchingParent` | A `sectionName` or `port` in `parentRefs` matches no listener |
| Route | `ResolvedRefs` `False`, `BackendNotFound` | The Service in `backendRefs` does not exist |
| Route | `ResolvedRefs` `False`, `RefNotPermitted` | A reference to another namespace has no ReferenceGrant |
| Route | `ResolvedRefs` `False`, `InvalidKind` | A backend reference has a kind that the controller does not support |
| Gateway | `Accepted` `False` | The class is unknown or the settings are invalid |
| Gateway | `Programmed` `False` | The data plane is not ready or the Gateway has no address |

## What the client sees

Each failure also shows up in the answer that a client receives. The table holds for Envoy Gateway:

| Situation | Client result |
| --- | --- |
| No route matches the host or the path | The proxy answers 404 |
| The route matches and its backend reference is unresolved | The proxy answers 500 for the requests that use that reference |
| The route matches and the backend has no ready pods | The proxy answers 503 |
| The proxy cannot be reached on the listener port | The connection is refused or times out before HTTP starts |

Send a request to the broken route and print only the status code. The option `-w '%{http_code}\n'` makes `curl` print the code, and `-o /dev/null` drops the body:

```sh
PROXY_SERVICE=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' -H 'Host: broken.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' -H 'Host: nothing.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
```

The first request prints `500`: the route matched, and the Gateway API requires a 500 for an invalid backend reference. The second prints `404`: no route claims `nothing.lab.test`. A 404 from the proxy means the proxy got the request and found no rule, which is different from a 404 that the application sends. Remove the broken route:

```sh
kubectl -n starfleet delete httproute broken
```

## An order of checks

When a request fails, check in this order and stop at the first failure.

1. The controller runs. Its Deployment is available.
2. The GatewayClass is `Accepted`, and its `controllerName` matches the controller.
3. The Gateway is `Accepted` and `Programmed`, and the proxy Deployment and Service exist.
4. The route is `Accepted` by the parent. If not, the reason names the cause.
5. The references are resolved. If not, check the name and port of the Service and the ReferenceGrant.
6. The Service has ready endpoints. Read its EndpointSlices.
7. The request uses the right Host header, path and port, and the client can reach the proxy Service.

![Diagram: the order of checks from the controller to the client, with the condition or command that answers each step](images/order-of-checks.svg)

The diagram groups the steps: the first three concern the infrastructure, the next two the route, and the last two the backend and the client. The status of the objects answers the first five steps without sending a single request.

## Timeouts

A slow backend can keep a client waiting for a long time. An HTTPRoute rule can limit that with the `timeouts` field. `request` limits the whole exchange between the client and the Gateway. `backendRequest` limits one attempt from the Gateway to the backend, and it must not be longer than `request`. Both take a duration such as `2s` or `500ms`. When a rule sets neither, the controller decides.

podinfo has an endpoint `/delay/<seconds>` that waits before it answers, which makes a timeout easy to see. Save this as `httproute-slow.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: slow
  namespace: starfleet
spec:
  parentRefs:
  - name: edge
  hostnames:
  - slow.lab.test
  rules:
  - timeouts:
      request: 2s
    backendRefs:
    - name: web-blue
      port: 9898
```

Apply it:

```sh
kubectl apply -f httproute-slow.yaml
```

Then check the result with a request that waits one second and one that waits five:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 10 -o /dev/null -w '%{http_code}\n' -H 'Host: slow.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/delay/1"
kubectl -n starfleet exec shuttle -- curl -s -m 10 -o /dev/null -w '%{http_code}\n' -H 'Host: slow.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/delay/5"
```

The first request finishes inside the limit and prints `200`. For the second, the Envoy proxy stops waiting after two seconds and answers with the timeout status `504`. Retries are not a field of HTTPRoute in the standard channel of Gateway API 1.6.1; Envoy Gateway offers them in its own BackendTrafficPolicy resource.

## Changing a route safely

Envoy Gateway sends every route change to the proxies as new configuration. Envoy loads it while it runs, so open connections stay up. The API server rejects a change only when it breaks the schema; a wrong backend name passes and shows up later as `ResolvedRefs` `False`. Read the status after every change, and wait for the conditions before you test traffic.

A weighted split is the usual way to roll out a new version. Start with a small weight for the new backend, check its error rate, and raise the weight in steps. Set the old weight to 0 before you remove the old Deployment, so that no request goes to a pod that is shutting down.

You can now read why a route fails and limit how long a request may take. What is still open is how the same ideas apply to traffic that is not plain HTTP.

## Common pitfalls

> [!WARNING]
> - **Debugging the application before reading the route status.** The status usually names the cause.
> - **Testing with the wrong Host header.** The proxy answers 404 and the route looks broken when it is not.
> - **Treating a 404 from the proxy as an application error.** The proxy found no rule; the request never reached a pod.
> - **Setting `backendRequest` longer than `request`.** The API server rejects the route.
> - **Removing a Deployment while a backend reference still points to its Service with a weight above 0.** That share of requests fails.
