# Overview: The Gateway API Resource Model (Playground)

This is a playground, not a lab. It starts a fresh two-node kind cluster (Kubernetes v1.35.0), creates the example workloads, and waits. There is no task, no `astrona submit` and no pass or fail.

Connect to it first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-060-01)"
```

## What is in the cluster

| Namespace | Object | What it is |
| --- | --- | --- |
| `envoy-gateway-system` | Deployment `envoy-gateway` | The Envoy Gateway controller |
| none | GatewayClass `eg` | Names the Envoy Gateway controller |
| `starfleet` | Gateway `edge` | One HTTP listener on port 80 |
| `starfleet` | HTTPRoute `web` | Sends `web.lab.test` to the Service `web-blue` |
| `starfleet` | Deployments and Services `web-blue` and `web-green` | Two copies of a small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |


## Practice tasks

- Read the `controllerName` of the GatewayClass `eg`.
- Read the conditions of the Gateway `edge` and of the HTTPRoute `web`.
- List the proxy Deployment and Service that Envoy Gateway created for `edge`.
- Request `web.lab.test` from `shuttle` through the proxy Service.
