---
estimated_duration: 60m
---

# Lab: Gateway API Capstone

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-060/capstone/labs/lab-01
astrona submit -c sections/section-060/capstone/labs/lab-01
astrona destroy ats-084-lab-060-cap
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-listener-allows-routes.sh` | The listener http allows routes from all namespaces |
| `validate-grant-created.sh` | The ReferenceGrant allow-outpost lets HTTPRoutes of outpost use Services |
| `validate-weights.sh` | The backends use port 9898 with the weights 90 and 10 |
| `validate-legacy-redirect.sh` | A request for /legacy returns 301 |
| `validate-route-attached.sh` | The route is accepted and its references are resolved |
| `validate-traffic.sh` | A request for catalog.lab.test returns 200 |
| `validate-report.sh` | The report holds the live Accepted and ResolvedRefs status |
