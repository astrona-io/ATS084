---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Common Service Faults

Most Service faults come from a short list. Each fault has a symptom that you can read with two or three commands. This part describes each fault, how it looks and how to repair it.

## Selector does not match the Pods

The selector of the Service has a label that the Pods do not have, or a different value. The Service object looks healthy and its cluster IP exists. The EndpointSlice has no endpoints and the `Endpoints` line of `kubectl describe service` shows `<none>`. A call to the Service times out, because the node rules for it have no destination.

Compare the selector with `kubectl get pods --show-labels`. The labels that count are the labels of the Pods, which come from the Pod template of the Deployment, not the labels of the Deployment itself. Repair by changing the selector of the Service or the labels of the Pod template. A change to the Pod template starts a new rollout.

## Wrong target port

The `targetPort` is not the port that the container listens on. The Service has endpoints and they are ready, so the checks of the earlier stages look right. A call to the Service returns `Connection refused` when the Pod has no listener on that port, or a timeout when a firewall in the container drops the packet.

Compare `spec.ports[].targetPort` with the container port in the Pod and with the port that the application prints in its log. The default of `targetPort` is the value of `port`, so a Service that exposes port 80 and omits `targetPort` sends traffic to port 80 of the Pod.

## Named port mismatch

A `targetPort` can be a name. The name is looked up in the `containerPort` entries of each Pod, and the Service takes the number from there. If no container port has that name, the endpoint has no usable port and the Service has no endpoints for it. A mismatch of case or spelling, such as `Web` and `web`, has the same effect. Repair by renaming one side so that they match exactly.

## Pods not ready

The readiness probe fails, so the Pods are `Running` but not `Ready`. The Service selects them and the slice lists them with `ready: false`, which is not routable. The symptoms are an empty `ENDPOINTS` column and timeouts. The `Events` of `kubectl describe pod` shows `Readiness probe failed` with the HTTP status or the error.

The probe may be wrong, because it checks a path that does not exist or a port that the application does not use. The application may also be slow to start. Repair the probe path, port or timing. The Pods join the Service again when the probe passes, and no restart of the Service is needed.

## Protocol mismatch

A Service port has `protocol: TCP` by default. A Service port with `protocol: UDP` for a TCP server receives UDP packets and the server never answers. The Service and the endpoints look correct and the call times out. Check the protocol of each port of the Service. DNS needs both protocols on port 53, and for that reason the CoreDNS Service lists two ports.

## Wrong namespace or name

A short name works only in the namespace of the Service. A call from another namespace needs `NAME.NAMESPACE`. A Service that was applied into the `default` namespace by mistake does not exist in the namespace that the client expects. The symptom is a name that does not resolve, so check with `kubectl get service -A`.

## Listening on the loopback address only

An application that binds to `127.0.0.1` accepts connections from inside its own Pod and refuses all others. A call to the Pod address from another Pod returns `Connection refused`, while `kubectl exec` into the Pod and calling `localhost` works. Repair the application setting so that it binds to `0.0.0.0`.

## Policy and node faults

A NetworkPolicy that selects the destination Pod drops traffic that no rule allows. The symptom is a timeout from some clients while others work. Check `kubectl get networkpolicy` in the namespace of the destination Pod and read the `podSelector` and the ingress rules. A policy only has an effect when the network plugin enforces policies, so a cluster whose plugin does not enforce them ignores the objects without warning.

Node-level faults, such as a stopped kube-proxy or a broken route between nodes, show up as failures that depend on the node. A Pod on one node can reach a Service and a Pod on another node cannot. Those faults need tools that run on the node.

## Symptom table

| Symptom | Most likely fault |
| --- | --- |
| Timeout, `<none>` endpoints | Selector mismatch or no ready Pods |
| Timeout, endpoints present | Protocol mismatch, policy, or a node fault |
| `Connection refused` | Wrong target port or a loopback listener |
| `Could not resolve host` | Wrong name or namespace, or a DNS fault |
| Works from one namespace only | Short name used across namespaces |
| Works from one node only | Node fault |

## Faults that only show during changes

A rolling update can briefly leave a Service with fewer ready Pods than it needs. If the new Pods fail their readiness probe, the rollout stops and the old Pods keep serving, so the Service still works but runs old code. Read `kubectl rollout status` and `kubectl get pods` to see this state.

A Service with `externalTrafficPolicy: Local` that receives a call on a node without a local Pod drops the call. This looks like a fault that depends on the node, and the cause is the policy, not the node.

## How to confirm a repair

After a repair, repeat the check of the stage that failed and then the call that failed at first. Do not stop when the object looks right. The proof is that the EndpointSlice lists ready addresses and that the same client call from the same Pod now returns a status code. Keep the failing command so that you can run it again unchanged.

## Try it

Break the Service `probe` on purpose and read the result at each stage. Patch the selector to a value that no Pod has, then read the endpoints and call the Service:

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"selector":{"app":"nobody"}}}'
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"selector":{"app":"probe"}}}'
```

The slice has no endpoints after the first change, and the call fails with a timeout. The last command restores the selector.

## Common pitfalls

> [!WARNING]
> A merge patch replaces the whole `selector` map, so include every label that the Service needs. A missing label widens or empties the selection.

- A repaired Service can take a few seconds to receive endpoints, so test again before you change more.
- A restart of the Pods does not fix a wrong selector or a wrong port.
- An old DNS cache in the client can hide a repair for a short time.
- A readiness probe that checks a dependency can remove every Pod at once when the dependency fails.
