---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Add Probes To A Deployment: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-050-01-01)"
```

## Step 1: Patch the Deployment

A strategic merge patch merges the container by its name, so the other fields stay.

```sh
kubectl -n starfleet patch deployment web -p '{"spec":{"template":{"spec":{"containers":[{"name":"web","startupProbe":{"httpGet":{"path":"/healthz","port":9898},"periodSeconds":2,"failureThreshold":30},"livenessProbe":{"httpGet":{"path":"/healthz","port":9898},"initialDelaySeconds":10,"periodSeconds":10},"readinessProbe":{"httpGet":{"path":"/readyz","port":9898},"periodSeconds":5,"failureThreshold":2}}]}}}}'
kubectl -n starfleet rollout status deployment/web --timeout=180s
```

## Step 2: Check the result

```sh
kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}{"\n"}'
kubectl -n starfleet get pods -l app=web
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=web
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://web.starfleet:9898/healthz
```

## Step 3: Write the report

```sh
kubectl -n starfleet create configmap probe-report \
  --from-literal=ready-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=web -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --from-literal=readiness-path="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.httpGet.path}')"
```

## Common pitfalls

> [!WARNING]
> Write the report after the rollout has finished, so that the endpoint count is final. A new rollout starts new Pods, and the old ones leave the endpoints.

Submit with `astrona submit -c sections/section-050/module-10/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-050-01-01`.
