# Playground Guide: Cluster DNS Records

This playground is a clean environment for practice. It has no task, no grading and no `astrona submit`. Work in a shell on your own computer. A kubeconfig is the file that tells `kubectl`, the Kubernetes command-line tool, which cluster to use and which credentials to send. Select the kubeconfig of the playground and check the context, so you do not work on another cluster by mistake:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-030-01)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-030-01" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you read the module.

## Look at the starting state

The playground is a two-node `kind` cluster that runs Kubernetes v1.35.0 with the default network plugin and the default CoreDNS Deployment. These workloads already run:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | A small web server (podinfo) on port 9898 |
| `starfleet` | `probe` Service | A ClusterIP Service on port 9898, port name `http` |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

List them, together with the DNS Service of the cluster:

```sh
kubectl -n starfleet get pods,services -o wide
kubectl -n outpost get pods
kubectl -n kube-system get service kube-dns
```

## Practice ideas

The cluster is yours to change. These exercises follow the module:

- Read `/etc/resolv.conf` in `shuttle` and in `drifter` and compare the first search entry.
- Call `probe` from `drifter` by its short name and by `probe.starfleet`, and explain why only one of them works.
- Create a headless Service for the `probe` pods and compare the address that `curl` reports with the cluster IP of `probe`.
- Create a pod with `hostname` and `subdomain` and call it by its own full name.
- Create an ExternalName Service in `outpost` that points to `probe.starfleet.svc.cluster.local` and call it from `drifter`.

## Common pitfalls

> [!WARNING]
> Check the context before every session; the `test` line protects other clusters from your changes. A short name only works from the namespace of the Service, so a failed call from `drifter` to `probe` is expected.
