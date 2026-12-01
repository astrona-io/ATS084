# Selectors And EndpointSlices

A cluster IP helps only when something knows which pod addresses stand behind it. Kubernetes keeps that list in EndpointSlice objects, and it builds them from the selector of the Service.

This part follows the path from a label on a pod to a rule on a node. It then shows what to read when the list is empty, how headless Services use the same list, and how to write the list yourself when the backend is not a pod that a selector can find.

## From selector to EndpointSlice

A Service selector is a set of label requirements. The EndpointSlice controller runs inside the kube-controller-manager. It watches Services and pods, and for each Service with a selector it creates EndpointSlice objects in the same namespace. Each slice holds the addresses and ports of the pods that match the selector. It carries two labels: `kubernetes.io/service-name` with the name of the Service, and `endpointslice.kubernetes.io/managed-by: endpointslice-controller.k8s.io`, which says that the controller owns it.

An EndpointSlice replaces the older Endpoints object. One Endpoints object listed every address of a Service, so a Service with thousands of pods produced one very large object that every node downloaded on every change. EndpointSlices split the list. A slice holds up to 100 endpoints by default, and a change to one pod updates only one small slice.

![Diagram: the EndpointSlice controller reads the Service selector and the pod labels, writes an EndpointSlice, and kube-proxy on every node turns it into packet rules](images/endpointslice-flow.svg)

The drawing shows who does the work: the controller writes the slice, and kube-proxy reads it.

The controller adds only pods that have an IP address. For each endpoint it records three conditions. `ready` is true when the pod is ready and not terminating. `serving` follows the readiness of the pod even while it terminates. `terminating` is true while the pod shuts down. kube-proxy sends new connections only to ready endpoints. When a Service has no ready endpoint at all, kube-proxy can fall back to endpoints that are still serving while they terminate, so open work can finish during a rollout.

List the slices of the Service `probe` and read one:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o yaml
kubectl -n starfleet get pods -l app=probe -o wide
```

The YAML shows `addressType`, a list of `endpoints` with `addresses`, `conditions`, `nodeName` and a `targetRef` that names the pod, and a `ports` list. The addresses in the slice and the `IP` column of the pods are the same values. The Service object itself holds no addresses.

## What a wrong selector does

The selector must match the labels of the pods exactly. A selector that matches nothing is still valid, so the API server accepts it. The Service gets a cluster IP and an empty EndpointSlice, and a client that connects gets a refused connection or a timeout.

Create a Service whose selector matches no pod:

```sh
kubectl -n starfleet create service clusterip broken --tcp=9898:9898
kubectl -n starfleet describe service broken
```

`kubectl create service clusterip` sets the selector `app: broken`. No pod has that label, so the description shows no endpoints. The fix is on one side: change the selector or change the pod labels. Change the object that is wrong, and then read the slice again.

## Headless Services, with and without a selector

A headless Service (`clusterIP: None`) with a selector still gets EndpointSlices from the controller. kube-proxy ignores it, because there is no virtual IP to match. The cluster DNS reads the slices instead and answers a lookup of the Service name with one address record for each ready endpoint.

A headless Service without a selector gets no EndpointSlice from the controller. The cluster DNS then answers from the EndpointSlices that someone else wrote for the Service, as described below. If no slice exists, the name has no address.

### publishNotReadyAddresses

Some applications must find their peers before they are ready. A database cluster, for example, must find the other members to elect a leader, and only then does its readiness probe pass. The field `spec.publishNotReadyAddresses: true` tells the EndpointSlice controller to mark every matching pod as ready, whatever its readiness probe says.

```yaml
spec:
  clusterIP: None
  publishNotReadyAddresses: true
  selector:
    app: probe
```

The DNS then returns the addresses of pods that are still starting. The field affects every consumer of the slice, so on a Service with a cluster IP kube-proxy also sends traffic to pods that are not ready. Use the field on a headless Service for peer discovery, and keep a second, normal Service for client traffic.

## Services without a selector

A Service can have no selector. The control plane then creates no EndpointSlice, and you write the slice yourself. This is useful when the backend is outside the cluster, such as a database on a fixed address, or when the backend is a pod in another namespace, which a selector can never reach.

Save this as `service-legacy.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: legacy
  namespace: starfleet
spec:
  ports:
  - name: http
    port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-legacy.yaml
```

Then read the address of the `drifter` pod in `outpost`; it stands in for a backend that the selector cannot reach. It runs `curl` and listens on no port, so the slice below only shows the mechanism:

```sh
kubectl -n outpost get pod drifter -o jsonpath='{.status.podIP}{"\n"}'
```

Save this as `endpointslice-legacy-manual.yaml`, and replace `<DRIFTER_IP>` with the address that the command printed:

```yaml
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: legacy-manual
  namespace: starfleet
  labels:
    kubernetes.io/service-name: legacy
    endpointslice.kubernetes.io/managed-by: staff
addressType: IPv4
ports:
- name: http
  protocol: TCP
  port: 9898
endpoints:
- addresses:
  - "<DRIFTER_IP>"
  conditions:
    ready: true
```

Apply it:

```sh
kubectl apply -f endpointslice-legacy-manual.yaml
```

Then check the result. The Service now lists the address as its endpoint:

```sh
kubectl -n starfleet describe service legacy
```

The label `kubernetes.io/service-name` links the slice to the Service; without it, kube-proxy and the DNS do not use the slice. The label `endpointslice.kubernetes.io/managed-by` names the person or tool that owns the slice. Choose your own value, such as `staff`, and never the value of the controller, or the controller may change or delete your slice. The port `name` in the slice must match the port `name` in the Service. Kubernetes does not check that the address answers. If the `ready` condition is missing, consumers treat the endpoint as ready.

## Reading the result

Three commands tell you which pods receive traffic. `kubectl get service` shows the type, the cluster IP and the ports. `kubectl get endpointslices -l kubernetes.io/service-name=<name>` shows the addresses and their count. `kubectl describe service <name>` shows the selector, the ports and the endpoints in one view.

You now know the chain: the pod labels and the selector produce the slices, and kube-proxy and the DNS follow the slices. The open question is how a port on the Service becomes a port on the pod, and how the choice of endpoint can be narrowed.

## Common pitfalls

> [!WARNING]
> A selector matches pods only in the namespace of the Service. For a backend in another namespace, use a Service without a selector and a manual EndpointSlice, or an ExternalName Service.
>
> A manual EndpointSlice needs the label `kubernetes.io/service-name`, a port name that matches the Service port, and a `managed-by` value of your own.
>
> `publishNotReadyAddresses: true` also sends Service traffic to pods that are not ready. Do not set it on the Service that clients use.
>
> Check `kubectl get endpointslices` before you debug the application: an empty slice means a selector fault, not an application fault.
