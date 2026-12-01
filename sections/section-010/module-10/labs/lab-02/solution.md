# Reach A Backend In Another Namespace — Solution

You solve this lab with two object files and one ConfigMap command. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the Service `probe`, its EndpointSlice and the address of `legacy-backend`:

```sh
kubectl -n starfleet-084-010-01-02 get service probe -o wide
kubectl -n starfleet-084-010-01-02 get endpointslices -l kubernetes.io/service-name=probe
kubectl -n outpost-084-010-01-02 get pod legacy-backend -o wide
```

The Service `probe` works and its EndpointSlice lists the two `probe` pods. The pod `legacy-backend` runs in another namespace. A Service selector matches pods only in the namespace of the Service, so a selector in `starfleet-084-010-01-02` cannot find `legacy-backend`.

## Step 2: create the Service legacy (check `legacy-service`)

A Service without a selector gets a cluster IP, but the EndpointSlice controller creates no EndpointSlice for it. You write the EndpointSlice yourself in the next step. Save this as `service-legacy.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: legacy
  namespace: starfleet-084-010-01-02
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

Then check the result. The Service has a cluster IP and no EndpointSlice yet:

```sh
kubectl -n starfleet-084-010-01-02 get service legacy
kubectl -n starfleet-084-010-01-02 get endpointslices -l kubernetes.io/service-name=legacy
```

## Step 3: write the EndpointSlice (check `legacy-slice`)

The label `kubernetes.io/service-name` links the slice to the Service. The label `endpointslice.kubernetes.io/managed-by` names who manages the slice, so the control plane leaves it alone. Read the address of `legacy-backend`:

```sh
kubectl -n outpost-084-010-01-02 get pod legacy-backend -o jsonpath='{.status.podIP}{"\n"}'
```

Save this as `endpointslice-legacy-manual.yaml`, and replace `<LEGACY_IP>` with the address that the command printed. The port name in the slice must match the port name in the Service:

```yaml
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: legacy-manual
  namespace: starfleet-084-010-01-02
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
  - "<LEGACY_IP>"
  conditions:
    ready: true
```

Apply it:

```sh
kubectl apply -f endpointslice-legacy-manual.yaml
```

Then check the result. `shuttle` reaches `legacy-backend` through the Service:

```sh
kubectl -n starfleet-084-010-01-02 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://legacy:9898/healthz
```

The command must print `200`.

## Step 4: write the report (check `service-report`)

Read both values from the live cluster. The second command counts the ready endpoints of `probe` and must print `2`:

```sh
kubectl -n starfleet-084-010-01-02 get service legacy -o jsonpath='{.spec.clusterIP}{"\n"}'
kubectl -n starfleet-084-010-01-02 get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .
```

Create the ConfigMap with those two values. Replace `<CLUSTER_IP>` with the first value and `<COUNT>` with the second:

```sh
kubectl -n starfleet-084-010-01-02 create configmap service-report \
  --from-literal=legacy-cluster-ip=<CLUSTER_IP> \
  --from-literal=probe-endpoints=<COUNT>
```

Then check the result:

```sh
kubectl -n starfleet-084-010-01-02 get configmap service-report -o yaml
```

## Step 5: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not add a selector to `legacy`. With a selector, the EndpointSlice controller manages the slices of the Service and finds no matching pod in `starfleet-084-010-01-02`.
>
> Do not leave out the label `kubernetes.io/service-name: legacy`. Without it, kube-proxy does not link the EndpointSlice to the Service, and the Service has no endpoint.
>
> Do not use `endpointslice-controller.k8s.io` as the `managed-by` value. That value belongs to the controller, which may then change or delete your slice.
>
> Do not copy the cluster IP or the endpoint count from an old output. The grader compares the report with the live values.
