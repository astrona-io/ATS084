---
exam_objectives:
- Configuring L4 Services
---
# Starting Environment

The cluster runs Kubernetes v1.37.0 in dual-stack mode. The ServiceCIDR `kubernetes` holds the IPv4 Service range `10.96.0.0/16` and the IPv6 Service range `fd00:10:96::/112`, with IPv4 first. No other ServiceCIDR exists.

The namespace `starfleet-084-010-03-01` runs the Deployment `probe` with two replicas (label `app: probe`, podinfo on TCP port 9898) and the ClusterIP Service `probe` on port 9898. The Service `probe` sets no `ipFamilyPolicy`, so it is `SingleStack` with one IPv4 cluster IP. The namespace also runs the client pod `shuttle` with `curl`, and the ConfigMap `probe-start`, which records the IPv4 cluster IP that `probe` had at the start. No Service named `probe-fixed` or `probe-extra` exists.
