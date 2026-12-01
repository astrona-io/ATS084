---
exam_objectives:
- Customizing coreDNS for Services
---
# Starting Environment

The namespace `starfleet-084-030-02-02` runs the Deployment `probe` with two replicas (label `app: probe`, podinfo on TCP port 9898, container port named `http`), the ClusterIP Service `probe` on port 9898, and the client pod `shuttle` with `curl`. Every pod in the namespace uses the default DNS policy `ClusterFirst`.

CoreDNS runs in `kube-system` with the default Corefile that kubeadm writes, behind the Service `kube-dns`. No pod `tuned` and no pod `scout` exist.
