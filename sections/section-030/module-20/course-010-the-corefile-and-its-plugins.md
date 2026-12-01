# The Corefile And Its Plugins

Every DNS answer in the cluster comes from CoreDNS, so a change to its configuration changes name resolution for every pod at once. That makes the configuration powerful and risky. A small typo can stop CoreDNS from loading the change, and a missing line can stop all Service names from resolving. Before you add anything, you need to know what the configuration file holds, which lines must stay, and how a change reaches the running pods.

## Where the Corefile lives

CoreDNS reads one configuration file, the Corefile. In a Kubernetes cluster that file is the key `Corefile` of the ConfigMap `coredns` in the namespace `kube-system`. A ConfigMap is an API object that holds configuration text. The CoreDNS Deployment mounts it as a volume, so the process reads the ConfigMap as a normal file. Print it from your playground:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}'
kubectl -n kube-system get deployment coredns
```

The Corefile of a `kubeadm` or `kind` cluster looks close to this; your cluster can differ in details, so always read the real file before you change it:

```
.:53 {
    errors
    health {
       lameduck 5s
    }
    ready
    kubernetes cluster.local in-addr.arpa ip6.arpa {
       pods insecure
       fallthrough in-addr.arpa ip6.arpa
       ttl 30
    }
    prometheus :9153
    forward . /etc/resolv.conf {
       max_concurrent 1000
    }
    cache 30
    loop
    reload
    loadbalance
}
```

## Server blocks and plugins

A Corefile is a list of server blocks. Each block starts with one or more zones and a port, followed by a body in braces. A zone is a DNS domain and every name below it. The zone `.` is the root zone, which matches every name, and port 53 is the standard DNS port. So `.:53` means "every name, on port 53".

When a query arrives, CoreDNS picks the server block with the longest zone that matches the name. A block for `corp.test:53` therefore wins over `.:53` for `db.corp.test`, and the root block handles everything else. This rule is what makes extra server blocks useful.

Inside a block, each line names a plugin, a piece of CoreDNS that does one job, with its options. A plugin can answer the query, change it, or pass it on to the next plugin. The order in which plugins run is fixed when CoreDNS is built, not by the order of the lines in the Corefile. Moving a line up does not make that plugin run earlier. For the plugins in this module, the build order is `rewrite`, then `hosts`, then `kubernetes`, then `forward`.

## What the default plugins do

Each line of the default file has a job, and several of them keep the CoreDNS pods alive:

| Plugin | Job |
| --- | --- |
| `errors` | Writes errors to the standard output of the pod, which becomes its log |
| `health` | Serves the liveness endpoint on port 8080; `lameduck 5s` delays shutdown so running queries finish |
| `ready` | Serves the readiness endpoint on port 8181 that the readiness probe of the pod uses |
| `kubernetes` | Answers names in the cluster domain and the reverse zones from Services, EndpointSlices and pods |
| `prometheus` | Serves metrics on port 9153 |
| `forward` | Sends all other names to an upstream resolver, here the resolver file of the node |
| `cache` | Keeps answers for up to the given number of seconds |
| `loop` | Stops CoreDNS if it finds that its queries come back to itself |
| `reload` | Checks the Corefile for changes and loads a changed file without a restart |
| `loadbalance` | Shuffles the order of address records in each answer |

The options of the `kubernetes` plugin also matter. The first word after the plugin name is the cluster domain, here `cluster.local`. `pods insecure` makes CoreDNS answer address names of pods without checking them. `fallthrough in-addr.arpa ip6.arpa` passes reverse queries that the plugin cannot answer on to the next plugin. `ttl 30` tells clients they may cache an answer for 30 seconds.

Two plugins help you debug. `errors` is always on and logs failures. `log` writes one line for every query, which shows exactly what clients ask for. It is useful for a short debug session and expensive on a busy cluster, so add it, read the logs and remove it again.

## How a change reaches CoreDNS

A change to the ConfigMap reaches the process in two steps. First the kubelet on each node updates the mounted file. That is not instant; the kubelet syncs ConfigMap volumes periodically, which can take up to about a minute. Then the `reload` plugin notices the new content. It checks the file about every 30 seconds, with a random extra delay of up to 15 seconds so that all replicas do not reload at the same moment. In total, expect one to two minutes between saving and a live change, with no restart of the pods.

If the new Corefile has an error, CoreDNS does not stop. It logs the error and keeps serving with the old configuration. A restart of the pods with a broken Corefile is much worse: the new pods cannot start, and the cluster loses DNS. Never restart CoreDNS to "apply" a change before the logs show that the reload worked.

## Editing the ConfigMap safely

A safe edit has four steps: save a copy, make the change, read the logs, and restore the copy if the change failed. Start by saving the current Corefile to a file:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > Corefile.backup
```

Now edit the ConfigMap in place. `kubectl edit` opens the live object in your editor and sends it back when you save and close the editor:

```sh
kubectl -n kube-system edit configmap coredns
```

Add lines and keep the indentation of the Corefile under `Corefile: |`, because the editor sends the change only if the whole object is still valid YAML. Do not retype the file from memory; a missing `kubernetes`, `ready` or `health` line breaks cluster names or makes the CoreDNS pods fail their probes.

After one to two minutes, read the logs of the CoreDNS pods:

```sh
kubectl -n kube-system logs deployment/coredns --tail=20
```

The `reload` plugin logs a line when it loads a new configuration, and the `errors` plugin or the parser logs a line when it cannot. If the change failed, restore the copy. The command below builds a ConfigMap from the saved file and applies it over the live one:

```sh
kubectl -n kube-system create configmap coredns --from-file=Corefile=Corefile.backup --dry-run=client -o yaml | kubectl apply -f -
```

The `--dry-run=client -o yaml` part only prints the object, and `kubectl apply` sends it to the API server. You can use the same pipeline to apply a Corefile that you edited as a local file.

![Diagram: the safe editing loop for the CoreDNS ConfigMap](images/corefile-edit-loop.svg)

A change becomes live only after the kubelet and the `reload` plugin have both seen it, and the logs tell you whether it loaded.

You now know what the default Corefile holds, which plugins must stay, and how to change it without losing DNS. The next step is to use that safe loop for real changes: renaming a name, sending one domain to its own server, and adding fixed host entries.

## Common pitfalls

> [!WARNING]
> Never remove `kubernetes`, `ready` or `health`, and never replace the Corefile with a file typed from memory. The order of lines does not change the order in which plugins run. A change needs one to two minutes to load, so read the logs before you decide it failed, and do not restart CoreDNS with a Corefile that has not loaded cleanly. Remove the `log` plugin after debugging, because it logs every query.
