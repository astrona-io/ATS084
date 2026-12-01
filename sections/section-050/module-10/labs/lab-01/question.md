# Add Probes To A Deployment

In namespace `starfleet-084-050-01-01`, the Deployment `web` (container `web`, podinfo on TCP port 9898) has no probes, so the Service `web` sends traffic to pods that may not be able to answer.

1. Add a startup probe: HTTP GET `/healthz` on port 9898, `periodSeconds: 2`, `failureThreshold: 30`.
2. Add a liveness probe: HTTP GET `/healthz` on port 9898, `periodSeconds: 10`, `failureThreshold: 3`.
3. Add a readiness probe: HTTP GET `/readyz` on port 9898, `periodSeconds: 5`, `failureThreshold: 2`.
4. Create a headless Service `web-peers` (port 9898) that selects `app: web` and publishes the addresses of `web` pods that are not ready.
5. Roll the change out so that two `web` pods with the new probes are ready, both are ready endpoints of the Service `web`, and `shuttle` gets HTTP 200 from `http://web:9898/readyz`.

Do not change the Service `web`, the replica count or the image.
