---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Packet And Node-Level Tools

Some faults cannot be found with `kubectl get`. A connection that stops half way, a route that is missing on one node or a rule that drops packets only shows up when you look at the traffic itself. This module explains how to get a shell with network tools next to a running Pod or on a node, and what to read there.

Keep one sentence in mind: **choose the tool for the layer you suspect, and run it where the traffic actually passes.**

The module has two parts. The first part covers ephemeral debug containers and node debugging. The second part covers the commands that read listeners, connections, routes and rules.

## Learning objectives

After this module you can:

- Attach an ephemeral container to a running Pod and share its network namespace.
- Start a debug Pod on a node and read the node file system.
- Read listeners, connections, routes and DNS answers from a debug shell.
- Explain why tools run in the namespace of the Pod and not in the image of the application.

## Before you start

You need to know an order of checks for a Service fault. An ephemeral container is a temporary container that you add to a running Pod. It shares the Pod network namespace, and it is not restarted and cannot be removed.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (1 replica) and Service `probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
