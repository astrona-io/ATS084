# Repair And Extend The Probe Services — Solution

You solve this lab with four object files and one ConfigMap command. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Compare the Service `probe` with the pods, and find the address of `legacy-backend`:

```sh
kubectl -n starfleet-084-010-cap get service probe -o yaml
kubectl -n starfleet-084-010-cap get pods --show-labels
kubectl -n starfleet-084-010-cap get deployment probe -o jsonpath='{.spec.template.spec.containers[0].ports}{"\n"}'
kubectl -n starfleet-084-010-cap get endpointslices -l kubernetes.io/service-name=probe
kubectl -n outpost-084-010-cap get pod legacy-backend -o wide
```

The Service has two faults. Its selector asks for `app: probe-api`, but the pods carry `app: probe`, so the EndpointSlice has no address. Its target port is 8080, but the containers listen on 9898 (`http`) and 9797 (`metrics`).

## Step 2: repair the Service probe (check `probe-repaired`)

Fix both faults in one file. A named `targetPort` refers to the container port with that name, so the Service keeps working if the port number in the pod template changes. Save this as `service-probe.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet-084-010-cap
spec:
  selector:
    app: probe
  ports:
  - name: http
    port: 80
    targetPort: http
```

Apply it:

```sh
kubectl apply -f service-probe.yaml
```

Then check the result. The EndpointSlice controller now lists both pods on port 9898:

```sh
kubectl -n starfleet-084-010-cap get endpointslices -l kubernetes.io/service-name=probe
```

## Step 3: create the Service legacy with a manual EndpointSlice (check `legacy-slice`)

A Service without a selector gets a cluster IP, but the EndpointSlice controller creates no EndpointSlice for it. You write the EndpointSlice yourself. The label `kubernetes.io/service-name` links the slice to the Service, and the label `endpointslice.kubernetes.io/managed-by` names who manages it, so the control plane leaves it alone. Save this as `service-legacy.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: legacy
  namespace: starfleet-084-010-cap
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

Read the address of `legacy-backend`:

```sh
kubectl -n outpost-084-010-cap get pod legacy-backend -o jsonpath='{.status.podIP}{"\n"}'
```

Save this as `endpointslice-legacy-manual.yaml`, and replace `<LEGACY_IP>` with the address that the command printed. The port name in the slice must match the port name in the Service:

```yaml
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: legacy-manual
  namespace: starfleet-084-010-cap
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

## Step 4: create the NodePort Service (check `probe-node`)

`externalTrafficPolicy: Local` tells kube-proxy to send traffic that arrives on the node port only to `probe` pods on the same node. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet-084-010-cap
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: http
    nodePort: 30080
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

## Step 5: write the report (check `service-report`)

Read both values from the live cluster. The second command counts the ready endpoints of `probe` and must print `2`; if it prints less, wait a few seconds and run it again:

```sh
kubectl -n starfleet-084-010-cap get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
kubectl -n starfleet-084-010-cap get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .
```

Create the ConfigMap with those two values. Replace `<CLUSTER_IP>` with the first value and `<COUNT>` with the second:

```sh
kubectl -n starfleet-084-010-cap create configmap service-report \
  --from-literal=probe-cluster-ip=<CLUSTER_IP> \
  --from-literal=probe-endpoints=<COUNT>
```

## Step 6: test the Services (all checks)

Send requests from `shuttle` and read the new objects:

```sh
kubectl -n starfleet-084-010-cap exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:80/healthz
kubectl -n starfleet-084-010-cap exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://legacy:9898/healthz
kubectl -n starfleet-084-010-cap get service probe-node -o jsonpath='{.spec.type} {.spec.externalTrafficPolicy} {.spec.ports[0].nodePort}{"\n"}'
kubectl -n starfleet-084-010-cap get configmap service-report -o yaml
```

Both `curl` commands must print `200`. The third command must print `NodePort Local 30080`, and the ConfigMap must show the two values you read.

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not add a selector to `legacy`. With a selector, the EndpointSlice controller manages the slices of the Service and finds no matching pod in `starfleet-084-010-cap`.
>
> Do not leave out the label `kubernetes.io/service-name: legacy`. Without it, kube-proxy does not link the EndpointSlice to the Service, and the Service has no endpoint.
>
> Do not copy the cluster IP or the endpoint count from an old output. The grader compares the report with the live values of `probe`.
