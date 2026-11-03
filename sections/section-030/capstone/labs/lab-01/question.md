---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# CoreDNS Capstone

Solve this question on: `terminal`

The cluster DNS setup is incomplete. Fix it and record the facts.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-030-cap)"
```

1. The Service `probe-pods` in `starfleet` must be headless. A cluster IP cannot be changed on an existing Service, so recreate it. It must select the `probe` Pods and use port 9898.
2. The ExternalName Service `probe-alias` in `outpost` must point to the full name of the Service `probe` in `starfleet`.
3. Add a `rewrite` rule to the Corefile so that `status.lab.test` is answered with the records of `probe.starfleet.svc.cluster.local`. Keep every existing plugin.
4. Create a Pod `tuned` in `starfleet` with the image `curlimages/curl:8.22.0` that keeps running and sets the DNS option `ndots` to 1.
5. Create the ConfigMap `dns-report` in `starfleet` with the keys `cluster-domain` (the domain in the `kubernetes` line of the Corefile), `kube-dns-ip` (the cluster IP of the Service `kube-dns`) and `headless-addresses` (the number of ready endpoint addresses of `probe-pods`).

A request from `drifter` to `http://probe-alias:9898/healthz` and a request from `shuttle` to `http://status.lab.test:9898/healthz` must both return 200. CoreDNS reloads the file by itself, so allow up to two minutes.
