---
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Playground Guide: Service Fault Finding

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-040-01)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-040-01" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module.

## Look at the starting state

This playground is a two-node kind cluster that runs Kubernetes v1.35 with the default network plugin and kube-proxy in iptables mode. The `starfleet` namespace runs two `probe` pods (podinfo on TCP port 9898) behind the `probe` Service, and the `shuttle` client pod with `curl`. The `outpost` namespace runs the `drifter` client pod with `curl`. List the objects:

```sh
kubectl -n starfleet get deployments,services,endpointslices,pods -o wide
kubectl -n outpost get pods -o wide
```

## Send a healthy request

A healthy result is the reference for every fault you cause later. Send the same request from both client pods. The `drifter` pod is in another namespace, so it uses the name `probe.starfleet`:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:9898/healthz
```

Both commands print `200`.

## Common pitfalls

> [!WARNING]
> Repair every fault you cause before you cause the next one, and compare against the healthy result above. Two faults at once make the error text and the EndpointSlice hard to read.
