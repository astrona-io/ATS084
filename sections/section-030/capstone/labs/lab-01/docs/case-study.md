---
exam_objectives:
- Customizing coreDNS for Services
---
# Starting Environment

The namespace `starfleet-084-030-cap` runs the Deployment `probe` with two replicas (label `app: probe`, podinfo on TCP port 9898, container port named `http`), the ClusterIP Service `probe` on port 9898, and the client pod `shuttle` with `curl`. It also has the Service `probe-pods`, which selects the same pods but is a normal ClusterIP Service with a virtual IP address.

The namespace `outpost-084-030-cap` runs the client pod `drifter` with `curl` and the ExternalName Service `probe-alias`, which points to `probe.outpost-084-030-cap.svc.cluster.local`, a name that does not exist. CoreDNS runs in `kube-system` with the default Corefile that kubeadm writes. No pod `tuned` and no ConfigMap `dns-report` exist.
