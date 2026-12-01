# Readiness Gates And Not-Ready Addresses

The readiness probe looks only at the pod's own containers. Two common situations need more than that. A cloud load balancer that sends traffic straight to pod addresses must register a new pod before the pod is useful, and the probe knows nothing about it. A clustered database needs its members to find each other before any of them is ready, but a normal Service hides pods that are not ready. Kubernetes has one setting for each case: readiness gates on the pod, and `publishNotReadyAddresses` on the Service.

## A pod that waits for a gate

A readiness gate is an extra pod condition that must be `True` before the kubelet marks the pod `Ready`. You list the gate in `spec.readinessGates`; some other controller sets the condition. The example below uses a pod that nobody registers yet. Save this as `deployment-gated.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: gated
  namespace: starfleet
spec:
  replicas: 1
  selector:
    matchLabels:
      app: gated
  template:
    metadata:
      labels:
        app: gated
    spec:
      readinessGates:
      - conditionType: starfleet.io/lb-registered
      containers:
      - name: gated
        image: ghcr.io/stefanprodan/podinfo:6.15.0
        ports:
        - containerPort: 9898
        readinessProbe:
          httpGet:
            path: /readyz
            port: 9898
```

Apply it:

```sh
kubectl apply -f deployment-gated.yaml
```

Then check the pod with the wide output, which adds a `READINESS GATES` column:

```sh
kubectl -n starfleet get pods -l app=gated -o wide
kubectl -n starfleet get pod -l app=gated -o jsonpath='{range .items[0].status.conditions[*]}{.type}{"="}{.status}{"\n"}{end}'
```

The `READY` column counts ready containers and shows `1/1`, because the readiness probe passes. The `READINESS GATES` column shows `0/1`. The list of conditions shows `ContainersReady=True` but `Ready=False`, and no condition named `starfleet.io/lb-registered` at all. A missing gate condition counts as `False`, so the kubelet keeps the pod out of every Service.

## Open the gate

In a real cluster, a load balancer controller adds the condition after it has registered the pod. Here you play that controller. The condition lives in the pod status, and the API server accepts changes to the status only through the `status` subresource, so the patch needs `--subresource=status`:

```sh
GATED=$(kubectl -n starfleet get pod -l app=gated -o name)
kubectl -n starfleet patch "$GATED" --subresource=status \
  -p '{"status":{"conditions":[{"type":"starfleet.io/lb-registered","status":"True"}]}}'
```

This is a strategic merge patch. The `conditions` list merges on the field `type`, so the patch adds the new condition and keeps the conditions that the kubelet maintains. Run the two read commands again. The `READINESS GATES` column now shows `1/1`, and `Ready` is `True`.

![Diagram: the pod is Ready only when the readiness probe passes and every readiness gate condition is True](images/readiness-gate.svg)

The picture shows that the kubelet combines the probe result and the gate condition into the one `Ready` condition that Services read.

Three rules follow from this. The condition type must be a valid label key, so it usually carries a domain prefix such as `starfleet.io/`. The gate applies to every new pod: when the Deployment replaces a pod, the new pod starts without the condition and waits again, which is the point of the gate. And a gate can hold up a rollout, because the Deployment controller waits for new pods to become ready. If the controller that sets the condition is down, the rollout stops. Remove the example when you are done:

```sh
kubectl delete -f deployment-gated.yaml
```

## Publish pods that are not ready

The opposite problem shows up in clustered applications. When three members of a database start together, each one is not ready until it has found the others, but a normal Service lists only ready endpoints, so the members cannot find each other. `publishNotReadyAddresses: true` on a Service tells the EndpointSlice controller to publish every selected pod and to set `ready` to true on all of them, whatever their probes say. The usual pairing is a headless Service, one with `clusterIP: None`, whose DNS name answers with the pod addresses themselves.

Create a peer Service for the `probe` pods. Save this as `service-probe-peers.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-peers
  namespace: starfleet
spec:
  clusterIP: None
  publishNotReadyAddresses: true
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe-peers.yaml
```

Then switch one `probe` pod off as before, wait about 30 seconds, and compare the endpoints of the two Services:

```sh
POD_IP=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].status.podIP}')
kubectl -n starfleet exec shuttle -- curl -s -X POST "http://$POD_IP:9898/readyz/disable"
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-peers -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
```

In the slices of `probe`, the disabled pod's endpoint has `"ready":false`. In the slices of `probe-peers`, the same address has `"ready":true`, because the Service publishes it on purpose, while `serving` still shows the real probe result. Switch the pod back on with `/readyz/enable`.

Use this setting only on a Service meant for discovery among peers. On a Service that ordinary clients call, it sends them to pods that cannot answer. That is why the usual design has two Services over the same pods: a normal one for clients and a headless one with `publishNotReadyAddresses` for the members.

You can now hold a pod back until an outside system agrees, and publish pods before they are ready when the application needs it. Both settings act on the start of a pod's life. The end of its life, when it is deleted while it still has clients, has its own sequence and its own race.

## Common pitfalls

> [!WARNING]
> - A normal `kubectl patch` or `kubectl edit` cannot set a gate condition. The condition is part of the pod status, so use `--subresource=status`.
> - A gate whose controller is not running keeps every new pod not ready and stops each rollout.
> - A condition type that is not a valid label key, for example one with spaces, is rejected by the API server.
> - `publishNotReadyAddresses: true` on a client-facing Service sends traffic to pods that fail their readiness probe.
