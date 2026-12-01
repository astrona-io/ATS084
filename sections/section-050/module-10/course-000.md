# Probes And Endpoint Readiness

A Service sends new connections only to endpoints that are ready. The kubelet decides whether a pod is ready by running probes that you define, and a wrong probe does damage in two directions: it sends traffic to a pod that cannot answer, or it takes a healthy pod out of the Service and restarts it.

Keep one sentence in mind while you read: **a liveness probe decides whether a container is restarted, a readiness probe decides whether a pod receives traffic, and a startup probe holds back the other two while the application starts.**

## What you will learn

After this module, you can:

- state what the kubelet does when each of the three probes fails;
- choose between the HTTP, TCP, command and gRPC probe mechanisms and set their timing fields;
- compute how long a failure takes to act on traffic;
- read the `ready`, `serving` and `terminating` conditions of an endpoint;
- add a readiness gate to a pod and set its condition;
- publish the addresses of pods that are not ready through a headless Service.

## How the module is laid out

You start with **Startup, Liveness And Readiness Probes**, which explains what each probe does and how to time it. **Readiness And The Endpoint List** follows one readiness result from the kubelet into the EndpointSlices and the node rules. **Readiness Gates And Not-Ready Addresses** shows two settings that change who counts as ready: a gate that an outside controller must open, and a Service that publishes every pod. A graded lab follows the last part.

## Before you start

You should know what a Deployment, a Service and an EndpointSlice are, and be able to use `kubectl get`, `kubectl apply` and `kubectl exec`. A probe is a check that the kubelet runs against a container at a fixed interval.

## Your playground

Your playground is a two-node `kind` cluster that runs Kubernetes v1.37 with the default network plugin. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | podinfo, a small HTTP server on port 9898, with a readiness probe on `/readyz` |
| `starfleet` | `probe` Service | Port 9898, forwards to port 9898 of the `probe` pods |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
