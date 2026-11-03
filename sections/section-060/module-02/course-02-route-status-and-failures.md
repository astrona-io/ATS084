---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Route Status And Common Failures

A Gateway API route that does not carry traffic almost always says why in its status. This part explains where the controller writes its answer, the conditions and reasons that matter, and an order of checks that finds the cause of a failed request.

## Where the answer is

The controller writes the result for each parent of a route into `status.parents`. Each entry names the parent Gateway and the controller, and it holds conditions:

```sh
kubectl -n starfleet get httproute web -o jsonpath='{range .status.parents[*].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

Two condition types describe a route:

- `Accepted` says whether the route attached to the parent. It covers the parent, the listener and the hostnames.
- `ResolvedRefs` says whether every reference in the route could be resolved. It covers backends and, for filters, referenced objects.

The Gateway has its own conditions, and so does each listener under `status.listeners`. A Gateway that is not accepted or not programmed cannot serve any route, so the checks start at the Gateway.

## Reasons that matter

| Where | Condition and reason | Cause |
| --- | --- | --- |
| Route | `Accepted` False, `NotAllowedByListeners` | `allowedRoutes` of the listener excludes the namespace or kind of the route |
| Route | `Accepted` False, `NoMatchingListenerHostname` | The hostnames of the route do not overlap with the hostname of the listener |
| Route | `Accepted` False, `NoMatchingParent` | A `sectionName` or `port` in `parentRefs` matches no listener |
| Route | `ResolvedRefs` False, `BackendNotFound` | The Service or the Service port in `backendRefs` does not exist |
| Route | `ResolvedRefs` False, `RefNotPermitted` | A reference to another namespace has no ReferenceGrant |
| Route | `ResolvedRefs` False, `InvalidKind` | A backend reference has a kind that the controller does not support |
| Gateway | `Accepted` False | The class is unknown or the settings are invalid |
| Gateway | `Programmed` False | The data plane is not ready or the Gateway has no address |

The reasons come from the API definition, so they are the same in every conforming controller. The `message` field adds text that is specific to the controller.

## What the client sees

The status connects to what a request returns. The mapping below holds for Envoy Gateway and is typical for other proxies.

| Situation | Client result |
| --- | --- |
| No route matches the host or path | The proxy answers with status 404 |
| The route matches and the backend reference is unresolved | The proxy answers with status 500 for requests that use that reference |
| The route matches and the backend has no ready endpoints | The proxy answers with status 503 |
| The listener port is not reachable | The connection is refused or times out before HTTP starts |

A 404 from the proxy means that the proxy received the request and found no rule. That is different from a 404 that the application returns. Checking the body of the answer helps: the answer of a proxy without a route is empty or generic, and the answer of an application has the format of the application.

## An order of checks

When a request fails, test in this order and stop at the first failure.

1. The controller runs. Check that its Deployment is available.
2. The GatewayClass is accepted and its `controllerName` matches the controller.
3. The Gateway is accepted and programmed, and the proxy Deployment and Service exist.
4. The route is accepted by the parent. If not, read the reason: `NotAllowedByListeners`, `NoMatchingListenerHostname` or `NoMatchingParent`.
5. The references are resolved. If not, check the name and port of the Service and the ReferenceGrant.
6. The Service has ready endpoints. Read its EndpointSlices.
7. The request uses the right Host header, path and port, and the client reaches the proxy Service.

Steps 1 to 3 concern the infrastructure, steps 4 and 5 concern the route, and steps 6 and 7 concern the backend and the client. The status of the objects answers steps 1 to 5 without any request.

## Reaching the proxy

The proxy Service has its own address. In a cloud cluster the `LoadBalancer` type gives it an external address, and the Gateway reports that address in `status.addresses`. In the playground the Service type is `ClusterIP`, so a client reaches it from inside the cluster. The test requests in this module therefore run from a Pod with `curl`, and they carry the Host header that the route expects:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' -H 'Host: web.lab.test' http://$svc.envoy-gateway-system/
```

The option `-w '%{http_code}\n'` prints only the status code, which is enough to separate a 404 from a 200.

## Timeouts and retries

The `HTTPRoute` rule has a `timeouts` field with `request` and `backendRequest`. The request timeout covers the whole exchange with the client. The backend request timeout covers one attempt to the backend. A value such as `5s` ends a slow request with a gateway timeout instead of letting it wait for the application. Retries are not part of the stable HTTPRoute fields in every version, so controllers offer them through their own policy objects. The Envoy Gateway project does this with a BackendTrafficPolicy.

## Changing a route safely

A route update is applied by the controller as a new configuration for the proxies. The proxies load it without a restart, so the connections that are open stay up. A route with a typo is rejected by the API server only when the schema is violated. A wrong backend name passes the API server and shows up as an unresolved reference in the status. Read the status after every change and wait for the condition before you test traffic.

A weighted split is the usual way to roll out a new version. Start with a small weight for the new backend, check its error rate, and increase the weight in steps. Set the old weight to 0 before you remove the old Deployment, so that no request goes to a Pod that is going away.

## Try it

Change the route in the playground and read the result. This command adds a second hostname to the route and prints the conditions again:

```sh
kubectl -n starfleet patch httproute web --type=merge -p '{"spec":{"hostnames":["web.lab.test","api.lab.test"]}}'
kubectl -n starfleet get httproute web -o jsonpath='{range .status.parents[*].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

Then send a request with the Host header `api.lab.test` and compare it with the same request for `other.lab.test`.

## Common mistakes

- Debugging the application before the route status is read.
- Testing with the wrong Host header and concluding that the route is broken.
- Treating a 404 from the proxy as an application error.
- Changing weights while the new backend has no ready Pods.
- Removing a Deployment while a backend reference still points to its Service.
