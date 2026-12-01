# ClusterIP Allocation

When you create a Service, you usually leave `spec.clusterIP` empty and a cluster IP simply appears. That works well until something needs a fixed address, a range runs out, or two teams ask for the same address. To handle those cases, you need to know where the address comes from and which object records it. This part follows one address from the Service range of the cluster to a Service.

## Where the Service range comes from

A Service range is a block of IP addresses that is used only for cluster IPs. The administrator sets it with the `--service-cluster-ip-range` flag of the Kubernetes API server (`kube-apiserver`). The range must not overlap the pod network or the node network, because a cluster IP is a virtual address: no network interface owns it, and kube-proxy on each node turns it into a pod address.

Since Kubernetes v1.33, the API server also stores each range as an object. A ServiceCIDR is a cluster-scoped object in the API group `networking.k8s.io/v1`. Its `spec.cidrs` field lists up to two ranges, at most one IPv4 range and one IPv6 range. At start-up, the control plane creates a ServiceCIDR named `kubernetes` from the `--service-cluster-ip-range` flag.

Look at the ranges of your playground:

```sh
kubectl get servicecidr
kubectl get servicecidr kubernetes -o yaml
```

The `kubernetes` ServiceCIDR lists the ranges that kind sets by default: `10.96.0.0/16` for IPv4 and `fd00:10:96::/112` for IPv6. Its `status.conditions` has a condition of type `Ready` with the status `True`, which means the API server may allocate addresses from it.

## The IPAddress object records each allocation

Every cluster IP that the API server hands out is also an object. An IPAddress is a cluster-scoped object in `networking.k8s.io/v1`. Its name is the address itself, written in canonical form (for example `10.96.0.1`, never `10.096.0.1`). Its `spec.parentRef` names the object that owns the address: the `resource` (`services`), the `namespace` and the `name`.

Because the name of an IPAddress is the address, two Services can never own the same address: the API server cannot create a second object with the same name. List the addresses and look at the first one:

```sh
kubectl get ipaddress
kubectl get ipaddress 10.96.0.1 -o yaml
```

The address `10.96.0.1` belongs to the Service `kubernetes` in the `default` namespace. The control plane always gives the first address of the range to this Service, which points at the API server itself. The `PARENTREF` column shows it as `services/default/kubernetes`.

A Service gets no IPAddress when it has no cluster IP. That is the case for a headless Service (`clusterIP: None`) and for a Service of type `ExternalName`, which is only a DNS alias.

## The static band and the dynamic band

You can choose the cluster IP yourself by setting `spec.clusterIP` when you create the Service. This is a static allocation. If you leave the field empty, the API server picks a free address. This is a dynamic allocation. Both kinds come from the same range, so a dynamic Service could take the address that a team planned to use later.

To make this less likely, the API server splits each range into two bands. The lower band is the static band, and the upper band is the dynamic band. The size of the static band is:

```text
min(max(16, cidrSize / 16), 256)
```

Here `cidrSize` is the number of addresses in the range. The static band is never smaller than 16 addresses and never larger than 256. Dynamic allocation uses the upper band first. It takes addresses from the static band only when the upper band is full.

| Range | Usable addresses | Static band | Addresses for dynamic use first |
| --- | --- | --- | --- |
| `10.96.0.0/24` | 254 | `10.96.0.1` to `10.96.0.16` | 238 |
| `10.96.0.0/20` | 4094 | `10.96.0.1` to `10.96.1.0` | 3838 |
| `10.96.0.0/16` | 65534 | `10.96.0.1` to `10.96.1.0` | 65278 |

![Diagram: a Service range split into a lower static band and an upper dynamic band](images/static-and-dynamic-band.svg)

The drawing shows the range `10.96.0.0/16`: fixed addresses belong in the lower band, and the API server fills the upper band first when it picks addresses itself.

The cluster DNS Service is the classic example of a static address. Its Service, `kube-dns` in `kube-system`, usually has `clusterIP: 10.96.0.10`, an address in the static band, because the kubelet writes that address into every pod's `/etc/resolv.conf`.

## Choose a fixed cluster IP

Pick an address in the static band that no IPAddress object uses yet. In the playground, `10.96.0.50` is in the static band of `10.96.0.0/16`. Save this as `service-probe-fixed.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-fixed
  namespace: starfleet
spec:
  clusterIP: 10.96.0.50
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe-fixed.yaml
```

Then check the result. The IPAddress object now exists, and the Service answers on its fixed address:

```sh
kubectl get ipaddress 10.96.0.50
kubectl -n starfleet exec shuttle -- curl -s -m 5 http://10.96.0.50:9898/
```

The `PARENTREF` column shows `services/starfleet/probe-fixed`, and `curl` prints the JSON reply of podinfo.

The API server checks a fixed address in two ways. The address must lie inside a ServiceCIDR, and it must not belong to another Service. If either check fails, the API server rejects the Service and nothing is created. The `spec.clusterIP` field is also immutable: to move a Service to another address, you delete it and create it again.

## Add a range with a new ServiceCIDR

A range can run out of addresses, for example a small `/24` range in a cluster that grows. Before ServiceCIDR existed, the only fix was to change the API server flag, which is risky on a running cluster. Now you can add a range by creating another ServiceCIDR. The `spec.cidrs` field is immutable, so you add a new object instead of changing an old one.

Save this as `servicecidr-extra-range.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: ServiceCIDR
metadata:
  name: extra-range
spec:
  cidrs:
  - 10.97.0.0/24
```

Apply it:

```sh
kubectl apply -f servicecidr-extra-range.yaml
```

Then check the result:

```sh
kubectl get servicecidr extra-range -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}{"\n"}'
```

The command prints `True` when the control plane accepts the range. From then on, the API server can allocate cluster IPs from `10.97.0.0/24`. A dynamic Service still gets an address from the first range while that range has free addresses. To use the new range at once, set a fixed `clusterIP` inside it, for example `10.97.0.20`. kube-proxy programs a cluster IP from the new range in the same way as any other cluster IP, so pods reach it without any change to the nodes.

![Diagram: the API server allocates cluster IPs from two ServiceCIDR objects and records each as an IPAddress](images/servicecidr-and-ipaddress.svg)

The drawing shows how each Service address is taken from one of the ServiceCIDR objects and recorded as an IPAddress that points back to its Service.

## A range in use cannot be deleted

The control plane protects a ServiceCIDR while addresses from it are still in use. Every ServiceCIDR carries the finalizer `networking.k8s.io/service-cidr-finalizer`. A finalizer is a key in `metadata.finalizers` that stops Kubernetes from removing an object until a controller clears the key.

When you delete a ServiceCIDR that still has IPAddress objects in its range, the object stays. `kubectl delete` waits for it by default, so run it with `--wait=false` to get your prompt back. The ServiceCIDR gets a deletion time stamp, and its `Ready` condition turns `False` with the reason `OrphanIPAddress`. The control plane removes the finalizer only when no IPAddress depends on the range any more, or when another ServiceCIDR covers those addresses. Delete or move the Services first, and the ServiceCIDR goes away on its own.

You now know which component allocates a cluster IP, how the static band protects fixed addresses, and how ServiceCIDR and IPAddress objects record ranges and allocations. The open question is what happens when a Service needs one address from each IP family, which is the subject of dual-stack Services.

## Common pitfalls

> [!WARNING]
> A fixed `clusterIP` in the dynamic band works today, but a dynamic Service may take that address first, and then your Service fails to create. Put fixed addresses in the static band.
>
> A fixed `clusterIP` outside every ServiceCIDR is rejected. Create the ServiceCIDR first and wait until its `Ready` condition is `True`.
>
> `spec.cidrs` of a ServiceCIDR and `spec.clusterIP` of a Service are immutable. Create a new object instead of editing the old one.
>
> A ServiceCIDR that hangs in deletion is not broken. Look for IPAddress objects in its range and remove the Services that own them.
