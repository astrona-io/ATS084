# The Order Of Checks

A request to a Service passes through the same stages every time. The client looks up a name, the name gives a cluster IP, kube-proxy on the client's node sends the packet to one ready pod, and the application in that pod answers on a port. When one stage breaks, every stage after it looks broken too. That is why a fixed order of checks matters: the first stage that fails is the cause, and you can ignore everything after it.

This part turns those stages into a checklist. It starts with the one piece of evidence you always have, the error the client reports, and then walks the stages from the Service object down to the node.

## Start with the exact symptom

Always reproduce the failure from a pod, not from your own computer. A request from your computer takes a different path: it does not use the cluster DNS, and it often goes through a port forward or a node port. Run the request from a pod in the same namespace as the failing client, with a time limit, so a dropped packet ends in a timeout and not in a long wait:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
```

On the healthy playground this prints `200`. When the request fails, `curl` prints `000` with `-s`. Run it again without `-s -o /dev/null` to read the error text, because the text tells you which stage to check first:

| What `curl` reports | What happened | Where to look first |
| --- | --- | --- |
| `Could not resolve host` | The name lookup failed | The name, the namespace, DNS |
| `Connection refused` | A host or a rule answered at once that nothing takes the connection | EndpointSlice, target port, listen address |
| `Connection timed out` or `Operation timed out` | Packets got no answer at all | Protocol, NetworkPolicy, node rules and routes |
| An HTTP status such as `404` or `503` | The network path works | The application or a proxy in front of it |

The difference between a refused connection and a timeout matters most. A refused connection is a fast answer: something sent back a TCP reset or an ICMP "port unreachable" message. In iptables mode, kube-proxy installs a `REJECT` rule for a Service port that has no usable endpoint, so an empty Service also answers with a refused connection. A timeout means the packets were dropped or had no destination, and nothing answered.

## The stages in order

The drawing below shows the order of checks. Each box is one stage, and each stage has one command that answers it.

![Diagram: the order of checks for a failing Service, from the Service object to NetworkPolicy](images/order-of-checks.svg)

The arrows only go down: if a stage fails, you stop and repair it before you look at the next one.

### 1. The Service exists where the client looks

A Service lives in one namespace. A short name such as `probe` only works from a pod in that same namespace. List the Service by name in every namespace, so a Service created in `default` by mistake also shows up:

```sh
kubectl get services -A --field-selector metadata.name=probe
```

### 2. The selector matches the pod labels

The `selector` of the Service is a set of labels. The EndpointSlice controller, which runs in the kube-controller-manager, picks every pod in the namespace whose labels contain all of them. Compare the two sides. The labels that count are the labels of the pods, which come from the pod template of the Deployment, not the labels of the Deployment object:

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.selector}{"\n"}'
kubectl -n starfleet get pods --show-labels
```

### 3. The EndpointSlice lists ready endpoints

An EndpointSlice is the object that lists the pod addresses and ports behind a Service. kube-proxy on every node reads EndpointSlices, not pods, to build its rules. If the slice has no endpoint, or only endpoints that are not ready, kube-proxy has nowhere to send the traffic. List the slices of the Service by their label:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
```

The `ENDPOINTS` column shows the addresses, and the `PORTS` column the port the traffic goes to. On the playground you see two addresses and port `9898`.

### 4. The target port is the port the container listens on

The `port` of a Service is what clients call. The `targetPort` is the port on the pod that receives the traffic. If `targetPort` is left out, it takes the value of `port`. A `targetPort` can also be the name of a container port; the EndpointSlice controller then looks the name up in each pod. The `PORTS` column of the slice shows the result, and it must be the port the application listens on.

### 5. The pods are ready

A pod that is `Running` is not always ready. The kubelet runs the readiness probe of each container and sets the pod condition `Ready`. The EndpointSlice controller copies that condition into the slice, and kube-proxy sends traffic only to ready endpoints. Read the `READY` column of `kubectl get pods`, and the `Events` of `kubectl describe pod` for a `Readiness probe failed` line.

### 6. The name resolves

CoreDNS, the DNS server of the cluster, answers names of the form `<service>.<namespace>.svc.cluster.local` with the cluster IP. If the earlier stages are healthy and the client still reports `Could not resolve host`, test the name from the client pod: first the full name, then the short name, then a query sent straight to the address of the DNS Service. Each answer rules out one cause.

### 7. kube-proxy wrote rules on the client's node

kube-proxy turns each Service and its EndpointSlices into packet rules on every node. If the objects are healthy and the request still fails from one node only, the rules on that node are missing or old. You read them on the node itself, with a debug pod that `kubectl debug node/<node>` starts and `iptables-save` or `nft list ruleset` inside it.

### 8. No NetworkPolicy drops the traffic

A NetworkPolicy is an object that the network plugin turns into packet filters. If a policy selects the destination pods and no rule allows the client, the plugin drops the packets, and the client usually sees a timeout. Check whether any policy exists in the namespace of the destination pods:

```sh
kubectl -n starfleet get networkpolicy
```

## Split the problem with one direct request

One test cuts the search in half: send the request to a pod address instead of the Service. If the request to the pod works and the request to the Service fails, the Service definition or the node rules are wrong. If both fail, the application or the path to the pod is wrong.

```sh
POD_IP=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].status.podIP}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' "http://$POD_IP:9898/healthz"
```

On the healthy playground this prints `200`, the same as the request to the Service.

You now have a checklist that starts from the error text and stops at the first stage that fails. The two pieces of evidence that answer most of the questions on it are the EndpointSlice and the DNS answer, and both have more detail than one `kubectl get` line shows.

## Common pitfalls

> [!WARNING]
> Do not test from your own computer: it skips the cluster DNS and the pod network. Do not read a `Running` pod as a ready pod. Do not treat a refused connection like a timeout: a refused connection means something answered, a timeout means nothing did. And change one thing at a time, then run the same failing request again.
