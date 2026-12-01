# Summary

When `kubectl get` shows healthy objects and a request still fails, bring the tools to the place where the traffic passes. A tool shows only the network namespace it runs in. Run client checks in the client pod, socket checks in the server pod, and rule, route and conntrack checks on the node.

`kubectl debug` brings the tools. An ephemeral container joins the network namespace of a running pod, and `--target` adds the process namespace of one container. It cannot be removed or restarted and stays until the pod is deleted. `--copy-to` makes a new pod with a new address and no labels. `kubectl debug node/<node>` starts a pod in the host network, process and IPC namespaces with the node's root file system at `/host`. The profile decides its rights: `general` by default, `netadmin` for `tcpdump` and `conntrack`, and `sysadmin` for a privileged container that can use `chroot /host`.

Each tool answers one question. `curl -v` shows which stage of a request failed, and `dig +search` applies the pod's search list. `ss -tln` shows what a pod listens on; a listener on `127.0.0.1` refuses every other pod. A socket stuck in `SYN-SENT` is a timeout seen from the client. `ip route get` shows the next hop. `tcpdump` in the client pod shows the cluster IP, and on the node it shows the pod IP after kube-proxy's DNAT rule.

In iptables mode, kube-proxy writes a rule in `KUBE-SERVICES` for each cluster IP and port, a `KUBE-SVC-<hash>` chain that picks an endpoint, and a `KUBE-SEP-<hash>` chain per endpoint with the DNAT rule. A Service without ready endpoints gets a `REJECT` rule instead, which is why it refuses at once. conntrack keeps the rewrite of every connection, so later packets skip the rules. Hairpin traffic needs a network that lets a packet return on its own interface. With `internalTrafficPolicy: Local` or `externalTrafficPolicy: Local`, a node without a local endpoint drops the traffic, and the `healthCheckNodePort` answers 200 only on nodes with a local endpoint.

- Use the smallest debug profile that does the job, and delete node debug pods.
- Read the rules on the node of the failing client.
- Never flush iptables by hand; kube-proxy owns those chains.
- Record the command, the pod and the node of each check.

<!-- astrona:playground:destroy -->
