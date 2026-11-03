---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Publish A Service Through A Gateway: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-060-01-01)"
```

## Step 1: Create the Gateway and the route

```sh
kubectl apply -f - <<'YAML'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: edge
  namespace: starfleet
spec:
  gatewayClassName: eg
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    allowedRoutes:
      namespaces:
        from: Same
---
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
  - backendRefs:
    - name: web
      port: 9898
YAML
```

## Step 2: Wait for the route to attach

```sh
kubectl -n starfleet get gateway edge -o jsonpath='{range .status.conditions[*]}{.type}={.status}{"\n"}{end}'
kubectl -n starfleet get httproute web -o jsonpath='{range .status.parents[*].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

The controller starts a proxy for the Gateway, which takes some time.

## Step 3: Test the route

```sh
svc=$(kubectl -n envoy-gateway-system get svc -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' -H 'Host: web.lab.test' http://$svc.envoy-gateway-system/
```

## Step 4: Write the report

```sh
kubectl -n starfleet create configmap gateway-report \
  --from-literal=class-controller="$(kubectl get gatewayclass eg -o jsonpath='{.spec.controllerName}')" \
  --from-literal=route-accepted="$(kubectl -n starfleet get httproute web -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}')"
```

## Common pitfalls

> [!WARNING]
> Write the report after the route shows `Accepted` True. A value read earlier is empty.

Submit with `astrona submit -c sections/section-060/module-01/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-060-01-01`.
