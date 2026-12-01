---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Make A Deployment Safe To Disrupt: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-050-02-01)"
```

## Step 1: Patch the Deployment

```sh
kubectl -n starfleet patch deployment web -p '{"spec":{"strategy":{"type":"RollingUpdate","rollingUpdate":{"maxUnavailable":0,"maxSurge":1}},"template":{"spec":{"terminationGracePeriodSeconds":45,"containers":[{"name":"web","lifecycle":{"preStop":{"exec":{"command":["sh","-c","sleep 5"]}}}}]}}}}'
kubectl -n starfleet rollout status deployment/web --timeout=180s
```

## Step 2: Create the budget

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: web-pdb
  namespace: starfleet
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: web
YAML
kubectl -n starfleet get pdb web-pdb
```

The budget shows 1 allowed disruption when all three Pods are ready. The status needs a few seconds after the rollout.

## Step 3: Write the report

```sh
kubectl -n starfleet create configmap availability-report \
  --from-literal=grace-seconds="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.terminationGracePeriodSeconds}')" \
  --from-literal=pdb-allowed="$(kubectl -n starfleet get pdb web-pdb -o jsonpath='{.status.disruptionsAllowed}')"
```

## Common pitfalls

> [!WARNING]
> Create the report after the budget status has settled. A value read before the Pods are ready can show zero allowed disruptions.

Submit with `astrona submit -c sections/section-050/module-20/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-050-02-01`.
