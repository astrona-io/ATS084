# Endpoint Availability Capstone

In namespace `starfleet-084-050-cap`, the pods of the Deployment `api` (three replicas, container `api`, podinfo on TCP port 9898) restart again and again, and the Service `api` cannot serve clients reliably.

1. Fix the probes: the liveness probe must be HTTP GET `/healthz` on port 9898 and a new readiness probe must be HTTP GET `/readyz` on port 9898, both with `periodSeconds: 5`.
2. Add the readiness gate `starfleet.io/lb-registered` to the pod template. No controller sets this condition, so set it to `True` on every `api` pod yourself.
3. In the pod template, set `terminationGracePeriodSeconds: 40` and give the container `api` a `preStop` hook that uses the `sleep` action for 5 seconds.
4. Create a PodDisruptionBudget `api-pdb` for the pods labelled `app: api` with `maxUnavailable: 1` and `unhealthyPodEvictionPolicy: AlwaysAllow`.
5. Roll the change out so that three `api` pods with the readiness gate are ready endpoints of the Service `api` and `shuttle` gets HTTP 200 from `http://api:9898/readyz`.

Do not change the Service `api`, the replica count or the image.
