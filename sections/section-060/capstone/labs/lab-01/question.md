---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Gateway API Capstone

Solve this question on: `terminal`

The HTTPRoute `catalog` in the namespace `outpost` should publish the Services `catalog-stable` and `catalog-canary` of the namespace `starfleet` through the Gateway `edge`. The route does not carry traffic. Repair it.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-060-cap)"
```

1. Make the listener `http` of the Gateway `edge` accept routes from all namespaces.
2. Create the ReferenceGrant `allow-outpost` in `starfleet` that lets HTTPRoutes of `outpost` refer to Services.
3. Fix the backend port. The Services listen on port 9898.
4. Split the traffic: `catalog-stable` gets the weight 90 and `catalog-canary` gets the weight 10.
5. Add a rule that redirects the path prefix `/legacy` to `/` with the status code 301.
6. Create the ConfigMap `gateway-report` in `starfleet` with the keys `route-accepted` and `refs-resolved`, which hold the live `Accepted` and `ResolvedRefs` status of the route.

After the repair, a request from `shuttle` through the proxy Service of `edge` with the Host header `catalog.lab.test` must return 200.
