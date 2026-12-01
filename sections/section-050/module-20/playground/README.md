# Graceful Termination And Disruption (Playground)

- **Slug:** ats-084-playground-050-02
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin, the `probe` Deployment with two replicas and a readiness probe, the Service `probe`, the `shuttle` Pod and the `drifter` Pod.

## Run it

```sh
astrona run -c sections/section-050/module-20/playground
astrona destroy ats-084-playground-050-02
```
