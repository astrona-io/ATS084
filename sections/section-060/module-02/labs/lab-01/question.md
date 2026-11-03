---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Route By Header And Redirect A Path

Solve this question on: `terminal`

The HTTPRoute `web` in `starfleet` sends every request for `web.lab.test` to the Service `web-blue`. Extend it with two rules.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-060-02-01)"
```

1. Send requests that have the header `x-env: canary` to the Service `web-green` on port 9898.
2. Redirect requests for the path prefix `/old` with the status code 301 to the path `/`. Use the `RequestRedirect` filter and no backend.
3. Keep a last rule without matches that sends all other requests to `web-blue`.
4. Create the ConfigMap `route-report` in `starfleet` with the keys `accepted` (the live `Accepted` status of the route) and `rules` (the number of rules in the route).

Requests through the proxy Service must behave as follows: no header returns the body of `web-blue`, the header `x-env: canary` returns the body of `web-green`, and `/old` returns 301.
