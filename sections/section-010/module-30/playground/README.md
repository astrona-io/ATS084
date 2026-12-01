# ClusterIP Allocation And Dual-Stack Services (Playground)

- **Slug:** ats-084-playground-010-03
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Dual-stack two-node kind cluster (`networking.ipFamily: dual`) with the default network plugin and kube-proxy, the `probe` Deployment with two replicas, the single-stack Service `probe` and the `shuttle` Pod.

## Run it

```sh
astrona run -c sections/section-010/module-30/playground
astrona destroy ats-084-playground-010-03
```
