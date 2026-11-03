---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Services Capstone: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-010-cap)"
```

## Step 1: Repair the Service probe

```sh
kubectl -n starfleet patch service probe --type json -p '[{"op":"replace","path":"/spec/selector","value":{"app":"probe"}},{"op":"replace","path":"/spec/ports","value":[{"name":"http","port":80,"targetPort":"http"}]}]'
```

## Step 2: Create the Service without a selector

Read the Pod address of the backend, then create the Service and the EndpointSlice with the label that names the Service.

```sh
LEGACY_IP=$(kubectl -n outpost get pod legacy-backend -o jsonpath='{.status.podIP}')
kubectl -n starfleet apply -f - <<YAML
apiVersion: v1
kind: Service
metadata:
  name: legacy
  namespace: starfleet
spec:
  ports:
  - port: 9898
    targetPort: 9898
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
  - $LEGACY_IP
YAML
```

## Step 3: Create the NodePort Service

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: http
    nodePort: 30080
YAML
```

## Step 4: Write the report

```sh
kubectl -n starfleet create configmap service-report \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=probe-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)"
```

## Common pitfalls

> [!WARNING]
> The EndpointSlice must carry the label `kubernetes.io/service-name: legacy`. Without it the Service has no endpoints. Also read the Pod IP from the cluster: it changes when the Pod is created again.

Submit with `astrona submit -c sections/section-010/capstone/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-010-cap`.
