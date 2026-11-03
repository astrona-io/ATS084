---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Gateway API Capstone: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-060-cap)"
```

## Step 1: Read the status of the route

```sh
kubectl -n outpost get httproute catalog -o jsonpath='{range .status.parents[*].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

The reasons point to the listener restriction and to the reference.

## Step 2: Repair the Gateway, the grant and the route

```sh
kubectl -n starfleet patch gateway edge --type=merge -p '{"spec":{"listeners":[{"name":"http","protocol":"HTTP","port":80,"allowedRoutes":{"namespaces":{"from":"All"}}}]}}'
kubectl apply -f - <<'YAML'
apiVersion: gateway.networking.k8s.io/v1beta1
kind: ReferenceGrant
metadata:
  name: allow-outpost
  namespace: starfleet
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: outpost
  to:
  - group: ""
    kind: Service
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: catalog
  namespace: outpost
spec:
  parentRefs:
  - name: edge
    namespace: starfleet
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
      namespace: starfleet
      port: 9898
      weight: 90
    - name: catalog-canary
      namespace: starfleet
      port: 9898
      weight: 10
YAML
```

## Step 3: Write the report

```sh
kubectl -n starfleet create configmap gateway-report \
  --from-literal=route-accepted="$(kubectl -n outpost get httproute catalog -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}')" \
  --from-literal=refs-resolved="$(kubectl -n outpost get httproute catalog -o jsonpath='{.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}')"
```

## Common pitfalls

> [!WARNING]
> Create the ReferenceGrant in `starfleet`, the namespace of the Services, and not in `outpost`.

Submit with `astrona submit -c sections/section-060/capstone/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-060-cap`.
