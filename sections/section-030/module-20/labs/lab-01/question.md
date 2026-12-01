---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Rewrite A Name And Tune A Pod

Solve this question on: `terminal`

A legacy client calls `status.lab.test`, and the team moved that service into the cluster as `probe`. Change CoreDNS so that the old name works. Keep every existing plugin.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-030-02-01)"
```

1. Add a `rewrite` rule to the root server block of the Corefile so that `status.lab.test` is answered with the records of `probe.starfleet.svc.cluster.local`.
2. Add a stub zone server block for `corp.test` on port 53 that forwards to `192.0.2.53`.
3. Create a Pod `tuned` in `starfleet` that uses the image `curlimages/curl:8.22.0`, keeps running and sets the DNS option `ndots` to 2.

A request from `shuttle` to `http://status.lab.test:9898/healthz` must return 200. CoreDNS reloads the file by itself, so allow up to two minutes after your change.
