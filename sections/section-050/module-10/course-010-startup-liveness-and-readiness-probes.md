# Startup, Liveness And Readiness Probes

A container that runs is not always a container that works. A web server may still be loading its cache, it may be stuck in a deadlock, or it may be too busy to answer for a moment. Kubernetes cannot see any of this from the outside unless you tell it how to check. Probes are those checks, and choosing the wrong one is the most common cause of Services that flap or never become ready.

## Look at a probe first

The `probe` Deployment in your playground already has one probe. Read it, then read the `Ready` condition of each pod:

```sh
kubectl -n starfleet get deployment probe -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}{"\n"}'
kubectl -n starfleet get pod -l app=probe -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.conditions[?(@.type=="Ready")].status}{"\n"}{end}'
```

The first command prints a readiness probe with an `httpGet` on path `/readyz` and port 9898, and the default timing fields that the API server filled in. The second prints each pod name with `True`, because podinfo answers `/readyz` with a success code. The kubelet on the node of each pod runs this check every 10 seconds and writes the result into the pod status. The rest of this page explains what the three kinds of probes do with such a result.

## The three probes

Each probe answers a different question, and the kubelet reacts differently when the answer is no.

A **readiness probe** asks whether the container can serve requests now. When it fails, the kubelet sets the pod condition `Ready` to `False`, and the EndpointSlice controller marks the pod's endpoint as not ready, so the Services that select the pod stop sending it new connections. The container is not restarted. The probe keeps running, so the pod returns to the Services as soon as the probe passes again.

A **liveness probe** asks whether the container still works at all. When it fails often enough, the kubelet kills the container, and the restart policy of the pod starts a new one. Use it for faults that a restart can fix, such as a deadlock. It does not remove the pod from Services by itself, although a container that is restarting is not ready for a while.

A **startup probe** asks whether the application has finished starting. While a startup probe is defined and has not passed yet, the kubelet does not run the liveness and readiness probes. After its first success, the startup probe stops and the other two take over. If it never passes within its limit, the kubelet kills the container just as for a liveness failure. It exists for slow starts: it lets you keep a strict liveness probe without killing a container that is still starting.

| Probe | When it fails | When it runs |
| --- | --- | --- |
| Startup | The kubelet restarts the container | Until its first success |
| Liveness | The kubelet restarts the container | After startup, for the life of the container |
| Readiness | The endpoint becomes not ready | After startup, for the life of the container |

The three probes share the same building blocks: a mechanism that performs the check and a set of timing fields that decide how often it runs and when a result counts.

## The four mechanisms

Each probe uses exactly one mechanism:

- `httpGet` sends an HTTP GET request to a path and port on the pod's IP address. A status code from 200 to 399 is a success. Any other code, a refused connection or a timeout is a failure.
- `tcpSocket` opens a TCP connection to a port. Success only means that something accepted the connection, not that the application can serve.
- `exec` runs a command inside the container. Exit code 0 is a success. The kubelet starts a new process for every run, so give it a long period.
- `grpc` calls the standard gRPC Health Checking Protocol on a port. The application must implement that protocol. The optional `service` field names the service to ask about; without it, the probe asks about the server as a whole.

The gRPC mechanism became stable in Kubernetes 1.27. It looks like this:

```yaml
readinessProbe:
  grpc:
    port: 9090
    service: ready
  periodSeconds: 5
```

The kubelet connects to the pod's IP address, not to a name, and by default it uses plain gRPC without TLS. A gRPC probe has no special error codes: every error, including a refused connection, counts as a failure.

For every mechanism, the kubelet runs the check from the node, straight to the pod's address. The request never passes through a Service. In clusters where a NetworkPolicy or a host firewall blocks traffic from the node to the pod, `httpGet`, `tcpSocket` and `grpc` probes fail even though the application is healthy.

## The timing fields

Every probe has the same five timing fields:

| Field | Default | Meaning |
| --- | --- | --- |
| `initialDelaySeconds` | 0 | Time to wait after the container starts before the first check |
| `periodSeconds` | 10 | Time between two checks |
| `timeoutSeconds` | 1 | Time to wait for one answer |
| `successThreshold` | 1 | Successes in a row that count as success |
| `failureThreshold` | 3 | Failures in a row that count as failure |

Liveness and startup probes must use `successThreshold: 1`. Only a readiness probe may ask for more successes in a row.

The time a probe needs to act is about `periodSeconds` multiplied by `failureThreshold`, plus up to one timeout. With the defaults, the kubelet restarts a container about 30 seconds after it stops answering its liveness probe. A startup probe with `periodSeconds: 2` and `failureThreshold: 30` gives the application up to 60 seconds to start.

## A pattern for a slow application

Those numbers combine into a pattern for an application that needs up to a minute to start:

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

The startup probe gives the application 60 seconds and checks often, so a fast start is noticed quickly. After it passes, the liveness probe checks every 10 seconds with the default threshold, and the readiness probe checks every 5 seconds.

## What each endpoint should check

The path a probe calls matters as much as its timing. The liveness endpoint should check only the process itself. If it also checks a database, a database outage fails the liveness probe on every pod, and the kubelet restarts all of them, which does not repair the database. The readiness endpoint may include a dependency that the pod truly needs to serve, but be careful: if every pod depends on the same service, all pods become not ready at once and the Service has no endpoints left.

podinfo follows this split. `/healthz` answers as long as the process runs, and `/readyz` answers only while the application accepts traffic. You can now choose a probe, a mechanism and its timing. What you cannot see yet is how a readiness result reaches the clients of a Service, which is the path the next page follows.

## Common pitfalls

> [!WARNING]
> - A liveness probe that is stricter than the start time of the application restarts the container in a loop. Add a startup probe instead of a long `initialDelaySeconds`.
> - A liveness probe that checks a shared dependency restarts every pod when that dependency fails.
> - `tcpSocket` passes as soon as the port is open, often before the application can serve.
> - The default `timeoutSeconds: 1` is short for a busy application, so slow answers count as failures.
> - A gRPC probe uses plain gRPC by default; a server that only accepts TLS fails the probe.
