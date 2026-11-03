---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# The Order Of Checks

A Service call passes through the same stages every time. If you check the stages in order, the first stage that fails is the cause, and you can ignore everything after it. This part describes the stages, the command for each stage and the symptom that points to it.

## Start with the exact symptom

The error text of the client tells you where to look first. Reproduce the failure from a Pod in the same namespace as the failing client, because a call from your laptop takes a different path.

| What the client reports | What it means | Where to look |
| --- | --- | --- |
| `Could not resolve host` or `NXDOMAIN` | The name does not resolve | The name, the namespace and the DNS Service |
| `Connection refused` | A host answered and nothing listens on the port | The target port and the container |
| `Connection timed out` | Packets get no answer | Endpoints, readiness, policy and node rules |
| An HTTP status such as 404 or 503 | The network works | The application or a proxy in front of it |

The difference matters. A refused connection is a fast answer, which means the packet reached a host. A timeout means the packet was dropped or never had a destination.

## Stage 1: the name

Check that the name resolves, and use the full name to remove search list effects. A short name works only in the namespace of the Service. If the full name resolves and the short name does not, the client is in another namespace. If neither resolves, check that the Service exists in the namespace that you expect.

## Stage 2: the Service object

Read the Service with `kubectl get service NAME -o yaml`. Check the type, the selector, the `port` and the `targetPort`. The `port` is what clients call, and the `targetPort` is what the container listens on. Check the protocol too, because the default is TCP.

## Stage 3: the endpoints

An EndpointSlice is the list of Pod addresses that a Service routes to. Every Service with a selector has at least one slice, labelled `kubernetes.io/service-name`. List them:

`kubectl get endpointslices -l kubernetes.io/service-name=NAME`

Read the `ENDPOINTS` column. An empty column means that the Service selects no ready Pod, and this is the most common cause of a timeout. To see readiness, run `kubectl get endpointslices NAME-xxxxx -o yaml` and look at the `conditions` of each endpoint: `ready`, `serving` and `terminating`.

Then compare the selector of the Service with the labels of the Pods: `kubectl get pods --show-labels`. A single character difference selects nothing. An empty selector field is a different case: a Service without a selector has no automatic endpoints.

## Stage 4: the Pods

If the Service selects the right Pods and they are not in the slice as ready, the Pods are not ready. Run `kubectl get pods` and read the `READY` column, then `kubectl describe pod NAME` and read the events and the readiness probe settings. A Pod that is `Running` but not `Ready` is held back by its readiness probe, and the Pod is removed from the endpoints until the probe passes.

Check the container itself: `kubectl logs NAME` shows whether the application started. A container that listens only on `127.0.0.1` accepts calls from inside the Pod and refuses every call from other Pods. It must listen on `0.0.0.0` or on the Pod address.

## Stage 5: the ports

Call the Pod address directly from a client Pod. If the call to the Pod address works and the call to the Service fails, the Service definition is wrong. If both fail, the application is the problem. This single test splits the problem in half.

```sh
POD_IP=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].status.podIP}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://$POD_IP:9898/healthz
```

## Stage 6: the path

When the Pod address works from some clients and not from others, look at what sits between them: a NetworkPolicy that selects the destination Pod, a node that cannot reach another node, or a broken network plugin on one node. These faults need node and packet tools.

## The decision at each stage

1. Name does not resolve: fix the name or the namespace.
2. Service has the wrong ports or protocol: fix the Service.
3. Endpoints empty: fix the selector or the readiness.
4. Pods not ready: fix the probe or the application.
5. Direct Pod call fails: fix the application or the listen address.
6. Direct Pod call works and the Service call fails: check the port mapping again, then the node rules.

## Reading describe output

The command `kubectl describe service NAME` prints the selector, the cluster IP, the ports and the `Endpoints` line in one place. An `Endpoints` line with the value `<none>` is the fastest sign of an empty slice. The `Events` section of `kubectl describe pod` shows probe failures and image problems with their reasons.

## Try it

Run the stage commands against the working Service `probe` so that you know what a healthy result looks like.

```sh
kubectl -n starfleet get service probe -o yaml
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet get pods -l app=probe --show-labels
```

Compare the selector, the labels and the addresses in the slice with the output of `kubectl get pods -o wide`.

## Common pitfalls

> [!WARNING]
> A Pod that is `Running` is not necessarily ready. Always read the `READY` column and the endpoints, and do not stop at the Pod phase.

- Testing from your own machine hides namespace and DNS effects.
- A healthy Service object does not prove that the Pods are ready.
- `Connection refused` and a timeout have different causes, so do not treat them alike.
- Changing several things at once makes the cause unclear. Change one thing and test again.
