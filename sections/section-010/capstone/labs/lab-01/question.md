# Repair And Extend The Probe Services

In namespace `starfleet-084-010-cap`, the Deployment `probe` runs two pods labelled `app: probe` with the container ports `http` (9898) and `metrics` (9797), and the client pod `shuttle` sends requests to them. The pod `legacy-backend` runs in namespace `outpost-084-010-cap` and has no Service. The Service `probe` gets no traffic to its pods.

1. Repair the Service `probe`: it must select the `probe` pods and forward port 80, named `http`, to the container port named `http`. `shuttle` must get HTTP 200 from `http://probe:80/healthz`.
2. Create a Service `legacy` in `starfleet-084-010-cap` without a selector on port 9898, and an EndpointSlice for it, managed by `staff`, that points to the pod address of `legacy-backend`. `shuttle` must get HTTP 200 from `http://legacy:9898/healthz`.
3. Create a NodePort Service `probe-node` that selects the `probe` pods, forwards port 80 to the container port named `http` on node port 30080, and sends external traffic only to endpoints on the node that received it.
4. Create the ConfigMap `service-report` in `starfleet-084-010-cap` with the key `probe-cluster-ip`, the cluster IP of `probe`, and the key `probe-endpoints`, the number of ready endpoint addresses of `probe`, both read from the live cluster.

Do not change the Deployment `probe`, the pod `shuttle` or the pod `legacy-backend`.
