# Make A Deployment Safe To Disrupt — Solution

You solve this lab with one new version of the Deployment `web` and one PodDisruptionBudget. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the update strategy, the shutdown settings and the budgets in the namespace:

```sh
kubectl -n starfleet-084-050-02-01 get deployment web -o jsonpath='{.spec.strategy}{"\n"}{.spec.minReadySeconds}{"\n"}{.spec.template.spec.terminationGracePeriodSeconds}{"\n"}'
kubectl -n starfleet-084-050-02-01 get pods -l app=web
kubectl -n starfleet-084-050-02-01 get poddisruptionbudget
```

The strategy uses the defaults of 25 percent, the grace period is 30 seconds and there is no budget. The `minReadySeconds` line is empty because the field is not set.

## Step 2: set the rolling update (check `rollout-strategy`)

`maxUnavailable: 0` means the Deployment controller never takes an old pod away before a new pod is available. `maxSurge: 1` lets it create one extra pod at a time. `minReadySeconds: 5` makes a new pod count as available only after it has been ready for 5 seconds, so a pod that fails right after it starts does not let the rollout go on.

All the changes to the Deployment go into one file. Save this as `deployment-web.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: starfleet-084-050-02-01
spec:
  replicas: 3
  minReadySeconds: 5
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 0
      maxSurge: 1
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      terminationGracePeriodSeconds: 45
      containers:
      - name: web
        image: ghcr.io/stefanprodan/podinfo:6.15.0
        ports:
        - containerPort: 9898
        readinessProbe:
          httpGet:
            path: /readyz
            port: 9898
        lifecycle:
          preStop:
            sleep:
              seconds: 5
```

You apply this file in Step 4.

## Step 3: set the shutdown settings (check `graceful-shutdown`)

When a pod is deleted, the kubelet starts the shutdown at the same moment as the EndpointSlice controller starts to remove the endpoint. The `preStop` hook runs first, so the `sleep` action keeps the container serving for 5 seconds while every node removes the pod from its Service rules. Only then does the kubelet send `SIGTERM`.

The `sleep` action is run by the kubelet and needs no shell or `sleep` program in the image. The grace period of 45 seconds covers the 5 seconds of the hook and the time the application needs to finish its open requests.

## Step 4: roll out and create the budget (checks `rolled-out` and `disruption-budget`)

Apply the Deployment and wait for the rollout:

```sh
kubectl apply -f deployment-web.yaml
kubectl -n starfleet-084-050-02-01 rollout status deployment/web --timeout=300s
```

A PodDisruptionBudget limits voluntary evictions, such as the evictions of `kubectl drain`. With three pods and `minAvailable: 2`, the Eviction API allows one eviction at a time. `unhealthyPodEvictionPolicy: AlwaysAllow` lets a drain evict a running pod that is not ready, even when the budget is not met, so a broken pod cannot block the drain of a node.

Save this as `pdb-web.yaml`:

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: web-pdb
  namespace: starfleet-084-050-02-01
spec:
  minAvailable: 2
  unhealthyPodEvictionPolicy: AlwaysAllow
  selector:
    matchLabels:
      app: web
```

Apply it:

```sh
kubectl apply -f pdb-web.yaml
```

## Step 5: test the budget and the Service

Read the budget. When all three pods are ready, the `ALLOWED DISRUPTIONS` column must show `1`:

```sh
kubectl -n starfleet-084-050-02-01 get poddisruptionbudget web-pdb
kubectl -n starfleet-084-050-02-01 get pods -l app=web
```

Then send a request through the Service. The command must print `200`:

```sh
kubectl -n starfleet-084-050-02-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://web:9898/readyz
```

## Step 6: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not use an `exec` hook with `sleep 5` instead of the `sleep` action. The task asks for the `sleep` action, and an `exec` hook depends on a shell in the image.
>
> Do not set both `minAvailable` and `maxUnavailable` in `web-pdb`. The API server rejects a budget with both fields.
>
> Do not set `minAvailable: 3`. With three replicas, that budget allows no eviction at all and blocks every node drain.
