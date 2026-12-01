---
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Playground Guide: Packet And Node-Level Tools

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-040-02)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-040-02" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module.

## Look at the starting state

This playground is a two-node kind cluster that runs Kubernetes v1.37 with the default network plugin and kube-proxy in iptables mode. The `starfleet` namespace runs one `probe` pod (podinfo on TCP port 9898) behind two Services: `probe`, of type `ClusterIP`, and `probe-edge`, of type `LoadBalancer` with `externalTrafficPolicy: Local`. It also runs the `shuttle` client pod with `curl`. The `outpost` namespace runs the `drifter` client pod with `curl`. List the objects and the node of each pod:

```sh
kubectl -n starfleet get deployments,services,endpointslices,pods -o wide
kubectl -n outpost get pods -o wide
```

The external IP of `probe-edge` stays pending, because kind has no load balancer controller. Its node port and its health check node port still work.

## Send a healthy request

A healthy result is the reference for every check you run later. Send the same request from both client pods. The `drifter` pod is in another namespace, so it uses the name `probe.starfleet`:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:9898/healthz
```

Both commands print `200`.

## Common pitfalls

> [!WARNING]
> Every ephemeral container you add stays in its pod until the pod is deleted, and every node debug pod has wide access to the node. Delete the `node-debugger-…` pods when you are done, and restart the `probe` Deployment with `kubectl -n starfleet rollout restart deployment probe` if you want a pod without ephemeral containers.
