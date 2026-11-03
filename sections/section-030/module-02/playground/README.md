# The Corefile And Pod DNS (Playground)

- **Slug:** ats-084-playground-030-02
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin and CoreDNS, the `probe` Deployment with two replicas, the Service `probe`, the `shuttle` Pod and the `drifter` Pod.

## Run it

```sh
astrona run -c sections/section-030/module-02/playground
astrona destroy ats-084-playground-030-02
```
