# Ports And Traffic Policies (Playground)

- **Slug:** ats-084-playground-010-02
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin and kube-proxy, zone labels `zone-a` (control plane) and `zone-b` (worker), the `probe` Deployment with named ports `http` (9898) and `metrics` (9797), the Service `probe`, the `shuttle` pod and the `drifter` pod.

## Run it

```sh
astrona run -c sections/section-010/module-20/playground
astrona destroy ats-084-playground-010-02
```
