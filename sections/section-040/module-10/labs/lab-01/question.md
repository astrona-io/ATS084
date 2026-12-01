# Find And Fix Three Service Faults

In namespace `starfleet-084-040-01-01`, the Services `orders`, `billing` and `catalog` each fail for a different reason. The pod `drifter` in namespace `outpost-084-040-01-01` must get HTTP 200 from `http://<service>.starfleet-084-040-01-01.svc.cluster.local:9898/healthz` for all three.

1. Repair the Service `orders` so that it sends traffic only to the ready `orders` pods.
2. Repair the Service `billing` so that it sends traffic only to the ready `billing` pods on container port 9898.
3. Repair the Deployment `catalog` so that all its pods become ready and the Service `catalog` answers.
4. Create the ConfigMap `fault-report` in `starfleet-084-040-01-01` with the keys `orders-cause`, `billing-cause` and `catalog-cause`. Each value is one of `selector`, `target-port`, `readiness` or `protocol` and names the original cause.

Do not delete or recreate any Deployment or Service, keep every Service on port 9898, and keep an HTTP readiness probe on `catalog`.
