# Collect Evidence With A Debug Container

The platform team needs network evidence for the Service `probe` in namespace `starfleet-084-040-02-01`. Collect it from a debug container next to the single `probe` pod, without changing the pod's own container.

1. Add an ephemeral container named `inspector` with the image `busybox:1.36.1` to the `probe` pod. It must target the `probe` container and keep running.
2. Create the ConfigMap `evidence` in `starfleet-084-040-02-01` with the keys `pod-name`, `pod-ip` (the address you read inside the pod) and `node-name` (the node that runs the pod).
3. Add the key `listening-port` to `evidence`: the TCP port the application listens on, read from inside the pod.
4. Add the key `service-chain` to `evidence`: the name of the `KUBE-SVC-…` chain that kube-proxy on the node jumps to for the cluster IP and port of the Service `probe`.

Do not restart, replace or copy the `probe` pod, and do not change the Service `probe`.
