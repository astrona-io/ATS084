# Switch kube-proxy To nftables Mode

The cluster runs kube-proxy in iptables mode. The platform team wants every node to use the nftables mode, and the `probe` pods in `starfleet-084-020-01-01` must be reachable on a node port.

1. Change the kube-proxy configuration in the ConfigMap `kube-proxy` in `kube-system` so that its `mode` is `nftables`.
2. Make both kube-proxy pods run in nftables mode, so that each one programs the cluster IP of the Service `probe` in its nftables table `ip kube-proxy`.
3. Create a NodePort Service `probe-node` in `starfleet-084-020-01-01` that selects the `probe` pods, listens on port 9898, forwards to container port 9898 and uses node port 30090. `shuttle` must reach it at `http://<worker node address>:30090/healthz`.

Do not delete or replace the DaemonSet `kube-proxy`, and do not change the Deployment `probe` or the Service `probe`.
