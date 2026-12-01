# Endpoint Availability Capstone — Solution

You solve this lab with one new version of the Deployment `api`, one PodDisruptionBudget and a status patch on each new pod. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: find the fault

Look at the pods and the events of one of them:

```sh
kubectl -n starfleet-084-050-cap get pods -l app=api
kubectl -n starfleet-084-050-cap describe pod -l app=api | grep -A3 -i 'liveness'
```

The `RESTARTS` column keeps growing, and the events show the liveness probe failing on `/not-a-real-path`. Each failed liveness probe ends in a restart, so the pods never stay up long.

## Step 2: fix the probes (check `probes-fixed`)

The liveness probe must check a path that answers while the process works, `/healthz`. A readiness probe on `/readyz` keeps a pod out of the Service until it can serve.

Every change to the Deployment goes into one file. Save this as `deployment-api.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: starfleet-084-050-cap
spec:
  replicas: 3
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      terminationGracePeriodSeconds: 40
      readinessGates:
      - conditionType: starfleet.io/lb-registered
      containers:
      - name: api
        image: ghcr.io/stefanprodan/podinfo:6.15.0
        ports:
        - containerPort: 9898
        livenessProbe:
          httpGet:
            path: /healthz
            port: 9898
          initialDelaySeconds: 5
          periodSeconds: 5
          failureThreshold: 2
        readinessProbe:
          httpGet:
            path: /readyz
            port: 9898
          periodSeconds: 5
        lifecycle:
          preStop:
            sleep:
              seconds: 5
```

You apply this file in Step 5.

## Step 3: add the readiness gate (check `readiness-gate`)

A readiness gate adds an extra condition that must be `True` before the kubelet marks the pod `Ready`. The kubelet does not set this condition. Another controller, usually a load balancer controller, sets it through the `status` subresource of the pod. Until the condition exists and is `True`, the pod keeps `Ready` at `False`, even when every container is ready, and the EndpointSlice controller lists it as not ready.

The `readinessGates` list in the file above adds the gate. In this lab nobody runs the controller, so you set the condition yourself after the new pods exist, in Step 5.

## Step 4: set the shutdown settings and the budget (checks `graceful-shutdown` and `disruption-budget`)

The `preStop` hook with the `sleep` action keeps the container serving for 5 seconds after the pod is deleted, while the nodes remove the endpoint from their Service rules. The grace period of 40 seconds covers the hook and the shutdown of the application. Both are already in `deployment-api.yaml`.

The budget allows at most one `api` pod to be disrupted by an eviction at a time. `unhealthyPodEvictionPolicy: AlwaysAllow` lets a drain evict a running pod that is not ready, so a broken pod cannot block a node drain.

Save this as `pdb-api.yaml`:

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: api-pdb
  namespace: starfleet-084-050-cap
spec:
  maxUnavailable: 1
  unhealthyPodEvictionPolicy: AlwaysAllow
  selector:
    matchLabels:
      app: api
```

## Step 5: roll out and register the pods (check `rolled-out`)

Apply both files:

```sh
kubectl apply -f deployment-api.yaml
kubectl apply -f pdb-api.yaml
```

The new pods start, pass their probes and then wait for the gate. The `READY` column counts ready containers, so it can show `1/1` while the `READINESS GATES` column of the wide output still shows `0/1`:

```sh
kubectl -n starfleet-084-050-cap get pods -l app=api -o wide
```

Set the condition on each pod. `kubectl patch` with `--subresource=status` changes the pod status, which a normal patch cannot do. The strategic merge patch adds the condition next to the conditions that the kubelet keeps:

```sh
for pod in $(kubectl -n starfleet-084-050-cap get pods -l app=api -o name); do
  kubectl -n starfleet-084-050-cap patch "$pod" --subresource=status \
    -p '{"status":{"conditions":[{"type":"starfleet.io/lb-registered","status":"True"}]}}'
done
```

The rollout creates new pods one or two at a time, so run the loop again each time new pods show up, until the rollout ends:

```sh
kubectl -n starfleet-084-050-cap rollout status deployment/api --timeout=10s
```

When the rollout reports success, run the loop one last time so every pod carries the condition.

## Step 6: test the endpoints and the Service

All three pods must be ready endpoints. Then send a request through the Service; the command must print `200`:

```sh
kubectl -n starfleet-084-050-cap get endpointslices -l kubernetes.io/service-name=api -o wide
kubectl -n starfleet-084-050-cap exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://api:9898/readyz
```

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not try to set the gate condition with a normal `kubectl patch` or `kubectl edit`. Without `--subresource=status`, the API server ignores changes to `status`.
>
> Do not patch the pods before you apply the new Deployment. The rollout replaces them, and the new pods start without the condition.
>
> Do not set both `maxUnavailable` and `minAvailable` in `api-pdb`. The API server rejects a budget with both fields.
