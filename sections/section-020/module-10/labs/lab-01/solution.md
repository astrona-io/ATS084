# Switch kube-proxy To nftables Mode — Solution

You solve this lab with one ConfigMap edit, one restart and one Service. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

kube-proxy is the node component that turns Services into packet rules in the kernel of each node. Read its pods, the mode in its configuration file, and the Service `probe`:

```sh
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide
kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -n '^mode'
kubectl -n starfleet-084-020-01-01 get service probe
```

There is one kube-proxy pod on each node. The `mode` line names `iptables`. The Service `probe` has a cluster IP and no node port.

## Step 2: set the mode in the ConfigMap (check `proxy-config`)

On a cluster built with kubeadm, which includes kind, kube-proxy reads a `KubeProxyConfiguration` object from the key `config.conf` of the ConfigMap `kube-proxy`. Its `mode` field selects the back end: `iptables`, `ipvs` or `nftables`. Open the ConfigMap in your editor:

```sh
kubectl -n kube-system edit configmap kube-proxy
```

Inside `config.conf`, find the line that starts with `mode:` and change its value to `nftables`, so that the line reads `mode: nftables`. Keep the indentation as it is, save the file and close the editor. Then check the line again:

```sh
kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -n '^mode'
```

## Step 3: restart kube-proxy (check `proxy-active`)

kube-proxy reads the file only when it starts, so the running pods still use iptables. Restart the DaemonSet and wait until both new pods are ready:

```sh
kubectl -n kube-system rollout restart daemonset/kube-proxy
kubectl -n kube-system rollout status daemonset/kube-proxy
```

In nftables mode, kube-proxy writes its rules into its own nftables table, `ip kube-proxy`. Read the cluster IP of `probe` and look for it in the table of each kube-proxy pod. The kube-proxy container includes the `nft` tool, so you can run it with `kubectl exec`. Replace `<KUBE_PROXY_POD>` with a pod name from the first command:

```sh
kubectl -n starfleet-084-020-01-01 get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
kubectl -n kube-system get pods -l k8s-app=kube-proxy
kubectl -n kube-system exec <KUBE_PROXY_POD> -- nft list table ip kube-proxy | grep <CLUSTER_IP>
```

The `grep` prints at least one line with the cluster IP. If `nft` says that the table does not exist, the pod still runs in iptables mode: check the ConfigMap and restart again.

## Step 4: create the NodePort Service (check `probe-node`)

A NodePort Service opens the same port on every node and sends the connections to the selected pods. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet-084-020-01-01
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30090
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

## Step 5: test the node port

Read the InternalIP address of the worker node, then send a request from `shuttle` to that address and the node port. Replace `<WORKER_IP>` with the address:

```sh
kubectl get nodes -o wide
kubectl -n starfleet-084-020-01-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://<WORKER_IP>:30090/healthz
```

The command must print `200`. In nftables mode, kube-proxy accepts node ports only on the primary address of each node by default, which is the InternalIP address. Confirm that the node port is in the table of the worker's kube-proxy pod:

```sh
kubectl -n kube-system exec <KUBE_PROXY_POD> -- nft list table ip kube-proxy | grep 30090
```

## Step 6: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> A changed ConfigMap does nothing until the kube-proxy pods restart. The check `proxy-active` reads the nftables table of the running pods, not the file.
>
> Do not delete the DaemonSet or edit rules on a node by hand. kube-proxy owns its table and rewrites it on the next sync.
>
> Test the node port with the node's InternalIP address. In nftables mode, kube-proxy does not accept node ports on `127.0.0.1` or other local addresses by default.
