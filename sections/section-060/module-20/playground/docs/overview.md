---
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Routing With HTTPRoute Playground

This playground is a private `kind` cluster with Kubernetes v1.37, one control plane node and one worker node. Envoy Gateway 1.10.0 runs as the Gateway API controller. It is a place to practise: there is no task, no grading and no `astrona submit`.

Use a host shell with the private kubeconfig. A kubeconfig is the file that tells `kubectl` which cluster to use and with which credentials. The second command stops if `kubectl` points at another cluster.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-060-02)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-060-02" || exit 1
```

The cluster already runs these objects:

| Namespace | Object | What it is |
| --- | --- | --- |
| `envoy-gateway-system` | Deployment `envoy-gateway` | The Envoy Gateway controller |
| none (cluster-wide) | GatewayClass `eg` | Names the Envoy Gateway controller |
| `starfleet` | Gateway `edge` | One HTTP listener `http` on port 80 |
| `starfleet` | HTTPRoute `web` | Sends requests for `web.lab.test` to the Service `web-blue` |
| `starfleet` | Deployments and Services `web-blue` and `web-green` | Two copies of a small HTTP server (podinfo) on port 9898; their answers contain `blue-backend` and `green-backend` |
| `starfleet` | Service `web-grpc` | Port 9999, the gRPC port of the `web-blue` pods |
| `starfleet` | Pod `shuttle` | A client pod with `curl` |

The proxy Service of the Gateway has the type `ClusterIP`, so it has no address outside the cluster. Send test requests from the `shuttle` pod to that Service, and set the Host header that the route expects. The Service name starts with `envoy-starfleet-edge-`. This command stores it in a variable:

```sh
PROXY_SERVICE=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
```

The answer comes from podinfo in the `web-blue` pod, and its message is `blue-backend`.

You can practise these tasks on your own:

- Add a rule with a header match for `x-env: canary` that sends to `web-green`, and send a request with and without that header.
- Add a redirect rule for the path prefix `/old`, and read the status code and the `Location` header of the answer.
- Split the default rule between `web-blue` and `web-green` by weight, and count the answers of twenty requests.
- Point a rule at a Service that does not exist, read `status.parents` of the route, and send a request to see the status code.
- Create a GRPCRoute for the hostname `grpc.lab.test` that sends the method `Echo` of the service `echo.EchoService` to `web-grpc` on port 9999, and read its conditions.

Save each object you write to a file and apply it with `kubectl apply -f`, then read its conditions before you send traffic.
