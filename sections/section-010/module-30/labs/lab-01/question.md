# Allocate Service Addresses For Two IP Families

In namespace `starfleet-084-010-03-01`, IPv6 clients must reach the Service `probe`, one Service needs a fixed address in the static band, and the cluster needs an extra IPv4 Service range.

1. Change the Service `probe` to `ipFamilyPolicy: RequireDualStack` with `ipFamilies` IPv4 then IPv6. It must keep its current IPv4 cluster IP, and `shuttle` must reach `probe` on its IPv6 cluster IP at port 9898.
2. Create a Service `probe-fixed` that selects `app: probe` on port 9898 with the cluster IP `10.96.0.50`.
3. Create a ServiceCIDR `starfleet-extra` with the single range `10.97.0.0/24`, and make sure it is ready.
4. Create a Service `probe-extra` that selects `app: probe` on port 9898 with the cluster IP `10.97.0.20`.

Do not delete the Service `probe`, and do not change the Deployment `probe` or the ServiceCIDR `kubernetes`.
