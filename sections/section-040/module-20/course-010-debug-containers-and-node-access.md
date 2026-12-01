# Debug Containers And Node Access

Production images are often small on purpose. Many have no shell, no `curl` and no network tools, which is good for security and bad for troubleshooting. Rebuilding the image to add tools changes the thing you want to look at. Kubernetes solves this with `kubectl debug`: it brings a container with the tools to the running pod, or a pod with the tools to the node.

## Where a tool runs decides what it sees

A Linux network namespace is the kernel's private copy of the network stack: interfaces, addresses, routes, sockets and packet rules. All containers of a pod share one network namespace. Each node has its own namespace too, the host network namespace, where kube-proxy writes the Service rules and where the traffic between pods and nodes is routed.

A tool shows only the namespace it runs in. `ss` inside a pod lists that pod's sockets; on the node, it lists the node's sockets and none of the pod's. So the first question is always where the tool must run.

![Diagram: where each debug tool runs, in the client pod, in the server pod or on the node](images/where-tools-run.svg)

A request from the client pod is best tested inside the client pod. The sockets of the server are best read inside the server pod. The rules and routes that move the packet between them live on the node.

## Add an ephemeral container to a pod

An ephemeral container is a container you add to a running pod for troubleshooting. `kubectl debug` adds it through the `ephemeralcontainers` subresource of the pod, and the kubelet starts it without restarting the other containers. It shares the network namespace of the pod, so it sees the same interface, address and sockets as the application.

Add one to the playground `probe` pod:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet debug "$POD" --image=busybox:1.36.1 --target=probe -c inspector -- sleep 3600
```

Each option has one job. `--image` picks the image with the tools; any image works. `--target=probe` makes the new container share the process namespace of the `probe` container, so it can see the application process; network sharing works without it. `-c inspector` names the container, so you can run commands in it later. The command after `--` keeps it running for an hour.

Check that the kubelet started it, then run commands in it:

```sh
kubectl -n starfleet get pod "$POD" -o jsonpath='{.status.ephemeralContainerStatuses[0].state}{"\n"}'
kubectl -n starfleet exec "$POD" -c inspector -- netstat -tln
kubectl -n starfleet exec "$POD" -c inspector -- hostname -i
```

The state shows `running` with a start time. `netstat -tln` lists the listening TCP sockets of the pod, among them port 9898 of podinfo, and `hostname -i` prints the pod IP from the pod's `/etc/hosts`. Compare it with the `IP` column of `kubectl get pods -o wide`. If the first `exec` says the container is not running yet, wait a few seconds and run it again.

An ephemeral container has limits. It cannot have ports, probes or resource requests and limits. It cannot be removed or restarted: it stays in the pod spec until the pod is deleted, and a new pod that replaces this one does not have it. Its memory and processor use count against the node, which matters for a pod that runs close to its memory limit.

## Debug a copy instead of the pod

Sometimes you must not touch the running pod, or the pod crashes before you can look at it. `kubectl debug --copy-to=<new name>` creates a copy of the pod, and can change its image or command at the same time. The copy is a new pod with a new name and a new IP address. It gets no labels unless you add `--keep-labels`, which works only together with `--copy-to`, so by default no Service sends traffic to it. Delete the copy when you are done.

## Open a shell on a node

Node faults, such as missing rules or routes, need a view of the node. `kubectl debug node/<node>` creates a pod on that node. The pod runs in the host network, host process and host IPC namespaces, and it mounts the root file system of the node at `/host`. Find the node of the `probe` pod and start a debug pod there:

```sh
NODE=$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.nodeName}')
kubectl -n starfleet debug "node/$NODE" --image=busybox:1.36.1 --profile=sysadmin -- sleep 600
DEBUGGER=$(kubectl -n starfleet get pods -o name | grep node-debugger)
kubectl -n starfleet wait --for=condition=Ready "$DEBUGGER" --timeout=120s
```

The pod is named `node-debugger-<node>-<random suffix>`. Run the node's own commands through `chroot /host`, which makes `/host` the root directory for that command. Read the routes of the node and its kube-proxy rules:

```sh
kubectl -n starfleet exec "$DEBUGGER" -- chroot /host ip route
kubectl -n starfleet exec "$DEBUGGER" -- chroot /host iptables-save -t nat
```

The first command lists one route per pod network and the default route of the node. The second prints the `nat` table with the chains kube-proxy writes for every Service.

## Profiles decide what the debug container may do

The `--profile` option sets the security settings of the debug container. The default is `general`. The others are `baseline`, `restricted`, `netadmin` and `sysadmin`:

- `general` is the default and suits most checks: reading sockets, sending requests, reading files under `/host`.
- `netadmin` adds the Linux capabilities `NET_ADMIN` and `NET_RAW`, which `tcpdump` and `conntrack` need.
- `sysadmin` runs the container privileged. A node debug pod is not privileged by default, so `chroot /host` and reading the node's packet rules need this profile.
- `baseline` and `restricted` fit namespaces that enforce the Pod Security Standards with those levels.

Use the smallest profile that does the job. A namespace that enforces the `baseline` or `restricted` Pod Security Standard rejects a node debug pod, because host namespaces are not allowed there.

## Permissions and clean-up

Adding an ephemeral container is an update of the `ephemeralcontainers` subresource, so a user needs that permission in RBAC (role-based access control). A node debug pod needs permission to create pods, and it gives full access to the node with `sysadmin`. A team should decide in advance who gets this access. In a kind cluster, each node is a container on your computer, so an administrator can also run node commands with the container engine itself; the lab graders of this course do so.

Delete a node debug pod as soon as you are done:

```sh
kubectl -n starfleet delete "$DEBUGGER"
```

You can now put tools next to an application that has none, and open a shell on a node. The question still open is what to read with those tools, which output answers which question.

## Common pitfalls

> [!WARNING]
> An ephemeral container cannot be removed, so do not add one with a long-running heavy tool to a pod under memory pressure. Without `--target` you do not see the application process. A node debug pod is not privileged unless you choose `--profile=sysadmin`, so `chroot /host` fails with the default profile. A copy made with `--copy-to` is a new pod with a new address and no labels. And always delete the node debug pod: it is a pod with full access to the node.
