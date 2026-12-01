---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Publish Headless And Alias Records

Solve this question on: `terminal`

The team wants a headless Service for the `probe` Pods, an alias in the other namespace and a record of the DNS facts of the cluster. Read the values from the live cluster. Do not guess them.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-030-01-01)"
```

1. Create a headless Service `probe-pods` in `starfleet` that selects the `probe` Pods and uses port 9898.
2. Create an ExternalName Service `probe-alias` in `outpost` whose target is the full name of the Service `probe` in `starfleet` (cluster domain `cluster.local`).
3. Create the ConfigMap `dns-report` in `starfleet` with the keys `cluster-domain` (the domain in the `kubernetes` line of the Corefile of CoreDNS), `first-search` (the first `search` entry in `/etc/resolv.conf` of the Pod `shuttle`) and `kube-dns-ip` (the cluster IP of the Service `kube-dns` in `kube-system`).

A request from `drifter` to `http://probe-alias:9898/healthz` must return 200. Do not change CoreDNS or the existing workloads.
