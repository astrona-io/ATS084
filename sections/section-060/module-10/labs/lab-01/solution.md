# Publish A Service Through A Gateway — Solution

You solve this lab with two objects: a Gateway and an HTTPRoute. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Check the class, the backend and that no Gateway exists yet:

```sh
kubectl get gatewayclass eg -o jsonpath='{.spec.controllerName}{"\n"}'
kubectl -n starfleet-084-060-01-01 get deployment,service,pod
kubectl -n starfleet-084-060-01-01 get gateway,httproute
```

The first command prints `gateway.envoyproxy.io/gatewayclass-controller`, the controller name of Envoy Gateway. The Service `web` listens on port 9898. The last command finds no Gateway and no route.

## Step 2: create the Gateway (check `gateway`)

A Gateway asks the controller of its class for listeners. A listener is one port and protocol on which the proxy accepts traffic. `allowedRoutes.namespaces.from: Same` lets only routes from the namespace of the Gateway attach.

Save this as `gateway-edge.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: edge
  namespace: starfleet-084-060-01-01
spec:
  gatewayClassName: eg
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    allowedRoutes:
      namespaces:
        from: Same
```

Apply it:

```sh
kubectl apply -f gateway-edge.yaml
```

Then check the result. Envoy Gateway starts an Envoy proxy Deployment and a Service for the Gateway in `envoy-gateway-system`, which can take a minute:

```sh
kubectl -n starfleet-084-060-01-01 wait --for=condition=Programmed gateway/edge --timeout=180s
kubectl -n starfleet-084-060-01-01 get gateway edge
```

The `PROGRAMMED` column must show `True`.

## Step 3: create the HTTPRoute (check `route`)

The route asks to attach with `parentRefs`; `sectionName: http` picks the listener by its name. `hostnames` limits the route to requests whose Host header is `web.lab.test`. The `port` in `backendRefs` is the Service port, 9898.

Save this as `httproute-web.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web
  namespace: starfleet-084-060-01-01
spec:
  parentRefs:
  - name: edge
    sectionName: http
  hostnames:
  - web.lab.test
  rules:
  - backendRefs:
    - name: web
      port: 9898
```

Apply it:

```sh
kubectl apply -f httproute-web.yaml
```

Then read the conditions that the controller wrote for the parent Gateway:

```sh
kubectl -n starfleet-084-060-01-01 get httproute web -o jsonpath='{range .status.parents[0].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

Both `Accepted` and `ResolvedRefs` must be `True`.

## Step 4: test through the proxy (check `traffic`)

The proxy Service has the type `ClusterIP`, so the test runs from the `shuttle` pod. Find the Service by the labels that Envoy Gateway puts on it, then send one request for the route's hostname and one for a hostname that no route handles:

```sh
PROXY_SERVICE=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet-084-060-01-01 -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet-084-060-01-01 exec shuttle -- curl -s -o /dev/null -w '%{http_code}\n' -H 'Host: web.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
kubectl -n starfleet-084-060-01-01 exec shuttle -- curl -s -o /dev/null -w '%{http_code}\n' -H 'Host: other.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
```

The first request must print `200`. The second must print `404`: the proxy received it and found no route for that hostname.

## Step 5: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not use the container port of the pod or port 80 in `backendRefs`. The reference names the Service, so it takes the Service port, 9898; a port the Service does not have sets `ResolvedRefs` to `False`.
>
> Do not leave out `hostnames`. A route without hostnames handles every hostname on the listener, so the request for `other.lab.test` returns 200 instead of 404.
>
> Do not test without the Host header. The proxy picks the route by the Host header, so a request without `Host: web.lab.test` finds no route.
