---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Summary

When `kubectl get` is not enough, bring the tools to the traffic. An ephemeral container joins the network namespace of a running Pod, and a node debug Pod mounts the node file system and uses the host network. Both start from any image that has the tools you need.

## What you learned

A tool shows only the namespace where it runs, so run it in the client Pod, in the server Pod or on the node, depending on the layer that you suspect. Name tools show resolution problems, `curl -v` and `nc` separate name faults from connection faults, `netstat` and `ss` show listeners and the loopback trap, `ip route` shows missing routes, and `tcpdump` shows where a packet is lost. On a node, the kube-proxy rules and the connection tracking table show how the Service address is translated.

Debug access is privileged: it needs permission for the ephemeral container subresource or for host access, and a debug container on a node should be removed after use.

- Ephemeral containers cannot be removed from a Pod.
- A listener on `127.0.0.1` explains a refused connection from other Pods.
- `nslookup` and `dig` treat the search list differently.
- Always record the command, the Pod and the node of each check.

<!-- astrona:playground:destroy -->
