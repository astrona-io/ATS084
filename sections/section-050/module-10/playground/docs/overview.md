---
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Playground Guide: Probes And Endpoint Readiness

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-050-01)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-050-01" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module.

## Look at the starting state

This playground is a two-node `kind` cluster that runs Kubernetes v1.37. The `starfleet` namespace runs the `probe` Deployment, two podinfo pods on port 9898 with a readiness probe on `/readyz`, behind the `probe` Service, and a `shuttle` client pod with `curl`. The `outpost` namespace runs the `drifter` client pod. List the pods and the endpoints of the `probe` Service:

```sh
kubectl -n starfleet get pods -o wide
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o yaml
```

Each `probe` pod appears as one endpoint with the conditions `ready`, `serving` and `terminating`. The kubelet sets the pod's `Ready` condition from the readiness probe, and the EndpointSlice controller copies it into these conditions.

## Switch a pod off and on

podinfo turns its own readiness off after a POST request to `/readyz/disable`. Send one from `shuttle` to the first `probe` pod:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
POD_IP=$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.status.podIP}')
kubectl -n starfleet exec shuttle -- curl -s -X POST "http://$POD_IP:9898/readyz/disable"
```

Wait about 30 seconds, the default period of 10 seconds times the default threshold of 3. Then check the pod and its endpoint:

```sh
kubectl -n starfleet get pod "$POD"
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
kubectl -n starfleet describe pod "$POD"
```

The pod shows `0/1` and no restarts, its endpoint shows `"ready":false`, and the events of `kubectl describe` list the failed readiness probe. Turn it back on with `/readyz/enable`:

```sh
kubectl -n starfleet exec shuttle -- curl -s -X POST "http://$POD_IP:9898/readyz/enable"
```

## Add a gate and a peer Service

A readiness gate keeps a pod not ready until another controller sets a condition. Save this as `deployment-gated.yaml`:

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

Then check the gate, set the condition through the `status` subresource, and check again:

```sh
kubectl -n starfleet get pods -l app=gated -o wide
GATED=$(kubectl -n starfleet get pod -l app=gated -o name)
kubectl -n starfleet patch "$GATED" --subresource=status \
  -p '{"status":{"conditions":[{"type":"starfleet.io/lb-registered","status":"True"}]}}'
kubectl -n starfleet get pods -l app=gated -o wide
```

The `READINESS GATES` column changes from `0/1` to `1/1`.

A headless Service with `publishNotReadyAddresses: true` publishes every selected pod, ready or not. Save this as `service-probe-peers.yaml`:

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

Then disable one `probe` pod again and compare the endpoints of `probe` and `probe-peers`. The same address is `"ready":false` in the first and `"ready":true` in the second.

## Common pitfalls

> [!WARNING]
> - The endpoint of a pod that is not ready stays in the slice with `ready: false`; look at the conditions, not only at the list of addresses.
> - A normal `kubectl patch` cannot set a gate condition; it needs `--subresource=status`.
> - Turn the disabled pod back on with `/readyz/enable` before you move on, or the `probe` Service keeps one endpoint fewer.
