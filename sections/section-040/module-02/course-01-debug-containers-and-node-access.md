---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Debug Containers And Node Access

Minimal application images contain no shell and no network tools, and that is good for production and bad for debugging. Kubernetes lets you bring the tools to the Pod instead of putting them in the image. This part explains the two ways: an ephemeral container in the Pod and a debug Pod on the node.

## Why the namespace matters

A Pod has one network namespace that all its containers share. The namespace holds the interface, the address, the routes and the sockets. A tool that runs in a container of the Pod sees the Pod as the application sees it. A tool that runs on the node sees the node namespace and can also see the Pod side of the traffic from outside.

This means a debug tool must run in the right namespace. A `curl` from your laptop shows what your laptop sees. A `curl` from an ephemeral container in the failing Pod shows what the Pod sees.

## Ephemeral containers

An ephemeral container is added to a Pod through a separate API field, `spec.ephemeralContainers`. The kubelet starts it in the existing Pod without a restart of the other containers. The command `kubectl debug` creates it:

`kubectl debug -n starfleet POD --image=busybox:1.36.1 --target=probe -c inspector -- sleep 3600`

The options mean:

- `--image` selects the image with the tools. The image can be any image, such as a small one with a shell or a larger one that holds `tcpdump` and `dig`.
- `--target` joins the process namespace of the named container, so you can see its processes. Network sharing does not need it.
- `-c` names the new container, so you can use it with `kubectl exec -c`.
- The command after `--` keeps the container running.

After the container is running, use `kubectl exec -n starfleet POD -c inspector -- COMMAND` for each check. Add `-it` and use `sh` for an interactive shell.

Ephemeral containers have limits. They cannot have ports, probes or resource guarantees, and they cannot be removed from the Pod. The Pod keeps the container until the Pod is deleted. A new Pod that replaces the old one does not have it. Some clusters restrict who may use the `ephemeralcontainers` subresource, so you need that permission in RBAC.

## Debugging with a copy

If you must not touch the running Pod, `kubectl debug` can create a copy with a changed command or image: `kubectl debug POD --copy-to=POD-debug --container=probe --image=...`. The copy has a new name and no labels of the original Service, unless you add the option `--keep-labels`, so the Service does not route to it. A copy is a good fit when the original crashes and you need to change its command.

## Debugging a node

A node problem needs a view of the node. The command `kubectl debug node/NAME -it --image=IMAGE` creates a Pod on that node. The Pod uses the host network and the host process namespace, and it mounts the file system of the node at `/host`. The tools see node interfaces, routes and sockets. You can read files under `/host`, such as kubelet logs, and you can use `chroot /host` to run the node binaries.

A debug Pod on a node is privileged access. Delete the Pod when you are done: `kubectl delete pod node-debugger-NAME-xxxxx`. In a kind cluster, a node is a container, so you can also use `docker exec` into the container of the node from your machine, as the node container name is `astro-<env>-worker` in these labs.

## Capabilities and profiles

Reading sockets and calling Services needs no extra rights. Capturing packets with `tcpdump` needs the Linux capabilities `NET_ADMIN` and `NET_RAW`. The option `--profile` of `kubectl debug` selects a set of settings for the debug container. The profile `general` is the default, the profile `netadmin` adds the two network capabilities, and the profile `sysadmin` runs privileged. Use the smallest profile that works, and note that a Pod security policy of the namespace can reject a profile that needs more rights.

## Permissions

Adding an ephemeral container is an update of the `ephemeralcontainers` subresource of a Pod. Creating a node debug Pod needs permission to create Pods with host access in some namespace. A user with read-only access cannot debug, so a team should decide in advance who gets this access and where.

## What to record

Write down the command, the Pod, the node and the time for each check. Network faults often depend on timing and node, and a record lets a colleague repeat the check. Keep the output of the failing call together with the output of a working call from a different client or node, because the difference is the evidence.

## When not to debug in place

Do not attach a tool to a Pod that is under load and cannot tolerate extra processes, such as a Pod that sits close to its memory limit. A debug container uses memory and processor time from the node, and it counts against the node, not against the limits of the Pod. For a fragile Pod, use a copy or run the tools from a separate client Pod in the same namespace and node.

## Which tool in which place

| Question | Where to run it | Tool |
| --- | --- | --- |
| Does the Pod see the Service? | Ephemeral container in the client Pod | `curl`, `nslookup` |
| What does the Pod listen on? | Ephemeral container in the server Pod | `netstat`, `ss` |
| Do packets leave the node? | Debug Pod on the node | `tcpdump` |
| Which rules apply? | Debug Pod on the node | `iptables-save`, `nft list ruleset` |

## Try it

In the playground, add an ephemeral container to the `probe` Pod and read what it listens on:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl debug -n starfleet $POD --image=busybox:1.36.1 --target=probe -c inspector -- sleep 3600
kubectl -n starfleet wait --for=jsonpath='{.status.ephemeralContainerStatuses[0].state.running}' pod/$POD --timeout=60s
kubectl -n starfleet exec $POD -c inspector -- netstat -tln
kubectl -n starfleet exec $POD -c inspector -- hostname -i
```

The `netstat` output lists the listening sockets of the Pod, and the last command prints the Pod address. Compare the address with `kubectl get pod -o wide`.

## Common pitfalls

> [!WARNING]
> A debug container on a node has broad access to the node. Use it only on test clusters or with approval, and delete it afterwards.

- An ephemeral container cannot be removed, and it does not survive a Pod replacement.
- Without `--target` you see the processes of the debug container only.
- A debug image is pulled from a registry, so an offline cluster needs the image loaded first.
- A copy of a Pod is a new Pod, so a fault that depends on the original node or timing may not appear.
