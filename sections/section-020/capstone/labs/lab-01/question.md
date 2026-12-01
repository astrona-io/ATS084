# Repair A Service And Expose It On A Cilium Cluster

The cluster runs without kube-proxy, and Cilium serves every Service. In `starfleet-084-020-cap` the Service `probe` has no endpoints, the team needs a node port that keeps client addresses, and a record of the datapath.

1. Repair the Service `probe`: it must select the `probe` pods, expose port 80 and forward to the container port named `http`, so that `shuttle` gets 200 from `http://probe.starfleet-084-020-cap/healthz`.
2. Create a NodePort Service `probe-node` in `starfleet-084-020-cap` that selects the `probe` pods, uses port 80 forwarded to `http`, uses node port 30082 and sends outside traffic only to endpoints on the node that receives it.
3. Create the ConfigMap `datapath-report` in `starfleet-084-020-cap` with the keys `kube-proxy-pods` (the number of pods with the label `k8s-app=kube-proxy` in `kube-system`) and `cilium-agents-ready` (the ready pods of the DaemonSet `cilium`).
4. Add the keys `probe-cluster-ip` (the cluster IP of `probe`) and `probe-endpoints` (the number of ready endpoint addresses of `probe`) to `datapath-report`.

Do not install kube-proxy, do not change the Cilium installation or the Deployment `probe`.
