---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Service Types, Selectors And EndpointSlices

Pods are temporary. A Pod gets a new IP address every time it is created, and a Deployment replaces Pods during every rollout. A client cannot follow those addresses. A Kubernetes Service solves this by giving a set of Pods one stable name and one stable address. This module explains the Service types, what the control plane creates for a Service, and how the Pods behind it are chosen.

Keep one sentence in mind: **a Service is an object that stores a stable address and a selector, and the EndpointSlices that the control plane builds from the selector list the real Pod addresses.** You will create Services of several types, read their EndpointSlices and see why a wrong selector gives a Service with no backends.

The module has two parts. The first part describes the Service types and the virtual IP address of a ClusterIP Service. The second part explains how the selector, the EndpointSlice controller and the endpoint conditions decide which Pods receive traffic.

## Learning objectives

After this module you can:

- Name the Service types ClusterIP, NodePort, LoadBalancer, ExternalName and headless, and say what each one creates.
- Explain why a ClusterIP is a virtual address and which component turns it into a Pod address.
- Explain how a selector produces EndpointSlices.
- Create a Service without a selector and attach endpoints by hand.
- Read a Service and its EndpointSlices to find the Pods that receive traffic.

## Before you start

You need Kubernetes basics: Pods, Deployments, labels and the commands `kubectl get`, `kubectl describe` and `kubectl apply`.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin and kube-proxy. A label is a key and value pair on an object, and a selector is a query that matches labels.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) | A small HTTP server on port 9898 with the label `app: probe` |
| `starfleet` | Service `probe` | A ClusterIP Service that selects `app: probe` |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

`kubectl` already points at the playground cluster. Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
