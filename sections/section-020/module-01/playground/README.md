# kube-proxy In nftables Mode (Playground)

- **Slug:** ats-084-playground-020-01
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin and kube-proxy in nftables mode, the `probe` Deployment with two replicas, the Service `probe`, the `shuttle` Pod and the `drifter` Pod.

## Run it

```sh
astrona run -c sections/section-020/module-01/playground
astrona destroy ats-084-playground-020-01
```
