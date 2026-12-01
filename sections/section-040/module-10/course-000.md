# A Method For Service Faults

A failed call to a Service has many possible causes: the name, the Service object, the endpoints, the pods, the port, the protocol or the path between nodes. If you check them in a random order, you waste time and often fix the wrong thing. This module gives one order of checks that moves from the cheapest and most common cause to the rarest.

Keep one sentence in mind: a Service works only when the name resolves, the Service selects ready pods, the ports and the protocol line up, and a packet can travel from the client to the pod.

## What you will learn

After this module, you can:

- start from the exact error the client reports and say which stage it points to;
- check a Service in a fixed order and stop at the first stage that fails;
- read an EndpointSlice and its `ready`, `serving` and `terminating` conditions;
- test a Service name from a pod with the full name, the short name and the DNS Service address;
- match a symptom to a selector, target port, named port, readiness, protocol, listen address or namespace fault;
- repair the fault in the object that is wrong and prove the repair with the call that failed.

## How the module is laid out

You start with **The Order Of Checks**, which turns the stages of a Service call into a checklist and explains what a refused connection, a timeout and a name error mean. **Reading EndpointSlices And DNS** then looks closely at the two pieces of evidence that answer most questions: the EndpointSlice of the Service and the DNS answer a pod gets. **Common Service Faults** closes the module with the faults that occur most often, each with the symptom it causes and its repair.

A lab follows the last part, so you can practise finding and fixing faults right away.

## Before you start

You should know the Kubernetes basics: pods, Deployments, labels, selectors and Services. You should be able to use `kubectl get`, `kubectl describe`, `kubectl apply` and `kubectl exec`. A readiness probe is a check that the kubelet runs in a container to decide whether the pod may receive Service traffic.

## Your playground

Your playground is a two-node kind cluster that runs Kubernetes v1.37 with the default network plugin and kube-proxy in iptables mode. It starts with a working Service that you can break and repair as you read:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | podinfo, a small HTTP server on TCP port 9898 |
| `starfleet` | `probe` Service | Port 9898, sends traffic to port 9898 of the `probe` pods |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
