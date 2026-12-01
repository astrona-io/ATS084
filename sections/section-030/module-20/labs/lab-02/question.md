# Set The DNS Policy Of A Pod

Two new client pods in namespace `starfleet-084-030-02-02` need their own DNS settings: `tuned` must not inherit the default resolver configuration, and `scout` runs on the node network but must still resolve Service names.

1. Create a pod `tuned` with one container that runs `curlimages/curl:8.22.0` and keeps running. It uses `dnsPolicy: None`, and its only nameserver is the cluster IP of the Service `kube-dns` in `kube-system`.
2. Give `tuned` exactly one search domain, `starfleet-084-030-02-02.svc.cluster.local`, and the DNS option `ndots` set to 1, so that it reaches `http://probe:9898/healthz` by the short name.
3. Create a pod `scout` with one container that runs `curlimages/curl:8.22.0`, keeps running, uses the network of the node (`hostNetwork: true`) and resolves cluster names, so that it reaches `http://probe.starfleet-084-030-02-02.svc.cluster.local:9898/healthz`.

Do not change CoreDNS, the Service `probe` or the pod `shuttle`.
