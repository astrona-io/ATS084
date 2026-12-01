# The Gateway API Resource Model (Playground)

- **Slug:** ats-084-playground-060-01
- **Type:** Astrona playground. A clean environment with no task and no grading. UNTESTED: static checks only.

Two-node kind cluster with the default network plugin and Envoy Gateway 1.10.0, the GatewayClass `eg`, the Gateway `edge`, the HTTPRoute `web`, two backends `web-blue` and `web-green`, and the `shuttle` client Pod.

## Run it

```sh
astrona run -c sections/section-060/module-10/playground
astrona destroy ats-084-playground-060-01
```
