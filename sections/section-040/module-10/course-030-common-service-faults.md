# Common Service Faults

Most broken Services fail for one of a few reasons. Each reason leaves a clear mark in the evidence: the error text of the client, the EndpointSlice and the pod status. This part goes through the faults one by one, shows the mark each one leaves, and says which object to repair. The aim is that you can read the mark and name the fault before you change anything.

Start with a fault you cause yourself, so you see what the evidence looks like. The command below changes the selector of the playground Service `probe` to a label that no pod has:

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"selector":{"app":"nobody"}}}'
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet exec shuttle -- curl -s -m 5 http://probe:9898/healthz
```

The slice now lists no address in the `ENDPOINTS` column, and `curl` fails at once with a refused connection, not after five seconds. kube-proxy saw that the Service has no endpoint and wrote a rule that rejects every connection to its cluster IP and port. Put the selector back before you go on:

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"selector":{"app":"probe"}}}'
```

That pattern, an empty slice and a fast refusal, is the first fault in the catalog below.

## Faults in the Service object

The Service object is the most common place for a fault, because it is written by hand and nothing checks it against the pods. The API server accepts a Service with any selector and any port.

### Selector does not match the pods

The selector has a label key or value that the pods do not have. The Service and its cluster IP look healthy, but the EndpointSlice has no endpoints, and the client gets a refused connection. Compare the selector with `kubectl get pods --show-labels`. Repair the selector of the Service. Changing the pod labels instead also changes the pod template of the Deployment, starts a rollout, and can break the selector of the Deployment itself, which cannot change.

A Service with no selector at all is a related case. The controller then creates no slices, and the Service has no endpoints until someone writes a slice by hand.

### Wrong numeric target port

The `targetPort` is a number the container does not listen on. The selector matches, the slice has ready endpoints, and the `PORTS` column shows the wrong number. kube-proxy sends the packet to the pod, and the pod's kernel answers with a TCP reset because nothing listens there, so the client gets a refused connection. Compare the `PORTS` column with the `containerPort` of the pod and with the port the application reports in its log. Remember that a missing `targetPort` takes the value of `port`.

### Named target port that the pods do not have

A `targetPort` can be a name, such as `http`. The EndpointSlice controller looks the name up in the `ports` list of each pod and uses the number it finds. If no container port has that name, the controller cannot resolve the port for that pod, and the slice has endpoints without a usable port. The Service then has no backend for its port, and the client gets a refused connection. The names must match exactly, including case. Repair the name in the Service, or add the name to the container port if the pods should carry it.

### Wrong protocol

A Service port uses TCP when `protocol` is left out. A port with `protocol: UDP` in front of a TCP server is a silent fault: the slice has ready endpoints on the right port, but kube-proxy writes only UDP rules for it. A TCP connection to the cluster IP matches no rule, nothing answers, and in iptables mode the client waits until it times out. Read the `protocol` of every port. DNS is the case that needs both: the `kube-dns` Service lists port 53 twice, once for UDP and once for TCP.

## Faults in the pods

When the Service object is correct, look at the pods it selects. The kubelet and the application decide whether a pod can take traffic.

### Pods are not ready

The readiness probe fails, so the pods are `Running` but not `Ready`. The slice lists them with `ready: false`, kube-proxy has no ready endpoint, and the client gets a refused connection. `kubectl describe pod` shows a `Readiness probe failed` event with the HTTP status or the error. The probe may check a path or port that does not exist, or the application may be slow to start or wait for a dependency. Repair the probe or the application; the pods join the slice again as soon as the probe passes, and the Service needs no change.

### The application listens on the loopback address only

The application binds its socket to `127.0.0.1`, the loopback address, instead of all addresses (`0.0.0.0`). It answers requests from inside its own pod and refuses all others. A request to the pod address from another pod gets a refused connection. If the readiness probe uses the pod address, which an `httpGet` probe does by default, the probe fails too and the pod is never ready. A listening-socket list from inside the pod shows the cause: the local address is `127.0.0.1:<port>` instead of `0.0.0.0:<port>` or `:::<port>`. Repair the bind address in the application settings.

## Faults outside the Service and the pods

Some faults leave the Service, the slice and the pods healthy. They show up as failures that depend on the client, the namespace or the node.

### Wrong name or namespace

A short name works only from the namespace of the Service. A client in another namespace must use `<service>.<namespace>`, and a Service applied to `default` by mistake does not exist where the client looks. The symptom is `Could not resolve host`. Find the Service with `kubectl get services -A` and fix the name the client uses.

### NetworkPolicy

A NetworkPolicy that selects the destination pods drops every connection that no rule allows. The Service and the slice look healthy, the request works from some clients, and from others it times out. Check `kubectl get networkpolicy` in the namespace of the destination pods. A policy only has an effect when the network plugin enforces it; a plugin without policy support ignores the objects without a warning.

### Node faults

A stopped kube-proxy, rules that are out of date, or a missing route between nodes make the Service fail from one node only. A client on one node reaches the Service, and the same request from a pod on another node fails. These faults need tools that run on the node itself.

## The symptom table

The table sums up the marks. Use it after you have read the error text and the slice:

| Error from the client | EndpointSlice | Most likely fault |
| --- | --- | --- |
| Refused, at once | No endpoints | Selector does not match, or no selector |
| Refused, at once | Endpoints, none ready | Readiness probe fails, or loopback listener |
| Refused, at once | Ready endpoints without a port | Named target port not found in the pods |
| Refused, at once | Ready endpoints on a wrong port | Wrong numeric target port |
| Timeout | Ready endpoints on the right port | Protocol mismatch, NetworkPolicy, or a node fault |
| `Could not resolve host` | Any | Wrong name or namespace, or a DNS fault |
| Works from one node only | Ready endpoints | Node fault: kube-proxy or routes |

## Prove the repair

After a repair, run the check of the stage that failed, and then the same request from the same client pod that failed at first. A Service that looks right is not proof. The proof is an EndpointSlice with ready endpoints on the right port and the original request returning a status code. A Service change takes a few seconds to reach the rules on every node, so wait a moment and run the request again before you change anything else.

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
```

After the selector repair above, the slice lists the two `probe` addresses again and the request prints `200`.

You now know the faults that break most Services and the mark each one leaves. Two questions are still open: how to see inside a pod that has no shell or tools, and how to read the rules kube-proxy writes on a node.

## Common pitfalls

> [!WARNING]
> A merge patch merges maps: patching `spec.selector` with `{"app":"probe"}` changes that key and keeps every other key of the selector. To remove a selector key, set it to `null` or apply the whole Service from a file. A restart of the pods fixes neither a wrong selector nor a wrong port. And do not call every refused connection a port fault: an empty slice and pods that are not ready also give a refused connection.
