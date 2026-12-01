---
exam_objectives:
- Customizing coreDNS for Services
---
# Starting Environment

The namespace `starfleet-084-030-01-01` runs the Deployment `probe` with two replicas (label `app: probe`, podinfo on TCP port 9898, container port named `http`) and the ClusterIP Service `probe` on port 9898. It also runs the pod `beacon` (the same podinfo container, label `app: beacon`, no `hostname` or `subdomain`) and the client pod `shuttle` with `curl`. The namespace `outpost-084-030-01-01` runs the client pod `drifter` with `curl`. No headless Service, no Service named `probe-alias` and no ConfigMap `dns-report` exist. CoreDNS runs with the default Corefile of the cluster.
