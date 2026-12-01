# Rewrite, Stub And Hosts Entries In The Corefile

Old clients in namespace `starfleet-084-030-02-01` still call `status.lab.test` and `legacy.lab.test`, and the `corp.test` domain lives on its own DNS server. Change the CoreDNS configuration (ConfigMap `coredns` in `kube-system`) and keep every plugin that is already in it.

1. In the root server block, add a `rewrite` rule so that `status.lab.test` is answered with the records of the Service `probe` in `starfleet-084-030-02-01`; `shuttle` must reach `http://status.lab.test:9898/healthz`.
2. Add a separate server block for `corp.test` on port 53 that forwards every query to `192.0.2.53`.
3. In the root server block, add a `hosts` plugin that answers `legacy.lab.test` with `192.0.2.10` and passes every other name on to the next plugin.
4. Create a pod `tuned` in `starfleet-084-030-02-01` with one container that runs `curlimages/curl:8.22.0`, keeps running, and sets the DNS option `ndots` to 2.

Do not restart or delete CoreDNS, and do not change the Service `probe` or the pods `shuttle` and `lookup`.
