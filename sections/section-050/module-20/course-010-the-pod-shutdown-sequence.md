# The Pod Shutdown Sequence

When you delete a pod, nothing stops at once. The API server records the request, and several components react to it, each on its own schedule. Most of the failed requests that clients see during a rollout come from the gap between those components. This page follows the sequence, shows the gap, and closes it.

## Delete a pod and watch its endpoint

Start with what you can see. Read the grace period of one `probe` pod, delete the pod without waiting, and read the endpoint conditions of the `probe` Service right away:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.terminationGracePeriodSeconds}{"\n"}'
kubectl -n starfleet delete pod "$POD" --wait=false
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
```

The first command prints `30`, the default grace period in seconds. If you are quick enough, the slice shows the deleted pod's address with `"ready":false` and `"terminating":true`, next to the address of its replacement. podinfo exits quickly on the stop signal, so the terminating endpoint may already be gone when you look. Either way, the pod was marked as terminating before its process ended. What happens in between is the sequence below.

## The sequence

The steps run in this order, and the component that runs each one matters:

1. The API server sets `metadata.deletionTimestamp` on the pod, and `kubectl` shows the pod as `Terminating`. The grace period, `terminationGracePeriodSeconds`, starts to count down.
2. Two components react at the same time. The kubelet on the pod's node starts to stop the containers. The EndpointSlice controller sets the pod's endpoint to `ready: false` and `terminating: true`.
3. The kubelet runs the `preStop` hook of each container that has one and waits for it to finish. The hook time counts against the grace period.
4. The kubelet sends `SIGTERM` to the main process of each container.
5. The application finishes the requests it has and exits.
6. If a container still runs when the grace period ends, the kubelet sends `SIGKILL`, which the process cannot catch.
7. The kubelet reports the end of the pod, and the API server removes the object.

Step 2 is where the trouble starts, because the two components do not wait for each other.

## The race

The endpoint update has a long way to go. The EndpointSlice controller writes the slice, the API server sends the change to kube-proxy on every node, and each kube-proxy rewrites its rules. On a busy cluster this takes a second or more. The kubelet, on the other hand, can send `SIGTERM` within milliseconds. An application that exits as soon as it gets the signal is gone while some nodes still send new connections to it. Those connections are refused or reset, and clients see a burst of errors at every rollout.

![Diagram: after the delete, the kubelet sends SIGTERM while kube-proxy still forwards to the pod; with a preStop sleep, the endpoint is removed everywhere before SIGTERM](images/shutdown-race.svg)

The picture compares the two timelines: without a hook, connections arrive after the process has exited; with a 5-second `preStop` sleep, the node rules change first.

The fix is to keep the pod serving while the endpoint removal spreads. A `preStop` hook that waits a few seconds delays `SIGTERM` by that much. The simplest hook is the `sleep` action, which the kubelet runs itself, so the image needs no shell and no `sleep` program. It became stable in Kubernetes 1.34:

```yaml
lifecycle:
  preStop:
    sleep:
      seconds: 5
```

Older manifests use an `exec` hook that runs `sh -c "sleep 5"`. It does the same thing, but only in images that contain a shell, and many minimal images do not. The application can also solve the race itself: keep serving for a few seconds after `SIGTERM`, then stop. Both ways give the nodes time to update.

## Add a preStop hook

Give the `probe` Deployment a hook and a longer grace period. Save this as `deployment-probe.yaml`:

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

Apply it and wait for the rollout:

```sh
kubectl apply -f deployment-probe.yaml
kubectl -n starfleet rollout status deployment/probe
```

Now repeat the delete and read the slice right away:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet delete pod "$POD" --wait=false
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
```

This time the terminating endpoint stays visible for at least 5 seconds, with `"ready":false`, `"serving":true` and `"terminating":true`: the pod still passes its readiness probe, it is simply on its way out. During those seconds the nodes stop sending it new connections, and only then does the kubelet send `SIGTERM`.

## Sizing the grace period

The grace period must cover the `preStop` hook and the time the application needs to finish its requests. The countdown starts before the hook runs, so a 5-second hook in a 30-second grace period leaves 25 seconds after `SIGTERM`. If the hook itself runs past the grace period, the kubelet grants a one-time extension of 2 seconds and then sends the signal anyway. A grace period that is too short makes the kubelet send `SIGKILL` and cut open requests. A very long one slows down every rollout and every drain, because both wait for it.

The default of 30 seconds suits most web services. Workers that finish long jobs need more; small stateless services that close quickly can use less. A liveness probe may also set its own `terminationGracePeriodSeconds`, which applies only when the kubelet kills the container because that probe failed, so a stuck process does not get the full time of a normal shutdown.

## What the process must do

`SIGTERM` goes to the process with process ID 1 in the container. If the container starts a shell script that launches the application, the shell is process 1, and many shells do not pass the signal on. The application then never gets `SIGTERM` and is killed when the grace period ends. Use `exec` in the script so that the application replaces the shell, or start the application directly. After the signal, a well-behaved server stops accepting new connections, finishes the open requests, closes its resources and exits.

## Terminating endpoints and kube-proxy

The `serving` condition of a terminating endpoint has one more use. Normal Service traffic ignores terminating endpoints. But when every endpoint of a Service is terminating, kube-proxy may still send traffic to the ones that are serving rather than drop it. This matters most for a Service with `externalTrafficPolicy: Local`: when all local endpoints of a node are terminating, kube-proxy on that node keeps forwarding to them while the external load balancer notices the change, so connections drain instead of failing. This behavior became stable in Kubernetes 1.28.

## Other ways a pod ends

A node drain, a preemption by a pod with a higher priority and the cluster autoscaler all end pods through the same sequence, so the hook and the grace period protect all of them. Only a node that fails suddenly skips it: the containers get no signal, and the control plane removes the pods after it marks the node as not ready and a timeout passes. `kubectl delete pod --grace-period=0 --force` also skips the sequence: the API server removes the object at once, while the containers may still be running on the node.

You now know how one pod leaves a Service without losing requests. What the sequence does not limit is how many pods leave at the same time, which is the job of the rollout settings and the disruption budget.

## Common pitfalls

> [!WARNING]
> - The grace period countdown includes the `preStop` hook. A hook that sleeps longer than the grace period leaves no time for the application.
> - An `exec` hook with `sleep` fails in an image without a shell; use the `sleep` action.
> - A shell script as process 1 may not pass `SIGTERM` on, so the application is killed after the full grace period.
> - `--grace-period=0 --force` removes the pod from the API while its containers may still run.
