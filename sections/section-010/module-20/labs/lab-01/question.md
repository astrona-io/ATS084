# Map Named Ports And Pin A Client

In namespace `starfleet-084-010-02-01`, the Service `probe` accepts connections on port 80, but the `probe` pods listen on the container ports named `http` (9898) and `metrics` (9797), so the client pod `shuttle` gets no answer.

1. Give the Service `probe` a port named `http`: port 80, forwarded to the container port named `http`, so that `shuttle` gets HTTP 200 from `http://probe:80/healthz`.
2. Add a port named `metrics` to the Service `probe`: port 9797, forwarded to the container port named `metrics`, so that `shuttle` gets HTTP 200 from `http://probe:9797/metrics`.
3. Make the Service `probe` keep each client IP address on one pod, with an affinity timeout of 600 seconds.
4. Create a NodePort Service `probe-node` that selects the `probe` pods, forwards port 80 to the container port named `http`, and keeps the client source address by sending external traffic only to pods on the receiving node.

Use the port names in `targetPort`, not the numbers. Do not change the Deployment `probe`.
