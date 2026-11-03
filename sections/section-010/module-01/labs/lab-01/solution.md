---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Repair And Expose The Probe Service: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-010-01-01)"
```

## Step 1: Find the fault

Read the Service and its EndpointSlice. The selector names a label that no Pod has.

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.selector}'
kubectl -n starfleet get pods --show-labels
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
```

## Step 2: Fix the selector

Replace the selector with the label of the Pods. A JSON patch replaces the whole selector map.

```sh
kubectl -n starfleet patch service probe --type json -p '[{"op":"replace","path":"/spec/selector","value":{"app":"probe"}}]'
```

After the change, the EndpointSlice lists two addresses.

## Step 3: Create the other two Services

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30080
---
apiVersion: v1
kind: Service
metadata:
  name: probe-direct
  namespace: starfleet
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - port: 9898
YAML
```

## Common pitfalls

> [!WARNING]
> A merge patch on a map adds or changes keys and keeps the others. To remove a wrong key, replace the whole selector with a JSON patch.

Submit with `astrona submit -c sections/section-010/module-01/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-010-01-01`.
