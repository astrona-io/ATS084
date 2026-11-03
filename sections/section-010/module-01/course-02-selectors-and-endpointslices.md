---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Selectors And EndpointSlices

A cluster IP only helps when something knows which Pod addresses stand behind it. Kubernetes keeps that list in EndpointSlice objects, and it builds them from the selector of the Service. This part follows the path from a label on a Pod to a rule on a node, and it shows what to read when the list is empty.

## From selector to EndpointSlice

A Service selector is a set of label requirements. The EndpointSlice controller runs inside the kube-controller-manager. It watches Services and Pods, and for each Service with a selector it creates EndpointSlice objects in the same namespace. Each slice holds the IP addresses and ports of the Pods that match the selector, and it carries the label `kubernetes.io/service-name` with the name of the Service.

An EndpointSlice is the newer replacement for the Endpoints object. A single Endpoints object listed every address of a Service, so a Service with thousands of Pods produced one very large object that every node downloaded on every change. EndpointSlices split the list. A slice holds up to 100 endpoints by default, and a change to one Pod updates only one small slice.

```mermaid
flowchart LR
    S["Service probe (selector app: probe)"] --> C["EndpointSlice controller"]
    P["Pods with label app: probe"] --> C
    C --> E["EndpointSlice probe-xxxxx"]
    E --> K["kube-proxy on every node"]
    K --> R["Packet rules for the cluster IP"]
```

The controller adds only Pods that have an IP address. It records a set of conditions for each endpoint: `ready`, `serving` and `terminating`. The `ready` condition follows the readiness of the Pod. A Pod that is not ready has `ready: false` and does not receive new connections from the normal Service rules.

## Try it

List the slices of the Service and read one.

<!-- astrona:playground:renew -->

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o yaml
```

The YAML shows `addressType`, a list of `endpoints` with an `addresses` field and a `targetRef` that names the Pod, and a `ports` list. Compare the addresses with the Pod IP addresses.

```sh
kubectl -n starfleet get pods -l app=probe -o wide
```

The addresses in the slice and the `IP` column of the Pods are the same values. The Service itself holds no addresses.

## What a wrong selector does

The selector must match the labels of the Pods exactly. A selector that matches nothing is valid, so the API server accepts it, and the Service is created with a cluster IP and an empty EndpointSlice. A client then connects to a cluster IP that has no rule target. The connection is refused or it times out, depending on the proxy mode.

Create a Service whose selector matches no Pod to see this.

```sh
kubectl -n starfleet create service clusterip broken --tcp=9898:9898
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=broken
kubectl -n starfleet describe service broken
```

`kubectl create service clusterip` sets the selector `app: broken`. No Pod has that label, so the describe output shows `Endpoints: <none>`. The fix is always on one side: change the selector or change the Pod labels. Edit the object that is wrong, and check the slice again.

## Services without a selector

A Service can have no selector. The control plane then creates no EndpointSlice, and you create the slice yourself. This is useful when the backend is outside the cluster, such as a database on a fixed address, or when you move a workload into the cluster step by step.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: legacy
  namespace: starfleet
spec:
  ports:
  - port: 9898
---
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: legacy-manual
  namespace: starfleet
  labels:
    kubernetes.io/service-name: legacy
addressType: IPv4
ports:
- port: 9898
endpoints:
- addresses:
  - 192.0.2.10
```

The label `kubernetes.io/service-name` ties the slice to the Service. Without it, the Service does not use the slice. The address `192.0.2.10` is a documentation address that stands for the real backend, and you must replace it with the reachable address of your service. Kubernetes does not check that the address is alive. If the endpoint conditions are missing, the consumers treat the endpoint as ready.

## Reading the result

Three commands tell you which Pods receive traffic. `kubectl get service` shows the type, the cluster IP and the ports. `kubectl get endpointslices -l kubernetes.io/service-name=<name>` shows the addresses and their count. `kubectl describe service <name>` shows the selector, the ports and the endpoints in one view.

You now know the chain: the Pod labels and the selector produce the slices, and the node rules follow the slices. The open question is how a port on the Service becomes a port on the Pod, and how the path of a connection can be narrowed to local Pods or to one Pod for one client.

## Common pitfalls

> [!WARNING]
> A Service in one namespace selects only Pods in its own namespace. A selector never crosses a namespace. Also, an empty selector map (`selector: {}`) is not the same as a missing selector. Check `kubectl get endpointslices` before you debug the application.
