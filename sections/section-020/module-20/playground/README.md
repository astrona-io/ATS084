# Cilium Without kube-proxy (Playground)

- **Slug:** ats-084-playground-020-02
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with no kube-proxy and Cilium 1.20.5 with kube-proxy replacement, plus the `probe` Service, the `shuttle` Pod and the `drifter` Pod.

## Run it

```sh
astrona run -c sections/section-020/module-20/playground
astrona destroy ats-084-playground-020-02
```
