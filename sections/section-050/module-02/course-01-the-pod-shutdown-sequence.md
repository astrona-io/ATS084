---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# The Pod Shutdown Sequence

When you delete a Pod, nothing stops at once. The API server sets a deletion timestamp, and several components react independently. Knowing the order and the timing explains the failed requests that appear during rollouts and shows how to remove them.

## The sequence

1. The API server sets `metadata.deletionTimestamp` on the Pod and the Pod enters the state `Terminating`. The grace period starts. Its length is `terminationGracePeriodSeconds`, which is 30 seconds by default.
2. At the same time, two things start on different components. The kubelet starts the shutdown of the containers, and the EndpointSlice controller marks the endpoint of the Pod as not ready and terminating.
3. The kubelet runs the `preStop` hook of each container if one exists, and waits for it to finish. The hook time counts against the grace period.
4. The kubelet sends the signal `SIGTERM` to the main process of each container.
5. The application should finish the requests that it has and exit.
6. If the containers are still running when the grace period ends, the kubelet sends `SIGKILL`, which cannot be handled.
7. The kubelet reports the end of the Pod and the API server removes the object.

Steps 2 and 3 run in parallel, and this is the source of the problem.

## The race

The endpoint update travels through the controller, the API server and the watchers on every node before the node rules change. This takes a short time, often a second or a few seconds on a busy cluster. The kubelet may send `SIGTERM` within milliseconds. If the application exits on the signal at once, new connections that were still sent to the Pod by nodes that have not updated their rules are refused or reset. Clients see a burst of errors at every rollout.

The fix is to let the Pod keep serving while the endpoint removal spreads. Two settings do that.

A `preStop` hook that waits delays `SIGTERM`. A simple hook is a sleep of a few seconds:

```yaml
lifecycle:
  preStop:
    exec:
      command: ["sh", "-c", "sleep 5"]
```

Newer Kubernetes versions also have a `sleep` action for hooks, which needs no shell in the image. The image of an application without a shell cannot use the `exec` form.

The application itself can also keep serving after `SIGTERM` for a drain time and then exit. Both ways give the nodes time to update.

## Sizing the grace period

The grace period must cover the `preStop` time and the time the application needs to finish its requests. If the delay is 5 seconds and the application needs up to 20 seconds to finish, a grace period of 30 seconds is enough with a margin. A grace period that is too short makes the kubelet send `SIGKILL` and cut requests. A very long one slows every rollout and every node drain, because the system waits for it.

The default of 30 seconds suits most web services. Set a longer value for workers that finish jobs and a shorter one for stateless services that close fast.

## What the process must do

The `SIGTERM` goes to the process with the process ID 1 of the container, in most images. If the container starts a shell script that launches the application, the shell is process 1, and many shells do not pass the signal on. The application then never gets `SIGTERM` and is killed after the full grace period. Use `exec` in the script so that the application replaces the shell, or start the application directly.

After the signal, the application should stop accepting new connections, finish the open requests, close its resources and exit. For HTTP servers, close the listener first and wait for the open requests.

## Shutdown caused by a failed probe

When a liveness probe fails, the kubelet kills the container with its own grace period. A liveness probe may set `terminationGracePeriodSeconds` to a value that applies to this kill only, which is useful when a stuck process should not be given the full time. The `preStop` hook also runs before this kill. A container that restarts because of a probe is not a Pod deletion, so the Pod keeps its address and stays in the Service list as unready until the container is ready again.

## Eviction and the same sequence

A node drain, a preemption by a higher priority Pod and the autoscaler all end Pods through the same delete sequence, so the settings on this page apply to all of them. Only a node that fails abruptly skips the sequence: the Pods on it are removed by the control plane after the node is marked not ready and a timeout passes, and the containers get no signal if the node is gone.

## How to observe the timing

Run a loop of requests from a client Pod while you delete a Pod or run a rollout, and count the failed requests. A loop that calls the Service every 100 milliseconds and prints the status code shows a burst of non-200 codes when the shutdown has no delay, and no burst when the `preStop` delay covers the endpoint update. Repeat the test a few times, because the race depends on timing.

## Terminating endpoints

While a Pod terminates, its endpoint has `ready: false`, `serving: true` if the readiness probe still passes, and `terminating: true`. Normal Service traffic ignores it. A node that has no ready endpoint for a Service with `externalTrafficPolicy: Local` can use serving terminating endpoints on that node, which lets a load balancer drain connections without dropping them. This behavior is called proxying terminating endpoints.

## Try it

Delete a Pod from the Service `probe` and watch the endpoint conditions while it terminates:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet get pod $POD -o jsonpath='{.spec.terminationGracePeriodSeconds}{"\n"}'
kubectl -n starfleet delete pod $POD --wait=false
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.conditions}{"\n"}{end}'
kubectl -n starfleet get pods -l app=probe
```

The first command prints the grace period. The slice shows the conditions of the old and new endpoints, and the list of Pods shows the terminating Pod and its replacement.

## Common pitfalls

> [!WARNING]
> `kubectl delete pod --grace-period=0 --force` skips the shutdown sequence. The kubelet does not wait for the containers, and the object is removed from the API at once, so the Pod may still be running on the node.

- A shell script as process 1 may not pass `SIGTERM` to the application.
- The `preStop` hook counts against the grace period and does not extend it.
- A hook that fails or hangs delays the shutdown until the grace period ends.
- A zero grace period leaves no time for the endpoint update.
