# Repair And Expose The Probe Service

In namespace `starfleet-084-010-01-01`, the Deployment `probe` runs two pods labelled `app: probe` that serve HTTP on port 9898, but the Service `probe` sends no traffic to them. The client pod `shuttle` must reach the application in four ways.

1. Repair the Service `probe` so that it selects the `probe` pods and `shuttle` gets HTTP 200 from `http://probe:9898/healthz`.
2. Create a NodePort Service `probe-node` that selects the `probe` pods, uses port 9898 with target port 9898 and node port 30080.
3. Create a headless Service `probe-direct` that selects the `probe` pods on port 9898.
4. Create an ExternalName Service `probe-alias` that points to the full DNS name of the Service `probe`, so that `shuttle` gets HTTP 200 from `http://probe-alias:9898/healthz`.

Do not change the Deployment `probe` or the labels of its pods.
