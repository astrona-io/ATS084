---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Readiness And The Endpoint List

The result of a readiness probe does not stay on the node. The kubelet writes it to the Pod status, and the control plane copies it into the EndpointSlices of every Service that selects the Pod. This part follows that path and explains the settings that change it.

## From probe to endpoint

The path has four steps.

1. The kubelet runs the readiness probe and updates the `Ready` condition in the Pod status when the result changes. A change needs `failureThreshold` consecutive failures to become false and `successThreshold` consecutive successes to become true.
2. The EndpointSlice controller watches Pods. When the `Ready` condition changes, it updates the matching endpoint in the slices of each Service that selects the Pod.
3. kube-proxy, or the data path of the network plugin, watches the slices and updates the node rules so that new connections use only ready endpoints.
4. A new connection after that step no longer reaches the unready Pod.

Each step takes time. The kubelet adds up to one probe period, and the watch updates add a short delay. For a readiness probe with `periodSeconds: 5` and `failureThreshold: 2`, a Pod that stops serving is removed in about 10 to 15 seconds. During that time the Service still sends some new connections to it. Established connections are not closed by this step.

## The three conditions of an endpoint

An endpoint in an EndpointSlice has three conditions, and each one answers a different question.

| Condition | Meaning |
| --- | --- |
| `ready` | The Pod is ready and not terminating. Normal traffic goes only to these endpoints |
| `serving` | The Pod passes its readiness probe, even if it is terminating |
| `terminating` | The Pod has a deletion timestamp and is shutting down |

During a normal run, `ready` and `serving` are both true and `terminating` is false. During a shutdown of a Pod that still passes its probe, `ready` is false, `serving` is true and `terminating` is true. Consumers that need to drain connections can use `serving` and `terminating`. Read them with:

`kubectl get endpointslices -l kubernetes.io/service-name=NAME -o yaml`

## Settings that change the result

`minReadySeconds` of a Deployment sets how long a new Pod must be ready before the rollout counts it as available. It slows a rollout down on purpose, so a Pod that flaps does not replace the old ones too soon. It does not change when the Pod joins the endpoints.

`publishNotReadyAddresses: true` on a Service makes it publish the addresses of Pods that are not ready. It is used for peer discovery during the start of a clustered application, where members must find each other before any of them is ready. It is not suitable for ordinary traffic.

A readiness gate is an extra condition that an outside controller sets on the Pod. The Pod is ready only if its containers are ready and every listed gate is true. Load balancer controllers use gates so that a Pod does not receive traffic before the external load balancer knows about it. The field is `spec.readinessGates`.

## Readiness during a rollout

A Deployment replaces Pods in steps. A new Pod joins the Service only after its readiness probe passes. A Deployment without a readiness probe treats a started container as ready immediately, so Pods receive traffic before the application can serve and users see errors during every rollout. A readiness probe is therefore the cheapest way to make a rollout safe.

The rollout also shows a probe that is wrong. If the new Pods never become ready, the rollout stops after it has created the number of surge Pods, and the old Pods keep serving. `kubectl rollout status` waits and then reports that the deployment exceeded its progress deadline.

## A timing example

Take a readiness probe with `periodSeconds: 5`, `failureThreshold: 2` and `successThreshold: 1`. The application stops serving at second 0. The probe at second 5 fails and the probe at second 10 fails, so the kubelet marks the Pod unready at about second 10. The controller and the node rules need a few more seconds. New connections stop reaching the Pod at about second 11 to 15, so up to 15 seconds of requests may fail for a client that has no retry. Halving the period halves the exposure and doubles the probe traffic.

On the way back, one success is enough because the success threshold is 1. A Pod with a success threshold of 3 needs 15 seconds of passing probes before it receives traffic again, which protects against flapping at the cost of slower recovery.

## The restart count and the Ready column

`kubectl get pods` shows `READY` as the number of ready containers over the number of containers, and `RESTARTS` as the number of container restarts. A Pod with `0/1` and zero restarts has a failing readiness probe or a startup that has not finished. A Pod with a growing restart count has a failing liveness or startup probe, or a crashing process. `kubectl describe pod` shows the probe events in the `Events` list with the failure reason.

## Settings that cause trouble

The following settings look harmless and cause the problems that operators report most often.

A readiness probe that checks the same path as the liveness probe gives no separate signal. When the application is overloaded, readiness should fail so that the Pod gets a pause, and liveness should keep passing so that it is not killed.

A very short period with a very low threshold makes the Pod flap on one slow answer. Each flap changes the EndpointSlices and causes updates on every node. In a large cluster, many flapping Pods create much control plane work.

A readiness probe that depends on a downstream service passes the failure of that service up the chain. Use it only when serving without the dependency is truly impossible.

## Try it

Pause and restore the readiness of one Pod, and watch the slice change. The application `podinfo` has endpoints that switch its readiness.

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec $POD -- wget -q -O- --post-data='' http://127.0.0.1:9898/readyz/disable
kubectl -n starfleet get pod $POD
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet exec $POD -- wget -q -O- --post-data='' http://127.0.0.1:9898/readyz/enable
```

After the first call, the Pod becomes `0/1` within the probe period and leaves the slice. After the last call, it returns.

## Common pitfalls

> [!WARNING]
> A Deployment without a readiness probe sends traffic to Pods as soon as the container starts. Add a readiness probe to every Deployment that is behind a Service.

- A Pod removed from the endpoints keeps its established connections until they end.
- A slow rollout may be a failing readiness probe, so read the Events before you restart anything.
- Readiness and liveness checks should differ in purpose, not only in name.
- A probe that calls the Service of its own Pod does not work, because the Pod is not in the endpoints yet.
