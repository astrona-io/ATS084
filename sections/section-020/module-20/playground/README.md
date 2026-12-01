# Cilium Without kube-proxy (Playground)

- **Slug:** ats-084-playground-020-02
- **Type:** Astrona playground. A clean environment with no task and no grading.

Two-node kind cluster with no kube-proxy and Cilium 1.21.0-pre.4 with kube-proxy replacement, Hubble Relay, Hubble UI, plus the `probe` Service, the `shuttle` Pod and the `drifter` Pod.

## Run it

```sh
astrona run -c sections/section-020/module-20/playground
astrona destroy ats-084-playground-020-02
```
