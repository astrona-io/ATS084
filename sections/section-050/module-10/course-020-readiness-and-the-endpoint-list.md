# Readiness And The Endpoint List

The result of a readiness probe does not stay on the node. The kubelet writes it into the pod status, the control plane copies it into the EndpointSlices of every Service that selects the pod, and the nodes turn it into forwarding rules. Each step takes a little time, and that time is when clients see errors. This page follows the path and shows how long it takes.

## Switch one pod off and watch

podinfo can switch its own readiness. A POST request to `/readyz/disable` makes `/readyz` fail, and `/readyz/enable` makes it pass again. Pick one `probe` pod, read its IP address, and switch it off from the `shuttle` pod:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
POD_IP=$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.status.podIP}')
kubectl -n starfleet exec shuttle -- curl -s -X POST "http://$POD_IP:9898/readyz/disable"
```

Wait about 30 seconds, then read the pod and the endpoint conditions of the `probe` Service:

```sh
kubectl -n starfleet get pod "$POD"
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
```

The pod shows `0/1` in the `READY` column and zero restarts: the container runs, but it is not ready. The endpoint with that pod's address is still in the slice, now with `"ready":false`. The pod did not leave the list; its endpoint changed state. Switch it back on before you go on:

```sh
kubectl -n starfleet exec shuttle -- curl -s -X POST "http://$POD_IP:9898/readyz/enable"
```

## From probe to endpoint

Several components took part in what you just saw, one after the other:

![Diagram: the kubelet sets the pod Ready condition, the EndpointSlice controller updates the endpoint conditions, and kube-proxy on every node updates its rules](images/probe-to-endpoint.svg)

The picture shows the four hops of one readiness change from the probe to the node rules.

1. The kubelet runs the readiness probe. After `failureThreshold` failures in a row, it sets the pod condition `Ready` to `False`. After `successThreshold` successes in a row, it sets it back to `True`.
2. The EndpointSlice controller in `kube-controller-manager` watches pods. When the `Ready` condition changes, it updates the endpoint of that pod in the slices of every Service that selects it.
3. kube-proxy, or the data path of the network plugin, watches the slices on every node and rewrites the node rules so that new connections go only to ready endpoints.
4. New connections after that point no longer reach the pod. Connections that are already open stay open; this step does not close them.

The kubelet hop costs up to one probe period per counted failure, and the watch hops add a short delay. Take a readiness probe with `periodSeconds: 5` and `failureThreshold: 2`. The application stops serving at second 0. The checks at second 5 and second 10 fail, so the kubelet marks the pod not ready at about second 10. The controller and the node rules need a little more time, so new connections stop at roughly second 11 to 15. A client without retries can see up to 15 seconds of errors. Halving the period halves that window and doubles the probe traffic. On the way back, one success is enough with `successThreshold: 1`; a value of 3 waits for 15 seconds of passing checks, which protects against flapping at the cost of a slower return.

## The three conditions of an endpoint

The `conditions` field you printed has three entries, and each answers a different question:

| Condition | Meaning |
| --- | --- |
| `serving` | The pod's `Ready` condition is true. It stays true for a pod that is shutting down and still passes its readiness probe |
| `terminating` | The pod has a deletion timestamp: it is shutting down |
| `ready` | `serving` and not `terminating`. Normal Service traffic uses only these endpoints |

In normal operation `ready` and `serving` are true and `terminating` is false. A pod that fails its readiness probe has `ready` and `serving` false. A pod that is being deleted always has `ready` false and `terminating` true, while `serving` keeps following its readiness probe. That last state lets kube-proxy and load balancers drain connections from a pod that is stopping, which matters when pods shut down. One setting changes the meaning of `ready`: on a Service with `publishNotReadyAddresses: true`, the controller sets `ready` to true for every endpoint.

## Readiness during a rollout

A Deployment replaces pods in steps, and readiness decides when each step may go on. A new pod joins the Service only when its readiness probe passes, and the Deployment controller counts it as available only after it has been ready for `minReadySeconds` (0 by default). A Deployment without a readiness probe treats a started container as ready at once, so pods receive traffic before the application can answer, and clients see errors during every rollout. A readiness probe is the cheapest way to make a rollout safe.

The rollout also exposes a wrong probe. If the new pods never become ready, the Deployment controller stops after it has created its surge pods, and the old pods keep serving. `kubectl rollout status` waits, and the Deployment reports that it exceeded its progress deadline.

## Read the symptoms

`kubectl get pods` shows `READY` as ready containers over all containers, and `RESTARTS` as the number of container restarts. A pod at `0/1` with zero restarts has a failing readiness probe or a startup that has not finished. A pod with a growing restart count has a failing liveness or startup probe, or a process that crashes. `kubectl describe pod` lists the probe failures in its `Events` with the reason, for example the HTTP status code that the kubelet received.

You now know how a readiness result becomes the `ready` condition that Services use. So far only the probes of the pod's own containers decided that result. Sometimes another system must also agree before a pod gets traffic, and sometimes clients need to see pods that are not ready at all.

## Common pitfalls

> [!WARNING]
> - A Deployment without a readiness probe sends traffic to pods as soon as their containers start.
> - A pod that becomes not ready keeps its open connections; only new connections avoid it.
> - A very short period with a threshold of 1 makes a pod flap on one slow answer, and each flap updates the rules on every node.
> - A slow rollout often means a failing readiness probe. Read the pod events before you restart anything.
> - A probe that calls the Service of its own pod fails while the pod is not ready, because the pod is not a ready endpoint yet.
