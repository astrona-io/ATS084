---
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Playground Guide: Graceful Termination And Disruption

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-050-02)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-050-02" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module.

## Look at the starting state

This playground is a two-node `kind` cluster that runs Kubernetes v1.37. The `starfleet` namespace runs the `probe` Deployment, two podinfo pods on port 9898 with a readiness probe on `/readyz`, behind the `probe` Service, and a `shuttle` client pod with `curl`. The `outpost` namespace runs the `drifter` client pod. Read the shutdown and rollout settings of the `probe` Deployment:

```sh
kubectl -n starfleet get deployment probe -o jsonpath='{.spec.strategy}{"\n"}{.spec.template.spec.terminationGracePeriodSeconds}{"\n"}'
kubectl -n starfleet get pods -o wide
```

The strategy is a rolling update with the defaults of 25 percent, and the grace period is the default of 30 seconds. The pods have no `preStop` hook.

## Add a preStop hook

A `preStop` hook with the `sleep` action keeps a deleted pod serving while every node removes its endpoint. Save this as `deployment-probe.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: probe
  namespace: starfleet
spec:
  replicas: 2
  selector:
    matchLabels:
      app: probe
  template:
    metadata:
      labels:
        app: probe
    spec:
      terminationGracePeriodSeconds: 45
      containers:
      - name: probe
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

Apply it:

```sh
kubectl apply -f deployment-probe.yaml
kubectl -n starfleet rollout status deployment/probe
```

Then delete one pod without waiting and read the endpoint conditions at once:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet delete pod "$POD" --wait=false
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
```

The deleted pod's endpoint shows `"ready":false`, `"serving":true` and `"terminating":true` while the hook runs.

## Add a budget and drain a node

A PodDisruptionBudget limits how many `probe` pods an eviction may take away. Save this as `pdb-probe.yaml`:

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

Then check the budget, drain only the `probe` pods from their node with a time limit, and make the node schedulable again:

```sh
kubectl -n starfleet get poddisruptionbudget probe-pdb
NODE=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].spec.nodeName}')
kubectl drain "$NODE" --pod-selector=app=probe --ignore-daemonsets --timeout=60s
kubectl uncordon "$NODE"
```

With both pods ready, `ALLOWED DISRUPTIONS` is `1`. The drain evicts one pod; when its replacement cannot start on another node, the budget blocks the second eviction until the drain times out.

## Common pitfalls

> [!WARNING]
> - Always run `kubectl uncordon` after a drain test, or no new pod can start on that node.
> - `--grace-period=0 --force` skips the hook and the grace period, so it shows nothing about a graceful shutdown.
> - A budget with `minAvailable: 2` on two pods allows no eviction, and the drain cannot evict either pod.
