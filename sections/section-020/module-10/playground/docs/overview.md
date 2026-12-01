---
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Playground Guide: kube-proxy In nftables Mode

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-020-01)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-020-01" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module. This is a playground, not a lab: there is no task, no `astrona submit` and no pass or fail.

## Look at the starting state

The playground is a `kind` cluster with one control-plane node and one worker, Kubernetes v1.37.0, the default kind network plugin, and kube-proxy in nftables mode. The `starfleet` namespace runs the `probe` pods behind the `probe` Service on port 9898 and the `shuttle` client pod. The `outpost` namespace runs the `drifter` client pod. List them, then list the kube-proxy pods with their nodes:

```sh
kubectl -n starfleet get deployment,service,pod -o wide
kubectl -n outpost get pod drifter
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide
```

## Read the requested and the active mode

The ConfigMap `kube-proxy` holds the configuration file that each kube-proxy pod reads at start. The node containers serve the active mode on the loopback address, port 10249. The commands use `podman`; with Docker, write `docker` instead:

```sh
kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -n 'mode'
podman exec astro-ats-084-playground-020-01-worker curl -s http://127.0.0.1:10249/proxyMode
```

Both name `nftables`. The first is the mode the file asks for, the second the mode that runs.

## Find one Service in the rules

Read the cluster IP of `probe`, store the name of the kube-proxy pod on the worker, and search its nftables table for the address. Replace `<CLUSTER_IP>` with the address from the first command:

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
PROXY="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --field-selector spec.nodeName=astro-ats-084-playground-020-01-worker -o name)"
kubectl -n kube-system exec "$PROXY" -- nft list table ip kube-proxy | grep -n "<CLUSTER_IP>"
```

Now change the endpoints and watch the rules follow. Scale `probe` to four replicas, wait for the rollout, and read the endpoint addresses and the full table again:

```sh
kubectl -n starfleet scale deployment probe --replicas=4
kubectl -n starfleet rollout status deployment/probe
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}'
kubectl -n kube-system exec "$PROXY" -- nft list table ip kube-proxy | less
```

Every new pod address appears in the chain of the Service. Scale back to two replicas when you are done.

## Watch connection tracking

Send a request from `shuttle` and list the conntrack records for port 9898 on the worker node:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
podman exec astro-ats-084-playground-020-01-worker conntrack -L -p tcp --dport 9898
```

Each record holds the cluster IP that the client asked for and the pod address that answered. Run the request from `drifter` in `outpost` as well, with the name `probe.starfleet`, and compare the records.

## Try a node port

Expose `probe` on a node port, read the InternalIP address of the worker, and call it from `shuttle`. In nftables mode the node port answers on the primary address of each node:

```sh
kubectl -n starfleet expose deployment probe --name=probe-node --type=NodePort --port=9898
kubectl -n starfleet get service probe-node
kubectl get nodes -o wide
```

Call `http://<WORKER_IP>:<NODE_PORT>/healthz` from `shuttle`, with the address and the node port from the output, and search the nftables table for the node port number.

## Common pitfalls

> [!WARNING]
> Run `podman exec` or `docker exec` only against the node containers whose names start with `astro-ats-084-playground-020-01`. Other containers belong to other clusters.
>
> A change to the ConfigMap `kube-proxy` does nothing until you restart the DaemonSet. If you change the mode here, compare `/proxyMode` before and after the restart.
