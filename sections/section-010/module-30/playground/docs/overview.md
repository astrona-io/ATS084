# Playground Guide: ClusterIP Allocation And Dual-Stack Services

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-010-03)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-010-03" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module.

## What is in the cluster

This playground is a `kind` cluster with one control-plane node and one worker node. It runs Kubernetes v1.35.0 in dual-stack mode: every node, every pod and every Service range has an IPv4 and an IPv6 part. kind uses the IPv4 Service range `10.96.0.0/16` and the IPv6 Service range `fd00:10:96::/112` by default, with IPv4 first.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Service `probe` | A Service with no `ipFamilyPolicy` set, so it gets one IPv4 cluster IP |
| `starfleet` | Pod `shuttle` | A client pod with `curl` |

## Look at the address ranges

The API server stores each Service range as a ServiceCIDR object. List them, and the IPAddress objects that record which address belongs to which Service:

```sh
kubectl get servicecidr
kubectl get ipaddress
kubectl -n starfleet get service probe -o jsonpath='{.spec.ipFamilyPolicy} {.spec.ipFamilies} {.spec.clusterIPs}{"\n"}'
```

The ServiceCIDR named `kubernetes` lists both Service ranges. The `probe` Service shows `SingleStack`, the family `IPv4` and one address.

## Practice tasks

- Change the `probe` Service to `ipFamilyPolicy: RequireDualStack` with `ipFamilies: [IPv4, IPv6]`, then call its IPv6 cluster IP from `shuttle` with `curl -g "http://[<IPV6>]:9898/"`.
- Create a Service with a fixed `clusterIP` in the static band of the IPv4 range, for example `10.96.0.50`, and find its IPAddress object.
- Create a ServiceCIDR with the range `10.97.0.0/24`, wait until its `Ready` condition is `True`, and create a Service with a `clusterIP` from that range.
- Try to delete the new ServiceCIDR while a Service still uses one of its addresses, and read the `Ready` condition and the finalizer.
- Compare the EndpointSlices of the dual-stack Service: one slice has the address type `IPv4`, the other `IPv6`.

## Common pitfalls

> [!WARNING]
> You cannot change the first entry of `ipFamilies` on an existing Service. To change the primary family, delete the Service and create it again.
>
> A fixed `clusterIP` must lie inside a ServiceCIDR and must not belong to another Service. The API server rejects the Service otherwise.
