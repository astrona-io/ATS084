# Reading EndpointSlices And DNS

Two pieces of evidence answer most questions about a failing Service. The EndpointSlice says which pod addresses and ports kube-proxy uses for the Service, and whether each one may receive traffic. The DNS answer says whether the client can turn the Service name into the cluster IP at all. One line of `kubectl get` shows only part of each, so this part reads both in full.

## The fields of an EndpointSlice

Every Service with a selector gets at least one EndpointSlice. The EndpointSlice controller in the kube-controller-manager creates it, names it after the Service with a random suffix, and puts the label `kubernetes.io/service-name=<service>` on it. By default, one slice holds at most 100 endpoints, so a large Service has several slices. Print the slices of the playground Service in full:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o yaml
```

The output has a few fields that matter for troubleshooting:

- `addressType`: `IPv4` or `IPv6`. A dual-stack Service has one slice for each family.
- `ports`: the port `name`, `port` and `protocol` that traffic goes to. The `port` here is the resolved target port, a number, even when the Service names the port.
- `endpoints[].addresses`: the pod IP addresses.
- `endpoints[].conditions`: the `ready`, `serving` and `terminating` flags of each endpoint.
- `endpoints[].nodeName` and `endpoints[].targetRef`: the node that runs the pod and the pod itself.
- the label `endpointslice.kubernetes.io/managed-by`: who manages the slice. The controller sets `endpointslice-controller.k8s.io`.

The `targetRef` and `nodeName` fields let you go from an address in a rule or a packet capture back to a pod and a node, which helps a lot later in a search.

## The three endpoint conditions

The conditions decide which endpoints kube-proxy uses. Print them for each address with a JSONPath query:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe \
  -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{" "}{.targetRef.name}{" "}{.conditions}{"\n"}{end}'
```

On the healthy playground, each line shows `"ready":true`, `"serving":true` and `"terminating":false`. The three flags mean:

- `serving`: the endpoint is answering requests. For a pod, it follows the pod's `Ready` condition, which the kubelet sets from the readiness probe.
- `terminating`: the pod has been deleted and is shutting down. The flag is set as soon as the pod gets a deletion timestamp, usually before its containers stop.
- `ready`: a short form of "`serving` and not `terminating`". kube-proxy uses ready endpoints for normal traffic.

Two cases change this rule. A Service with `spec.publishNotReadyAddresses: true` marks every endpoint `ready`, even when the pod's readiness probe fails; StatefulSets that must find each other before they are ready use it. And when a `Local` traffic policy leaves a node with only terminating endpoints, kube-proxy sends traffic to the endpoints that are still `serving`, so a rolling update does not drop connections on that node.

An endpoint with `ready: false` and `serving: false` belongs to a pod that fails its readiness probe. An empty `endpoints` list means the selector matches no pod. An endpoint without ports means a named target port that the pod does not have. Each of these points to a different repair.

## A Service without a selector

A Service does not need a selector. Without one, the EndpointSlice controller creates no slices, and you add your own. This is how a Service can point at a database outside the cluster, or at a fixed address during a migration. It also explains a common fault: a Service whose selector was removed, or never written, has no endpoints at all.

Get the address of one `probe` pod, so that a slice you write can point at it:

```sh
kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].status.podIP}{"\n"}'
```

Save this as `service-ledger.yaml`. It has no `selector`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: ledger
  namespace: starfleet
spec:
  ports:
  - port: 9898
```

Save this as `endpointslice-ledger-1.yaml`, and replace `<POD_IP>` with the address you printed:

```yaml
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: ledger-1
  namespace: starfleet
  labels:
    kubernetes.io/service-name: ledger
    endpointslice.kubernetes.io/managed-by: cluster-admins
addressType: IPv4
ports:
- name: ""
  protocol: TCP
  port: 9898
endpoints:
- addresses:
  - "<POD_IP>"
```

Apply both:

```sh
kubectl apply -f service-ledger.yaml -f endpointslice-ledger-1.yaml
```

Then check the result. The request goes to the address you wrote into the slice and prints `200`:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://ledger:9898/healthz
```

Three details in the slice do the work. The label `kubernetes.io/service-name` links the slice to the Service; without it, kube-proxy never connects the two. The `managed-by` label has a value of your own, so the EndpointSlice controller leaves the slice alone. And the port `name` is empty because the Service port has no name: the names must match. Nothing updates this slice when the pod is replaced and gets a new address, so the request then fails. Remove both objects when you are done; deleting the Service does not delete a slice you created by hand.

## Testing the name from a pod

When the client reports `Could not resolve host`, the request never reached the Service. A pod resolves names with the settings in its `/etc/resolv.conf`, which the kubelet writes when it starts the pod. Read it from the client pod:

```sh
kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf
```

The file has three kinds of lines. The `nameserver` line is the cluster IP of the DNS Service, `kube-dns` in `kube-system`, which sends queries to the CoreDNS pods. The `search` line lists the domains the resolver appends to a short name, starting with `starfleet.svc.cluster.local`, which is why `probe` works inside `starfleet` and not from `outpost`. The `options ndots:5` line tells the resolver to try the search domains first for any name with fewer than five dots.

Test the name three ways, each with a different meaning. The full name `probe.starfleet.svc.cluster.local` skips the search list. The short name `probe` uses it. A query sent straight to the address of the DNS Service skips the resolver file. The `busybox` image has `nslookup`, so run a short-lived pod for the test:

```sh
kubectl -n starfleet run dnscheck --rm -i --restart=Never --image=busybox:1.36.1 -- nslookup probe.starfleet.svc.cluster.local
kubectl -n kube-system get service kube-dns
kubectl -n kube-system get pods -l k8s-app=kube-dns
```

If the full name resolves and the short name does not, the client is in another namespace and must use `probe.starfleet`. If no name resolves, check that the CoreDNS pods are ready and that the `kube-dns` Service has endpoints. A name of a Service that does not exist returns `NXDOMAIN`, the DNS answer for "no such name". A headless Service, one with `clusterIP: None`, returns the pod addresses instead of a cluster IP, so its answer changes as pods come and go.

You can now read the EndpointSlice down to the condition of each endpoint and test a name in a way that separates the search list, the resolver file and CoreDNS. The question still open is what each typical fault looks like in this evidence.

## Common pitfalls

> [!WARNING]
> Do not read `serving: true` as "receives traffic": a terminating endpoint can still be serving. Do not forget the `kubernetes.io/service-name` label on a slice you write by hand, and remember that nothing keeps its addresses up to date. Do not test DNS from your own computer, and do not trust a short name from another namespace.
