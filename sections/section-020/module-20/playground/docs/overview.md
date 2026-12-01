---
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Playground Guide: Cilium Without kube-proxy

Work in a shell on your own computer. `kubectl`, the Kubernetes command-line tool, normally already points at the playground cluster after the playground starts. A kubeconfig is the file that tells `kubectl` which cluster to use and which credentials to send. To be sure that you work on the playground and not on another cluster, select the playground's kubeconfig and check the context:

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-playground-020-02)"
test "$(kubectl config current-context)" = "kind-astro-ats-084-playground-020-02" || exit 1
```

The `test` line stops the shell when the context belongs to another cluster. Keep this shell open while you work through the pages of the module. This is a playground, not a lab: there is no task, no `astrona submit` and no pass or fail.

## Look at the starting state

The playground is a `kind` cluster with one control-plane node and one worker, Kubernetes v1.37.0, no default network plugin and no kube-proxy. Cilium 1.21.0-pre.4 is the network plugin and runs with `kubeProxyReplacement: true`, Hubble Relay and Hubble UI. The `starfleet` namespace runs the `probe` pods behind the `probe` Service on port 9898 and the `shuttle` client pod. The `outpost` namespace runs the `drifter` client pod:

```sh
kubectl -n kube-system get daemonset
kubectl -n starfleet get deployment,service,pod -o wide
kubectl -n outpost get pod drifter
```

The DaemonSet list holds `cilium` and no `kube-proxy`.

## Check the replacement

Read the status of an agent, then the Services it knows and the kernel maps it wrote:

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg status --verbose
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg service list
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg bpf lb list
```

Find the `KubeProxyReplacement:` line and the Socket LB line in the status. Find the cluster IP of `probe` in the service list, and compare its backends with the endpoint addresses of the EndpointSlice:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}'
```

## Serve a node port

The Service below exposes the `probe` pods on node port 30080. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30080
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

Read the InternalIP addresses of both nodes and call the node port from `shuttle` on each one, with `<NODE_IP>` replaced by an address. Then find the frontends in the service list:

```sh
kubectl get nodes -o wide
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://<NODE_IP>:30080/healthz
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg service list | grep 30080
```

Change the Service to `externalTrafficPolicy: Local` in the file, apply it again, and compare the answers from the two node addresses. The `probe` pods run on the worker only.

## Watch the flows

The Hubble server runs inside each agent, and the agent container has the `hubble` tool. Send a request from `drifter` in `outpost`, then read the last flows of the `starfleet` namespace:

```sh
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:9898/healthz
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- hubble observe --namespace starfleet --last 20
```

The command reads the flows of one node. If you see no flow for your request, list the agent pods with `kubectl -n kube-system get pods -l k8s-app=cilium -o wide` and run `hubble observe` in the agent on the worker node.

For the flows of both nodes in a browser, open the **Hubble UI** tab and pick the `starfleet` namespace. Send the request from `drifter` again; the service map shows the call from `outpost` to `probe`, and the flow list below it shows each flow with its verdict.

## Look for kube-proxy rules

The nodes are containers. Count the `KUBE-SVC` chains on the worker; the command uses `podman`, and with Docker you write `docker` instead:

```sh
podman exec astro-ats-084-playground-020-02-worker sh -c 'iptables-save 2>/dev/null | grep -c KUBE-SVC'
```

The count is `0`, because the cluster never ran kube-proxy.

## Common pitfalls

> [!WARNING]
> Run `podman exec` or `docker exec` only against the node containers whose names start with `astro-ats-084-playground-020-02`. Other containers belong to other clusters.
>
> `daemonset/cilium` picks one agent pod. `cilium-dbg` and `hubble observe` show the view of that node only, so name the agent pod when you need a specific node.
