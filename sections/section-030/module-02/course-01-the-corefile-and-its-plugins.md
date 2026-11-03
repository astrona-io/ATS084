---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# The Corefile And Its Plugins

CoreDNS reads one configuration file, the Corefile. In a Kubernetes cluster the file is the key `Corefile` of the ConfigMap `coredns` in the namespace `kube-system`. The ConfigMap is mounted into the CoreDNS Pods, so a change to the ConfigMap changes the file that the process reads.

## The structure

A Corefile is a list of server blocks. A server block starts with one or more zones and a port, and its body lists plugins:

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

The zone `.` means the root zone, which matches every name. Port 53 is the standard DNS port. Your cluster may show a slightly different file, so read the real one before you change anything.

A query is handled by the server block with the longest matching zone. Inside the block, the order of plugins does not come from the order of lines. The order is fixed when CoreDNS is built, so writing a plugin earlier in the file does not run it earlier.

## What the default plugins do

| Plugin | Job |
| --- | --- |
| `errors` | Prints errors to standard output |
| `health` | Serves a liveness endpoint, and `lameduck` delays shutdown so that queries finish |
| `ready` | Serves a readiness endpoint on port 8181 that the Pod readiness probe uses |
| `kubernetes` | Answers names of the cluster domain from Services, EndpointSlices and Pods |
| `prometheus` | Serves metrics on port 9153 |
| `forward` | Sends other names to an upstream resolver |
| `cache` | Keeps answers for the given number of seconds |
| `loop` | Stops CoreDNS if a forwarding loop is found |
| `reload` | Checks the Corefile and reloads it when it changes |
| `loadbalance` | Rotates the order of address records in an answer |

In the `kubernetes` plugin, `pods insecure` makes CoreDNS answer Pod address names without a check. `fallthrough` passes reverse queries that the plugin cannot answer to the next plugin. `ttl 30` sets the time that clients may cache an answer.

## Changing the file

Edit the ConfigMap, and CoreDNS reloads the file. The `reload` plugin checks the file about every 30 seconds, plus a random delay of up to 15 seconds. The kubelet also needs time to update the mounted file after the ConfigMap changes, which can take up to a minute or more. In total, a change is live in about one to two minutes without a Pod restart.

Check that the new file is valid before you trust it. If the new Corefile has an error, CoreDNS keeps running with the old configuration and prints the error to its logs. A restart with an invalid file fails, which is why you should read the logs after every change.

## Rewriting a name

The `rewrite` plugin changes the query before the `kubernetes` plugin sees it. A rule has this form:

`rewrite name exact status.lab.test probe.starfleet.svc.cluster.local`

The query for `status.lab.test` is answered as a query for the Service `probe`. CoreDNS changes the name in the answer back to the name that the client asked for, so the client accepts the answer. A rewrite is useful to keep an old host name working after a move into the cluster. It works only for names that the client sends to CoreDNS, so the search list rules of the Pod resolver still apply.

## A stub zone

A stub zone sends one domain to its own DNS server. You add a second server block:

```
corp.example:53 {
    errors
    cache 30
    forward . 10.20.0.53
}
```

Queries for `corp.example` and every name below it go to `10.20.0.53`. All other names use the root block. The same result is possible with a `forward` line inside the root block that names the zone, but a separate block gives the zone its own cache and plugin list.

## Forwarders for everything

The `forward` line of the root block decides where every other name goes. You can replace `/etc/resolv.conf` with a list of addresses, for example the resolver of your company. The plugin can also use several upstreams, and it marks one as down after repeated failures. The `policy` option selects random, round robin or sequential use.

## Other plugins to know

The `hosts` plugin answers names from a list of lines that look like a hosts file. The `template` plugin builds answers from a pattern. The `autopath` plugin lets CoreDNS answer the search list steps itself, and it replaces many client queries by one. The `log` plugin prints every query, which is useful for a short debug session and expensive in production.

## Try it

Read the Corefile and the CoreDNS logs in the playground:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}'
kubectl -n kube-system get deployment coredns
kubectl -n kube-system logs deployment/coredns --tail=20
```

The first command prints the real Corefile of your cluster. Find the `kubernetes` and `forward` lines in it and compare them with the table above.

## Common pitfalls

> [!WARNING]
> Do not remove the `kubernetes` plugin, `ready` or `health`. Without them cluster names stop resolving or the CoreDNS Pods fail their probes and restart.

- Replacing the whole Corefile instead of adding a line can drop plugins that you did not mean to remove.
- A change is not instant, so test again after one or two minutes.
- A rewrite changes only the query that CoreDNS receives. The client still expands the name with its search list first.
- The `log` plugin prints every query and can fill the logs of a busy cluster.
