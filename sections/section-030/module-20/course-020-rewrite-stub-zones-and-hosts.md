# Rewrite Rules, Stub Zones And Host Entries

The default Corefile answers cluster names and forwards everything else. Real clusters often need a little more. An application moved into the cluster still calls its old host name. A company domain must go to the company DNS server, not to the public internet. A legacy system has a fixed address and no DNS record at all. CoreDNS handles each of these with one plugin or one extra server block, and each change uses the safe editing loop: save a copy, edit the ConfigMap, wait, and read the logs.

## Rewriting a name

The `rewrite` plugin changes a query before the plugins after it see it. A rule for one exact name looks like this:

```
rewrite name exact status.lab.test probe.starfleet.svc.cluster.local
```

A query for `status.lab.test` is handled as a query for the Service `probe` in `starfleet`, so the `kubernetes` plugin answers it with the cluster IP of `probe`. With `name exact`, CoreDNS also writes the original name back into the answer, so the client sees an answer for the name it asked for and accepts it. Other match types exist, such as `prefix`, `suffix` and `regex`, but `exact` is the safe choice for a single name.

Add the rule in the playground. Save a copy of the Corefile, open the ConfigMap, and add the line inside the `.:53` block, right after `ready`, with the same indentation as the other plugins:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > Corefile.backup
kubectl -n kube-system edit configmap coredns
```

Wait one to two minutes, read the CoreDNS logs, and then call the new name from `shuttle`:

```sh
kubectl -n kube-system logs deployment/coredns --tail=20
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://status.lab.test:9898/healthz
```

The call prints `200` once the change has loaded. The name `status.lab.test` has two dots, fewer than `ndots:5`, so the resolver of `shuttle` first tries it with each search suffix. Those queries return `NXDOMAIN`, and the last query, for the name as written, reaches the rewrite rule. A rewrite only acts on the names that the client actually sends.

## Sending one domain to its own server

A stub zone is a domain that CoreDNS sends to a different DNS server than the rest. You add it as a second server block, outside the braces of `.:53`:

```
corp.test:53 {
    errors
    cache 30
    forward . 192.0.2.53
}
```

Every name under `corp.test` now goes to the server at `192.0.2.53`, because this block has the longest matching zone. All other names stay in the root block. In the `forward` line, the dot means "every name that reaches this block". A separate block gives the zone its own cache and its own plugins, and it keeps the root block unchanged. The address `192.0.2.53` belongs to a range reserved for documentation, so in the playground nothing answers there and lookups for `corp.test` fail; in a real cluster it is the address of your company DNS server.

## Choosing the upstream for everything else

The `forward` line of the root block decides where all other names go. The default `forward . /etc/resolv.conf` uses the DNS servers of the node. You can replace the file with up to 15 addresses, for example two company resolvers:

```
forward . 10.20.0.53 10.20.0.54 {
    policy sequential
}
```

The plugin checks the health of each upstream and stops using one that fails repeatedly. The `policy` option chooses how it picks an upstream: `random` (the default), `round_robin` or `sequential`, which always tries the first healthy server first.

## Fixed host entries

The `hosts` plugin answers names from lines in the format of an `/etc/hosts` file: an address followed by one or more names. It reads the file `/etc/hosts` of the CoreDNS container by default, and you can name another file or write entries inline in the Corefile. Inline entries take precedence over entries from the file:

```
hosts {
    192.0.2.10 legacy.lab.test
    fallthrough
}
```

The plugin also answers the matching reverse query for each address, unless you add `no_reverse`. Its other options are `ttl`, the cache time it gives clients (3600 seconds by default), and `reload`, how often it rereads its file (every 5 seconds by default).

The most important option is `fallthrough`. Without it, the `hosts` plugin answers every query that reaches it: names it knows get their address, and every other name gets an answer that says the name does not exist and goes no further. Because `hosts` runs before `kubernetes` and `forward`, a `hosts` block without `fallthrough` in the root block would stop Service names and external names from resolving. With `fallthrough`, names that the plugin does not know go on to the next plugin.

![Diagram: how CoreDNS chooses a server block and passes a query along the plugin chain](images/corefile-plugin-chain.svg)

A query first selects the server block with the longest matching zone, then passes the plugins of that block in their built-in order until one of them answers.

To see a host entry work end to end in the playground, map a new name to the cluster IP of `probe`. Read that address first:

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
```

Add a `hosts` block with that address and the name `legacy.lab.test`, plus `fallthrough`, under the rewrite line. After the reload, both the new name and the normal Service name answer from `shuttle`:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://legacy.lab.test:9898/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
```

Both commands print `200`. The second one proves that `fallthrough` works, because `probe` passed the `hosts` plugin on its way to `kubernetes`.

You can now change what CoreDNS answers for the whole cluster: one name with `rewrite`, one domain with a stub zone, the upstream with `forward`, and fixed addresses with `hosts`. All of these act on every pod. What is still open is how to change DNS for one pod only.

## Common pitfalls

> [!WARNING]
> A `hosts` block in the root block without `fallthrough` stops every other name from resolving. Put a stub zone in its own server block outside the braces of `.:53`. A rewrite acts only on names the client sends, after its search list. Use a full name as the rewrite target. Each change needs one to two minutes and a look at the logs before you test it.
