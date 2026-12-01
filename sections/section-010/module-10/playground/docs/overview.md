---
exam_objectives:
- Configuring L4 Services
---
# Playground Guide: Service Types And EndpointSlices

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-010-01)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-010-01" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module.

## What is in the cluster

This playground is a `kind` cluster with one control-plane node and one worker node. It runs Kubernetes v1.35.0 with the default network plugin and kube-proxy. This is a playground, not a lab: there is no task and no grading.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas), label `app: probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Service `probe` | A ClusterIP Service on port 9898 that selects `app: probe` |
| `starfleet` | Pod `shuttle` | A client pod with `curl` |
| `outpost` | Pod `drifter` | A client pod with `curl`, in another namespace |

## Look at the starting state

List the Service, its EndpointSlice and the pods, and compare the addresses:

```sh
kubectl -n starfleet get service probe -o wide
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet get pods -l app=probe -o wide
```

The addresses in the EndpointSlice are the pod addresses. The Service holds only the cluster IP, the ports and the selector.

## Create a headless Service

A headless Service sets `clusterIP: None`, so the cluster DNS returns the pod addresses instead of one virtual IP. Save this as `service-probe-direct.yaml`:

```yaml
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
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe-direct.yaml
```

Then check the result. The `CLUSTER-IP` column shows `None`, and the EndpointSlice still lists both pods:

```sh
kubectl -n starfleet get service probe-direct
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-direct
```

## More things to try

- Scale `probe` to four replicas with `kubectl -n starfleet scale deployment probe --replicas=4` and watch the EndpointSlice change.
- Create a Service with a selector that matches nothing, and read its empty EndpointSlice.
- Create a NodePort Service for `probe` and call the node port from `shuttle` through the address of the worker node.
