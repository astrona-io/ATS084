---
exam_objectives:
- Customizing coreDNS for Services
---
# Starting Environment

CoreDNS runs in `kube-system` with the default Corefile that kubeadm writes: one root server block `.:53` that holds, among others, the `errors`, `health`, `ready`, `kubernetes`, `forward`, `cache` and `reload` plugins. The Corefile is the key `Corefile` of the ConfigMap `coredns`.

The namespace `starfleet-084-030-02-01` runs the Deployment `probe` with two replicas (podinfo on TCP port 9898) and the ClusterIP Service `probe` on port 9898. It also runs two client pods: `shuttle` with `curl` and `lookup` with `busybox` 1.36.1, which has `nslookup`. No pod named `tuned` exists. Nothing answers DNS queries at `192.0.2.53` or HTTP requests at `192.0.2.10`; both are documentation addresses.
