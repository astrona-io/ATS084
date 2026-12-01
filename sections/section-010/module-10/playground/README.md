# Service Types And EndpointSlices (Playground)

- **Slug:** ats-084-playground-010-01
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin and kube-proxy, the `probe` Deployment with two replicas, the Service `probe`, the `shuttle` pod and the `drifter` pod.

## Run it

```sh
astrona run -c sections/section-010/module-10/playground
astrona destroy ats-084-playground-010-01
```
