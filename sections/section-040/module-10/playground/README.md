# Service Fault Finding (Playground)

- **Slug:** ats-084-playground-040-01
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin, the `probe` Deployment with two replicas, the Service `probe`, the `shuttle` Pod and the `drifter` Pod.

## Run it

```sh
astrona run -c sections/section-040/module-10/playground
astrona destroy ats-084-playground-040-01
```
