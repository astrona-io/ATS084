# Dual-Stack Services

More and more networks run IPv4 and IPv6 side by side. A client that only has IPv6 still needs to reach your application, and an IPv4 client must not lose access when IPv6 is added. A dual-stack cluster gives pods and Services an address in each IP family, so both kinds of clients can connect. This part shows what the cluster needs for dual-stack, and how a Service asks for one or two families.

## What a dual-stack cluster needs

An IP family is a version of the Internet Protocol: IPv4 or IPv6. A dual-stack cluster is a cluster in which pods and Services can have one address of each family. Kubernetes has supported dual-stack since v1.23 as a stable feature. It works only when every layer below the Service takes part:

- every node has a routable IPv4 and IPv6 interface, and the kubelet reports both node addresses (on bare metal with the `--node-ip=<IPv4>,<IPv6>` flag);
- the network plugin, the Container Network Interface (CNI) plugin, supports dual-stack and gives every pod one address of each family;
- the kube-controller-manager has an IPv4 and an IPv6 pod range in `--cluster-cidr`, and the kube-apiserver has an IPv4 and an IPv6 Service range in `--service-cluster-ip-range`;
- kube-proxy has both pod ranges in its `--cluster-cidr` setting.

Your playground meets all of these, because kind builds the whole cluster with `ipFamily: dual`. Look at the two addresses of one `probe` pod and the two pod ranges of a node:

```sh
kubectl -n starfleet get pods -l app=probe -o jsonpath='{.items[0].status.podIPs}{"\n"}'
kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name} {.spec.podCIDRs}{"\n"}{end}'
```

The field `status.podIPs` of the pod lists an IPv4 and an IPv6 address. The older field `status.podIP` holds only the first one. Each node lists one IPv4 and one IPv6 range in `spec.podCIDRs`, from which the network plugin takes the pod addresses.

## Three fields decide the families of a Service

A dual-stack cluster does not make every Service dual-stack. Each Service chooses with three fields in its `spec`:

- `ipFamilyPolicy`: how many families the Service wants. `SingleStack` gives one cluster IP. `PreferDualStack` gives two cluster IPs when the cluster is dual-stack, and one when it is not. `RequireDualStack` gives two cluster IPs, and the API server rejects the Service when the cluster is not dual-stack.
- `ipFamilies`: which families, in which order. The allowed values are `[IPv4]`, `[IPv6]`, `[IPv4, IPv6]` and `[IPv6, IPv4]`. If you leave it empty, the API server uses the family of the first Service range.
- `clusterIPs`: the allocated addresses, in the same order as `ipFamilies`. The older field `clusterIP` always holds the first entry of `clusterIPs`, the address of the primary family.

When you set none of these fields, the API server sets `ipFamilyPolicy: SingleStack` and gives the Service one address from the first Service range. That is why the `probe` Service in the playground has only an IPv4 address:

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.ipFamilyPolicy} {.spec.ipFamilies} {.spec.clusterIPs}{"\n"}'
```

The command prints `SingleStack`, the list with `IPv4`, and one IPv4 address.

![Diagram: three Services with SingleStack, PreferDualStack and RequireDualStack and the cluster IPs each receives](images/ip-family-policy.svg)

The drawing shows that only a Service that asks for dual-stack gets an address from each Service range, and that the first family in `ipFamilies` gives the value of `clusterIP`.

## Change a Service from single-stack to dual-stack

You can change an existing Service from single-stack to dual-stack. When you change `ipFamilyPolicy` to `PreferDualStack` or `RequireDualStack`, the API server allocates the missing family and keeps the address that the Service already has. Save this as `service-probe.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet
spec:
  ipFamilyPolicy: RequireDualStack
  ipFamilies:
  - IPv4
  - IPv6
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe.yaml
```

Then check the result. Read the two cluster IPs, and call the IPv6 address from `shuttle`:

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIPs}{"\n"}'
PROBE_IPV6=$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIPs[1]}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -g "http://[$PROBE_IPV6]:9898/"
```

The Service now has its old IPv4 address first and a new address from `fd00:10:96::/112` second. `curl` prints the JSON reply of podinfo. The square brackets around an IPv6 address in a URL separate the address from the port, and the `-g` flag stops `curl` from reading the brackets as a pattern.

`ipFamilies` is only partly changeable. You can add or remove the second family, but you cannot change the first one. A Service that started as IPv4 stays IPv4-first until you delete it and create it again.

## Change a Service back to single-stack

The change also works the other way. When you set `ipFamilyPolicy: SingleStack` on a dual-stack Service, Kubernetes keeps only the first entry of `clusterIPs`. It sets `clusterIP` to that address and `ipFamilies` to its family, and it releases the second address. The address of the primary family never changes during either step, so clients that use it keep working.

## EndpointSlices hold one family each

The EndpointSlice controller in the kube-controller-manager writes the pod addresses of a Service into EndpointSlices. Each EndpointSlice has one `addressType`, `IPv4` or `IPv6`, and holds addresses of that family only. A dual-stack Service therefore has at least two EndpointSlices:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
```

The `ADDRESSTYPE` column shows one slice with `IPv4` and one with `IPv6`, each listing the two `probe` pods. kube-proxy on each node reads both slices and programs rules for each family: IPv4 rules send the IPv4 cluster IP to IPv4 pod addresses, and IPv6 rules do the same for IPv6.

## Headless and other Service types

A headless Service (`clusterIP: None`) has no cluster IP, but the family fields still matter, because they decide which pod addresses go into its EndpointSlices and DNS records. A headless Service with a selector and no `ipFamilyPolicy` gets `SingleStack` and the family of the first Service range. A headless Service without a selector and without `ipFamilyPolicy` gets `RequireDualStack`. To make a headless Service with a selector return both families, set `ipFamilyPolicy` yourself.

For DNS, CoreDNS answers a name lookup for a dual-stack Service with an `A` record for the IPv4 address and an `AAAA` record for the IPv6 address. A `NodePort` Service opens its node port on the node addresses of each family it has. A `LoadBalancer` Service with `PreferDualStack` or `RequireDualStack` asks the load balancer for both families, which works only when the provider supports IPv6 load balancers. A Service of type `ExternalName` has no address at all, so these fields do not apply to it.

You can now read the address families of pods, nodes and Services, give a Service one or two families, and say what Kubernetes keeps when you change the policy. Together with the static band and ServiceCIDR objects, that covers every way a Service gets its address.

## Common pitfalls

> [!WARNING]
> `RequireDualStack` fails on a cluster that is not dual-stack. Use `PreferDualStack` when the same manifest must work on both kinds of cluster.
>
> The first entry of `ipFamilies` cannot change on an existing Service. Plan the primary family before you create the Service.
>
> A headless Service with a selector stays single-stack unless you set `ipFamilyPolicy`. If `AAAA` records are missing, check that field first.
>
> Write an IPv6 address in a URL inside square brackets, `http://[fd00:10:96::a]:9898/`, and pass `-g` to `curl`.
