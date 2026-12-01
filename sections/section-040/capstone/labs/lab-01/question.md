# Service Troubleshooting Capstone

In namespace `starfleet-084-040-cap`, the Services `shipping`, `inventory` and `returns` each fail for a different reason. The pod `drifter` in namespace `outpost-084-040-cap` must get HTTP 200 from `http://<service>.starfleet-084-040-cap.svc.cluster.local:9898/healthz` for all three.

1. Repair the Service `shipping` so that it sends traffic to the ready `shipping` pods on container port 9898.
2. Repair the Deployment `inventory` so that all its pods become ready and the Service `inventory` answers.
3. Repair the Service `returns` so that it answers HTTP requests on port 9898.
4. Create the ConfigMap `fault-report` in `starfleet-084-040-cap` with the keys `shipping-cause`, `inventory-cause` and `returns-cause`. Each value is one of `selector`, `target-port`, `readiness`, `protocol` or `listen-address` and names the original cause.

Do not delete or recreate any Deployment or Service, keep every Service on port 9898, and keep the HTTP readiness probe of `inventory`.
