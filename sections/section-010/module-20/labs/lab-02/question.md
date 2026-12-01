# Keep Service Traffic Close To The Client

In namespace `starfleet-084-010-02-02`, the Deployment `probe` runs two pods labelled `app: probe` with the container port named `http` (9898). The nodes carry zone labels. The Service `probe` still uses the older topology-mode annotation; move it to `trafficDistribution` and add two more Services for the client pod `shuttle`.

1. Make the Service `probe` prefer endpoints in the client's zone with `trafficDistribution` (use the current value name, not the older alias `PreferClose`), and remove the annotation `service.kubernetes.io/topology-mode`. `shuttle` must still get HTTP 200 from `http://probe:9898/healthz`.
2. Make sure the EndpointSlices of `probe` carry a zone hint for each endpoint.
3. Create a Service `probe-nearby` that selects the `probe` pods on port 9898 (target port `http`) and prefers endpoints on the client's own node.
4. Create a Service `probe-local` that selects the `probe` pods on port 9898 (target port `http`) and sends traffic from pods only to endpoints on the client's own node, with no fallback.

Do not change the Deployment `probe`, the pod `shuttle` or the node labels.
