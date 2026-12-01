# Reading kube-proxy State

When a Service does not answer, the API objects can look correct while the rules on a node are wrong or old. To tell the two apart, you must read what kube-proxy actually configured on each node. This page shows where the mode is set, how to follow one Service through the rules, and how connection tracking, the health port and the logs help you find a fault.

## Where the configuration lives

On a kubeadm cluster, kind included, the kube-proxy DaemonSet starts each pod with a configuration file. Print the command of the container:

```sh
kubectl -n kube-system get daemonset kube-proxy -o jsonpath='{.spec.template.spec.containers[0].command}{"\n"}'
```

The command passes `--config` with the path of the file. kubeadm mounts that file from the ConfigMap `kube-proxy` in `kube-system`, under the key `config.conf`. The file holds a `KubeProxyConfiguration` object. Its main fields are:

- `mode`, which selects `iptables`, `ipvs` or `nftables`;
- `clusterCIDR`, which tells kube-proxy which addresses belong to pods;
- `nodePortAddresses`, which limits the node addresses that serve node ports;
- `conntrack`, which holds the connection tracking settings described further down;
- `ipvs` and `iptables`, which tune the scheduler and the sync periods of those modes.

The same settings exist as command-line options, such as `--proxy-mode` and `--nodeport-addresses`. On a kubeadm cluster you change the file in the ConfigMap, because that is where the DaemonSet reads its settings.

A change to the ConfigMap does not reach running pods. Each pod reads the file once, when it starts, so restart the DaemonSet after a change and wait until every pod is new:

```sh
kubectl -n kube-system rollout restart daemonset/kube-proxy
kubectl -n kube-system rollout status daemonset/kube-proxy
```

## Reading the active mode

The mode in the ConfigMap is a request. The mode that runs can differ, for example when the ConfigMap changed after the pods started. kube-proxy reports its active mode at the path `/proxyMode` on its metrics port, 10249. By default that port listens only on the loopback address of the node, so you read it from inside the node.

The nodes of the playground are containers. The commands below use `podman`; with Docker, write `docker` instead. Run them only against the node containers of this playground:

```sh
NODE=astro-ats-084-playground-020-01-worker
podman exec "$NODE" curl -s http://127.0.0.1:10249/proxyMode
```

The answer is the name of the active mode, `nftables` in the playground. Compare it with the `mode` line of the ConfigMap. A difference means that the pods have not restarted since the change, or that kube-proxy could not use the requested mode.

The logs give the same answer from the start-up of the pod. They name the IP family that kube-proxy detected, the proxier it created and any error from the kernel interface:

```sh
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide
kubectl -n kube-system logs daemonset/kube-proxy --tail=50
```

The `logs daemonset/kube-proxy` form reads one pod of the DaemonSet only. When you need a specific node, use the `-o wide` list to find the pod on that node and name it.

## Following one Service through the rules

Start from the objects. Read the cluster IP of `probe` and the endpoint addresses from its EndpointSlice:

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}'
```

Then search the nftables table of the worker for the cluster IP. The kube-proxy pod shares the network of its node, so the table it prints is the table of that node. Replace `<CLUSTER_IP>` with the address you read:

```sh
PROXY="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --field-selector spec.nodeName=astro-ats-084-playground-020-01-worker -o name)"
kubectl -n kube-system exec "$PROXY" -- nft list table ip kube-proxy | grep -n "<CLUSTER_IP>"
```

The matching lines are elements of maps that send the cluster IP and port to a chain for the Service. Read that chain in the full table, and you find the endpoint addresses and ports as DNAT targets. In iptables mode you do the same with `iptables-save -t nat | grep <CLUSTER_IP>` on the node, then follow the `KUBE-SVC-` chain and its `KUBE-SEP-` chains.

Two checks come out of this. The cluster IP must appear in the rules, or kube-proxy has not seen the Service. Every ready endpoint address of the slice must appear as a target, or the node has stale rules. kube-proxy adds only ready endpoints, so a pod that fails its readiness probe is missing on purpose.

## Connection tracking

The kernel keeps a connection tracking table, called conntrack. When the first packet of a connection hits a DNAT rule, the kernel records the original destination and the pod address it chose. Later packets of the same connection use the record and skip the rules. Reply packets use the record in reverse, so the client sees replies that come from the cluster IP.

This has two effects. First, a change of the rules does not move existing connections: a connection to a pod that left the endpoints keeps using its record until it ends or times out. Second, UDP has no connection setup, so a record can point at a pod that no longer exists. kube-proxy deletes the UDP records of removed endpoints to avoid this.

Send a request from `shuttle`, then list the records for port 9898 on the worker node:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
podman exec "$NODE" conntrack -L -p tcp --dport 9898
```

The request prints `200`. Each record names the original destination, the cluster IP, and the pod address that the reply comes from. If the command prints nothing, the connection ended and its record already expired, or the node image has no `conntrack` tool; send the request again and repeat.

kube-proxy also sizes and tunes the table. The `conntrack` block of its configuration sets the table size (`maxPerCore` and `min`), the timeouts for established and closing TCP connections and for UDP, and `tcpBeLiberal`, the setting behind the `--conntrack-tcp-be-liberal` option. A full table drops new connections, so a node with very many connections needs a larger table.

## The health and metrics ports

kube-proxy listens on port 10256 for a health check, which reports whether it synced its rules recently. A cloud load balancer uses this check, through the `healthCheckNodePort` of the Service, to find the nodes that serve a Service with `externalTrafficPolicy: Local`.

Port 10249 serves the metrics and `/proxyMode`. The metrics include the time of the last successful sync and the number of rule updates. A last sync far in the past means kube-proxy is stuck, and changes to Services no longer reach that node.

## A repeatable check

A short routine finds most faults in the proxy layer:

1. Confirm that the DaemonSet has one ready pod for each node.
2. Read the active mode and compare it with the ConfigMap.
3. Pick one Service, read its cluster IP and ready endpoint addresses, and confirm both appear in the rules of the node where the client runs.

If the cluster IP is missing from the rules, check that the kube-proxy pod on that node runs and has synced. If an endpoint is missing, check the readiness of the pod and the EndpointSlice. If everything is present, the fault is in the pod, in a policy or in the network between the nodes.

Rules exist on every node separately, so one node can have correct rules while another has old ones. When a Service works from some pods and not from others, group the failing clients by node with `kubectl get pods -o wide`. If all failing clients share one node, look at the kube-proxy pod of that node.

## Common pitfalls

> [!WARNING]
> Editing the ConfigMap changes nothing until the kube-proxy pods restart. Check `/proxyMode` or the logs before you trust the new mode.
>
> A rule change never ends an established connection. Test with a new connection, or the old conntrack record sends you to the old pod.
>
> `kubectl logs daemonset/kube-proxy` reads one pod only. Name the pod on the node with the problem.
