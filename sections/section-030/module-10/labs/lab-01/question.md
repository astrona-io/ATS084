# Publish Headless, Pod And Alias Records

In namespace `starfleet-084-030-01-01`, clients must reach each `probe` pod by name, the pod `beacon` must get its own stable DNS name, and the client `drifter` in `outpost-084-030-01-01` must reach `probe` through a local name.

1. Create a headless Service `probe-pods` in `starfleet-084-030-01-01` that selects `app: probe` and has one TCP port 9898 named `http`.
2. Recreate the pod `beacon` with the same container, the label `app: probe`, the hostname `beacon` and the subdomain `probe-pods`, so that `shuttle` reaches `http://beacon.probe-pods.starfleet-084-030-01-01.svc.cluster.local:9898/healthz`.
3. Create an ExternalName Service `probe-alias` in `outpost-084-030-01-01` that points to the full DNS name of the Service `probe`, so that `drifter` reaches `http://probe-alias:9898/healthz`.
4. Create a ConfigMap `dns-report` in `starfleet-084-030-01-01` with the keys `cluster-domain` (the cluster domain that CoreDNS serves), `first-search` (the first search domain in the `/etc/resolv.conf` of `shuttle`) and `kube-dns-ip` (the cluster IP of the Service `kube-dns`).

Do not change the Service `probe`, the Deployment `probe` or the CoreDNS configuration.
