---
exam_objectives:
- Configuring L4 Services
---
# Playground Guide: Ports, Traffic Policies And Topology

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-010-02)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-010-02" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module.

## What is in the cluster

This playground is a `kind` cluster with one control-plane node and one worker node. It runs Kubernetes v1.35.0 with the default network plugin and kube-proxy. The setup script labels the control-plane node with `topology.kubernetes.io/zone=zone-a` and the worker node with `topology.kubernetes.io/zone=zone-b`. This is a playground, not a lab: there is no task and no grading.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas), label `app: probe` | podinfo with the container ports `http` (9898) and `metrics` (9797) |
| `starfleet` | Service `probe` | A ClusterIP Service on port 9898 that selects `app: probe` |
| `starfleet` | Pod `shuttle` | A client pod with `curl` |
| `outpost` | Pod `drifter` | A client pod with `curl`, in another namespace |

## Look at the starting state

Read the zones of the nodes, the named ports of the pods and the EndpointSlice of `probe`:

```sh
kubectl get nodes -L topology.kubernetes.io/zone
kubectl -n starfleet get deployment probe -o jsonpath='{.spec.template.spec.containers[0].ports}{"\n"}'
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o yaml
```

Each endpoint has a `zone` field, copied from the label of its node, and no `hints` yet.

## Map a named port

Create a Service `probe-http` whose port 80 forwards to the container port named `http`. Save this as `service-probe-http.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-http
  namespace: starfleet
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
kubectl apply -f service-probe-http.yaml
```

Then check the result. The `curl` command must print `200`:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-http:80/healthz
```

## More things to try

- Add `trafficDistribution: PreferSameZone` to `probe-http` and read the `hints` of its EndpointSlice.
- Patch `sessionAffinity` to `ClientIP` and call the Service six times from `shuttle`.
- Create a NodePort Service with `externalTrafficPolicy: Local` and read the field back.
