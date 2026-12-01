# Reach A Backend In Another Namespace

The pod `legacy-backend` in namespace `outpost-084-010-01-02` serves HTTP on port 9898 and has no Service. The client pod `shuttle` in `starfleet-084-010-01-02` must reach it through a Service in its own namespace, and the team needs a short report about the Services.

1. Create a Service `legacy` in `starfleet-084-010-01-02` without a selector, with one TCP port 9898 named `http`.
2. Create an EndpointSlice for `legacy`, managed by `staff`, that points to the pod address of `legacy-backend` on port 9898. `shuttle` must get HTTP 200 from `http://legacy:9898/healthz`.
3. Create the ConfigMap `service-report` in `starfleet-084-010-01-02` with the key `legacy-cluster-ip`, the cluster IP of `legacy`, and the key `probe-endpoints`, the number of ready endpoint addresses of the Service `probe`, both read from the live cluster.

Do not change the Deployment `probe`, the Service `probe`, the pod `shuttle` or the pod `legacy-backend`.
