# Rollouts, Disruption Budgets And Drains

A graceful shutdown protects the requests of one pod. A Service also needs enough pods at every moment, and planned work takes pods away in batches: a rollout replaces them, a node drain evicts every pod on a node. This page covers the settings that limit how many pods may be missing at once, and which component enforces each one.

## Rolling update settings

A Deployment replaces pods in steps, and two fields in `spec.strategy.rollingUpdate` set the size of a step. `maxUnavailable` is how many pods may be unavailable below the desired count. `maxSurge` is how many extra pods may exist above it. Both take a number or a percentage, and both default to 25 percent; the Deployment controller rounds `maxUnavailable` down and `maxSurge` up. Read the current strategy of the `probe` Deployment:

```sh
kubectl -n starfleet get deployment probe -o jsonpath='{.spec.strategy}{"\n"}{.spec.minReadySeconds}{"\n"}'
```

The first line shows `RollingUpdate` with `25%` for both fields. The second line is empty, because `minReadySeconds` is not set. With two replicas, 25 percent rounds down to 0 unavailable and up to 1 surge pod, so this Deployment already adds one new pod before it removes an old one. With 4 replicas the same defaults allow 1 unavailable pod and 1 extra pod.

| Setting | Effect |
| --- | --- |
| `maxUnavailable: 0`, `maxSurge: 1` | The full count of available pods at all times. A new pod must be available before an old one stops, and the cluster needs room for one extra pod |
| `maxUnavailable: 1`, `maxSurge: 0` | No extra room needed. Capacity drops by one pod during the update |
| `maxUnavailable: 25%`, `maxSurge: 25%` | The default. Fast, and capacity may drop on larger Deployments |

`minReadySeconds` adds one more brake. The Deployment controller counts a new pod as available only after it has been ready for that many seconds without its containers crashing. The default is 0. With a value of 5, a pod that becomes ready and fails two seconds later does not let the rollout go on. The setting does not change when the pod joins the endpoints of a Service; the readiness probe still decides that.

## PodDisruptionBudget

The rolling update settings only apply when the Deployment controller replaces pods. A node drain removes pods for another reason, and a PodDisruptionBudget limits it. A budget covers voluntary disruptions: evictions that an operator or a controller requests, such as `kubectl drain`, a cluster upgrade or a scale-down by the cluster autoscaler. It has a selector and one limit. Save this as `pdb-probe.yaml`:

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: probe-pdb
  namespace: starfleet
spec:
  maxUnavailable: 1
  unhealthyPodEvictionPolicy: AlwaysAllow
  selector:
    matchLabels:
      app: probe
```

Apply it:

```sh
kubectl apply -f pdb-probe.yaml
```

Then check the result:

```sh
kubectl -n starfleet get poddisruptionbudget probe-pdb
```

With both `probe` pods ready, the `ALLOWED DISRUPTIONS` column shows `1`. The disruption controller in `kube-controller-manager` computes that number and stores it in the budget's status as `disruptionsAllowed`, next to `currentHealthy`, `desiredHealthy` and `expectedPods`.

A budget sets either `minAvailable` or `maxUnavailable`, never both; the API server rejects a budget with both fields. Both take a number or a percentage. For `minAvailable`, a percentage rounds up to whole pods: 50 percent of 3 pods means 2 must stay. For `maxUnavailable`, a percentage also rounds up, as the number of pods that may be disrupted. `maxUnavailable` follows the replica count by itself and works only when the selected pods belong to one controller, such as a Deployment or a StatefulSet. With 3 pods, `minAvailable: 2` and `maxUnavailable: 1` allow the same single disruption. `minAvailable: 3` allows none.

## The Eviction API and unhealthy pods

A budget does nothing by itself. The API server enforces it when a client asks to evict a pod through the Eviction API, the `eviction` subresource of the pod. If the eviction keeps the budget, the API server answers `200 OK` and deletes the pod through the normal shutdown sequence, with its `preStop` hook and grace period. If it would break the budget, the API server answers `429 Too Many Requests`, and the client must try again later. A `500` answer means a configuration problem, for example two budgets that select the same pod. A pod that no budget selects can always be evicted.

Pods that are not running normally get special treatment. Pods in the phases `Pending`, `Succeeded` and `Failed` can always be evicted. For a running pod that is not ready, the field `unhealthyPodEvictionPolicy` decides:

- `IfHealthyBudget`, the default, evicts such a pod only while the budget is met by the healthy pods, that is while `currentHealthy` is at least `desiredHealthy`.
- `AlwaysAllow` evicts such a pod even when the budget is not met.

`AlwaysAllow` stops a broken pod from blocking a drain: a pod that never becomes ready would otherwise keep the budget unmet forever, and the drain would wait for it forever. The field became stable in Kubernetes 1.31.

What a budget does not cover is just as important. The Deployment controller deletes pods directly during a rollout and does not use the Eviction API, so a budget does not slow down a rollout; `maxSurge` and `maxUnavailable` do. A budget also cannot prevent involuntary disruptions such as a node that crashes.

## Watch a drain respect the budget

`kubectl drain NODE` marks the node as unschedulable and evicts its pods through the Eviction API, one request per pod, and retries every request that gets `429`. Find the node that runs the `probe` pods and drain only those pods, with a time limit:

```sh
NODE=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].spec.nodeName}')
kubectl drain "$NODE" --pod-selector=app=probe --ignore-daemonsets --timeout=60s
```

In this cluster both `probe` pods usually run on the one worker node, because the control plane node does not accept normal pods. The budget allows one eviction, so the first pod goes through its shutdown. Its replacement stays `Pending`, because the drained node no longer accepts pods and there is no other node for it. The budget now allows no more disruptions, so `kubectl drain` keeps retrying the second eviction, prints that the eviction would violate the pod's disruption budget, and gives up after 60 seconds. This is the protection working as designed, and it also explains a drain that never finishes. Make the node schedulable again:

```sh
kubectl uncordon "$NODE"
kubectl -n starfleet get pods -l app=probe
```

The `Pending` pod is scheduled again and becomes ready.

## Putting the pieces together

A Service that stays available through planned work combines everything from this module:

1. A readiness probe, so only ready pods receive traffic.
2. A `preStop` delay and a grace period that covers it, so no pod loses requests on shutdown.
3. A rolling update with `maxUnavailable: 0` or a small value, and a `minReadySeconds` that catches pods that fail right after they start.
4. A PodDisruptionBudget that allows at least one eviction, with `unhealthyPodEvictionPolicy: AlwaysAllow`.
5. Spread rules, such as topology spread constraints, so the pods do not all run on one node.

You can now keep a Service available while its pods are replaced and its nodes are drained. Each piece protects against a different kind of loss, and a missing piece shows up as errors, a stuck rollout or a drain that never ends.

## Common pitfalls

> [!WARNING]
> - A budget that allows zero disruptions blocks every node drain and cluster upgrade. Check `ALLOWED DISRUPTIONS` after you create one.
> - A PodDisruptionBudget does not slow down a Deployment rollout. Use `maxSurge` and `maxUnavailable` for that.
> - One replica with `minAvailable: 1` can never be evicted.
> - `maxSurge` needs spare capacity; in a full cluster the surge pod stays `Pending` and the rollout stops.
> - A budget whose selector matches no pods protects nothing.
