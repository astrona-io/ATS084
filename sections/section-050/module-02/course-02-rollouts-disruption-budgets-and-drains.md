---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Rollouts, Disruption Budgets And Drains

A graceful Pod protects the requests that it serves. A Service also needs enough Pods at every moment. This part covers the settings that limit how many Pods are missing during a rollout, a node drain or a cluster upgrade.

## Rolling update settings

A Deployment replaces Pods in steps. Two fields control the step size, both inside `spec.strategy.rollingUpdate`.

`maxUnavailable` is how many Pods may be unavailable below the desired count. `maxSurge` is how many extra Pods may exist above the desired count. Each accepts a number or a percentage. The defaults are 25 percent for both, rounded down for `maxUnavailable` and up for `maxSurge`.

| Setting | Effect |
| --- | --- |
| `maxUnavailable: 0`, `maxSurge: 1` | Always the full count of ready Pods. A new Pod must be ready before an old one is stopped |
| `maxUnavailable: 1`, `maxSurge: 0` | No extra capacity needed. Capacity drops by one during the update |
| `maxUnavailable: 25%`, `maxSurge: 25%` | The default. Fast, and capacity may drop |

With 4 replicas and the defaults, the Deployment may run 5 Pods and needs at least 3 available. With `maxUnavailable: 0` it keeps all 4 available and adds 1 new Pod at a time, so it needs room in the cluster for the extra Pod.

A rollout counts a Pod as available after `minReadySeconds` of readiness. The default is 0. A value of 10 seconds slows the rollout, and a Pod that becomes ready and fails within 10 seconds does not let the rollout continue.

## PodDisruptionBudget

A PodDisruptionBudget limits voluntary disruptions of a set of Pods. Voluntary disruptions are evictions that a controller or an operator requests: a node drain, a cluster upgrade, an autoscaler scale-down. The budget has a selector for the Pods and one limit:

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: web-pdb
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: web
```

Use either `minAvailable` or `maxUnavailable`, not both. Each accepts a number or a percentage. The status of the object shows `currentHealthy`, `desiredHealthy`, `expectedPods` and `disruptionsAllowed`. With 3 ready Pods and `minAvailable: 2`, `disruptionsAllowed` is 1.

The budget is enforced by the Eviction API. A request to evict a Pod succeeds only if it leaves at least the budget. Otherwise the API server answers with a refusal, and the caller must retry. A budget does not restrict a rolling update of a Deployment, because the Deployment controller deletes Pods itself. It also does not restrict involuntary events such as a node crash.

## Node drains

`kubectl drain NODE` marks the node unschedulable and evicts its Pods through the Eviction API. Each Pod goes through the normal shutdown sequence, and the budget decides when the next eviction may proceed. If a budget has `disruptionsAllowed: 0`, the drain waits and prints that it cannot evict the Pod. This is the intended protection, and it also explains a drain that never finishes.

A budget that cannot be met blocks every drain. A budget with `minAvailable: 3` for a Deployment with 3 replicas allows no disruption at all. Choose a number below the replica count, or use `maxUnavailable: 1`, which scales with the replica count.

## Spreading Pods

Many Pods on one node are lost together when the node fails. A topology spread constraint or Pod anti-affinity spreads the Pods of a Service over nodes or zones, so that a single failure removes only some endpoints. The budget and the spread rules work together: the spread limits the damage of one failure, and the budget limits the damage of planned work.

## Putting the pieces together

A well-protected Service has these parts:

1. A readiness probe so that only ready Pods receive traffic.
2. A `preStop` delay and a matching grace period so that shutdown loses no request.
3. A rolling update with `maxUnavailable: 0` or a small value.
4. A PodDisruptionBudget that allows one disruption at a time.
5. Spread rules over nodes.

## Try it

Create a budget for the `probe` Deployment and read its status:

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: probe-pdb
  namespace: starfleet
spec:
  maxUnavailable: 1
  selector:
    matchLabels:
      app: probe
YAML
kubectl -n starfleet get pdb probe-pdb
kubectl -n starfleet get deployment probe -o jsonpath='{.spec.strategy}{"\n"}'
```

The budget shows `ALLOWED DISRUPTIONS` of 1 when both Pods are ready. The last command prints the update strategy of the Deployment.

## Common pitfalls

> [!WARNING]
> A PodDisruptionBudget that allows zero disruptions blocks node drains and cluster upgrades. Check `disruptionsAllowed` after you create one.

- A PDB does not slow a Deployment rollout. Use `maxUnavailable` and `minAvailable` for that.
- A single replica with a budget of `minAvailable: 1` can never be evicted.
- `maxSurge` needs spare capacity, and a full cluster leaves the new Pod pending.
- A PDB selector that matches no Pods protects nothing.
