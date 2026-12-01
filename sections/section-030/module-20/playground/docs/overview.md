# Playground Guide: The Corefile And Pod DNS

This playground is a clean environment for practice. It has no task, no grading and no `astrona submit`. Work in a shell on your own computer. A kubeconfig is the file that tells `kubectl`, the Kubernetes command-line tool, which cluster to use and which credentials to send. Select the kubeconfig of the playground and check the context, so you do not change the DNS of another cluster by mistake:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-030-02)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-030-02" || exit 1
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

Read the Corefile and save a copy before you change anything:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}'
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > Corefile.backup
```

## Practice ideas

The cluster is yours to change. These exercises follow the module:

- Add a rewrite rule for `status.lab.test` and call the name from `shuttle` after the reload.
- Add a `hosts` block that maps `legacy.lab.test` to the cluster IP of `probe`, then remove `fallthrough` for a moment and watch `probe` stop resolving.
- Add a stub zone for `corp.test` as its own server block and read the CoreDNS logs.
- Create a pod with `ndots` set to 2 and compare its `/etc/resolv.conf` with the one in `shuttle`.
- Restore the saved Corefile with `kubectl create configmap --dry-run=client -o yaml` piped into `kubectl apply`.

## Common pitfalls

> [!WARNING]
> Check the context before every session. Each Corefile change needs one to two minutes before it loads, so read the CoreDNS logs before you test. Never remove the `kubernetes`, `ready` or `health` lines.
