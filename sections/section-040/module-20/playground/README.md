# Debug Containers And Node Tools (Playground)

- **Slug:** ats-084-playground-040-02
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin, the `probe` Deployment with one replica, the Services `probe` and `probe-edge` (type LoadBalancer with externalTrafficPolicy Local), the `shuttle` Pod and the `drifter` Pod.

## Run it

```sh
astrona run -c sections/section-040/module-20/playground
astrona destroy ats-084-playground-040-02
```
