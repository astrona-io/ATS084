---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Endpoint Availability Capstone: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-050-cap)"
```

## Step 1: Find the cause of the restarts

```sh
kubectl -n starfleet get pods -l app=api
kubectl -n starfleet describe pod -l app=api | grep -i -A3 liveness
```

The restart count grows and the events show a failing liveness probe on a path that does not exist.

## Step 2: Patch the Deployment

```sh
kubectl -n starfleet patch deployment api -p '{"spec":{"template":{"spec":{"terminationGracePeriodSeconds":40,"containers":[{"name":"api","livenessProbe":{"httpGet":{"path":"/healthz","port":9898}},"readinessProbe":{"httpGet":{"path":"/readyz","port":9898},"periodSeconds":5},"lifecycle":{"preStop":{"exec":{"command":["sh","-c","sleep 5"]}}}}]}}}}'
kubectl -n starfleet rollout status deployment/api --timeout=180s
```

## Step 3: Create the budget

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: api-pdb
  namespace: starfleet
spec:
  maxUnavailable: 1
  selector:
    matchLabels:
      app: api
YAML
```

## Step 4: Write the report

```sh
kubectl -n starfleet create configmap availability-report \
  --from-literal=ready-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=api -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --from-literal=pdb-allowed="$(kubectl -n starfleet get pdb api-pdb -o jsonpath='{.status.disruptionsAllowed}')"
```

## Common pitfalls

> [!WARNING]
> Write the report after the rollout has finished and the budget status has settled, so the values are final.

Submit with `astrona submit -c sections/section-050/capstone/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-050-cap`.
