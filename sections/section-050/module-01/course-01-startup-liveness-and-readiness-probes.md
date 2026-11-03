---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Startup, Liveness And Readiness Probes

The kubelet runs probes inside the node and reports the results in the Pod status. Each of the three probes has its own question and its own consequence. Mixing them up is the most common cause of Services that flap or never become ready.

## The three probes

A readiness probe asks whether the container can serve requests now. If it fails, the kubelet sets the `Ready` condition of the Pod to false, and the Pod is removed from the ready endpoints of its Services. The container is not restarted, and the probe keeps running, so the Pod returns when the probe passes again.

A liveness probe asks whether the container is still working. If it fails often enough, the kubelet kills the container and the restart policy starts a new one. It is meant for deadlocks that a restart can fix. It does not remove the Pod from Services by itself, although a restarting container is not ready for a while.

A startup probe asks whether the application has finished starting. While a startup probe is defined and has not passed, the kubelet does not run the liveness and readiness probes. After it passes once, it stops and the other two take over. If it never passes within its limit, the container is killed like a liveness failure. It exists for slow starts, because it lets you use a strict liveness probe without killing a container that is still starting.

| Probe | On failure | Runs |
| --- | --- | --- |
| Startup | Container is restarted | Until the first success |
| Liveness | Container is restarted | After startup, for the life of the container |
| Readiness | Pod leaves the endpoints | After startup, for the life of the container |

## The mechanisms

Each probe uses exactly one mechanism.

- `httpGet` sends an HTTP request to a path and port on the Pod address. A status code from 200 to 399 is success. Anything else, and a timeout, is failure.
- `tcpSocket` opens a TCP connection to a port. Success means the connection was accepted. It proves that something listens and nothing more.
- `exec` runs a command inside the container. Exit code 0 is success. It costs a new process on every run, so use a long period.
- `grpc` calls the gRPC health checking protocol on a port. The application must implement that protocol.

The probe runs on the node, and the kubelet connects to the Pod address. The probe request therefore does not pass through a Service, and a NetworkPolicy that blocks the node can break `httpGet` probes in some clusters.

## The timing fields

Every probe has the same timing fields.

| Field | Default | Meaning |
| --- | --- | --- |
| `initialDelaySeconds` | 0 | Wait after the container starts before the first probe |
| `periodSeconds` | 10 | Time between probes |
| `timeoutSeconds` | 1 | Time to wait for one answer |
| `successThreshold` | 1 | Consecutive successes needed to count as success |
| `failureThreshold` | 3 | Consecutive failures needed to count as failure |

Liveness and startup probes must have `successThreshold` 1. Only a readiness probe may use a higher value.

The time to react to a fault is about `periodSeconds` multiplied by `failureThreshold`, plus up to one timeout. With the defaults a container is restarted 30 seconds after it stops answering. A startup probe with `periodSeconds: 2` and `failureThreshold: 30` allows 60 seconds for the application to start.

## A pattern for a slow application

For an application that needs up to a minute to start, use these settings together:

```yaml
startupProbe:
  httpGet:
    path: /healthz
    port: 9898
  periodSeconds: 2
  failureThreshold: 30
livenessProbe:
  httpGet:
    path: /healthz
    port: 9898
  periodSeconds: 10
readinessProbe:
  httpGet:
    path: /readyz
    port: 9898
  periodSeconds: 5
```

The startup probe gives the application 60 seconds. After that, the liveness probe checks every 10 seconds with the default threshold, and the readiness probe checks every 5 seconds.

## What each endpoint should check

The liveness endpoint should check only the process itself. If it also checks a database, a database outage fails the probe on every Pod, and Kubernetes restarts all of them, which does not repair the database. The readiness endpoint may include dependencies that the Pod needs to serve, but be careful: if every Pod depends on the same service, all Pods become unready at once and the Service has no endpoints.

## Try it

Read the probe settings of the playground Deployment and the readiness state of its Pods:

```sh
kubectl -n starfleet get deployment probe -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}{"\n"}'
kubectl -n starfleet get pods -l app=probe
kubectl -n starfleet get pod -l app=probe -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.conditions[?(@.type=="Ready")].status}{"\n"}{end}'
```

The Deployment has a readiness probe and no liveness probe. The last command prints the `Ready` condition of each Pod.

## Common pitfalls

> [!WARNING]
> A liveness probe that is stricter than the application start time restarts the container in a loop. Use a startup probe or a longer delay.

- A readiness probe that never passes leaves the Service without endpoints, although the Pods are running.
- A liveness probe that checks a shared dependency restarts every Pod when the dependency fails.
- `tcpSocket` passes as soon as the port is open, before the application can serve.
- The default `timeoutSeconds` of 1 is short for a busy application.
