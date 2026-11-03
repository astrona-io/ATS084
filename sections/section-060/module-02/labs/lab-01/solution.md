---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Route By Header And Redirect A Path: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-060-02-01)"
```

## Step 1: Replace the route

```sh
kubectl apply -f - <<'YAML'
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
YAML
```

The rule with the header match is more specific than the rule without matches, so it wins for requests that carry the header.

## Step 2: Check the status

```sh
kubectl -n starfleet get httproute web -o jsonpath='{range .status.parents[*].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

## Step 3: Test the rules

```sh
svc=$(kubectl -n envoy-gateway-system get svc -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' http://$svc.envoy-gateway-system/
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' -H 'x-env: canary' http://$svc.envoy-gateway-system/
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' -H 'Host: web.lab.test' http://$svc.envoy-gateway-system/old
```

## Step 4: Write the report

```sh
kubectl -n starfleet create configmap route-report \
  --from-literal=accepted=True \
  --from-literal=rules=3
```

Read the status of the route first and use the live values.

## Common pitfalls

> [!WARNING]
> Do not remove the `parentRefs` or the `hostnames` when you replace the route. A route without a parent is not attached.

Submit with `astrona submit -c sections/section-060/module-02/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-060-02-01`.
