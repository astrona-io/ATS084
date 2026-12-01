# Repair And Customize Cluster DNS

The DNS setup for namespace `starfleet-084-030-cap` is half done: the per-pod Service is not headless, the alias in `outpost-084-030-cap` points nowhere, and an old client still calls `status.lab.test`.

1. Make the Service `probe-pods` in `starfleet-084-030-cap` headless. It must still select `app: probe` and have one TCP port 9898 named `http`.
2. Point the ExternalName Service `probe-alias` in `outpost-084-030-cap` at the full DNS name of the Service `probe`, so that `drifter` reaches `http://probe-alias:9898/healthz`.
3. In the root server block of the Corefile, add a `rewrite` rule so that `status.lab.test` is answered with the records of the Service `probe`; `shuttle` must reach `http://status.lab.test:9898/healthz`.
4. Create a pod `tuned` in `starfleet-084-030-cap` that runs `curlimages/curl:8.22.0` and keeps running, with `dnsPolicy: None`, the cluster IP of `kube-dns` as its only nameserver, `starfleet-084-030-cap.svc.cluster.local` as its only search domain and the option `ndots` set to 1.
5. Create a ConfigMap `dns-report` in `starfleet-084-030-cap` with the keys `cluster-domain` (the cluster domain that CoreDNS serves), `kube-dns-ip` (the cluster IP of the Service `kube-dns`) and `headless-addresses` (the number of ready endpoint addresses of `probe-pods`).

Keep every plugin that is already in the Corefile, and do not change the Deployment `probe` or the Service `probe`.
