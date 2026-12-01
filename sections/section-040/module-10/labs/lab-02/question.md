# Find A Loopback Listener And A Wrong Protocol

In namespace `starfleet-084-040-01-02`, the Services `inventory` and `returns` each fail for a different reason. The pod `drifter` in namespace `outpost-084-040-01-02` must get HTTP 200 from `http://<service>.starfleet-084-040-01-02.svc.cluster.local:9898/healthz` for both.

1. Repair the Deployment `inventory` so that all its pods become ready and the Service `inventory` answers.
2. Repair the Service `returns` so that it answers HTTP requests on port 9898.
3. Create the ConfigMap `fault-report` in `starfleet-084-040-01-02` with the keys `inventory-cause` and `returns-cause`. Each value is one of `selector`, `target-port`, `readiness`, `protocol` or `listen-address` and names the original cause.

Do not delete or recreate any Deployment or Service, keep every Service on port 9898, and keep the HTTP readiness probe of `inventory`.
