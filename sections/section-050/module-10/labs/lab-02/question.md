# Gate Pod Readiness On An External Condition

In namespace `starfleet-084-050-01-02`, the pods of the Deployment `api` (three replicas, container `api`, podinfo on TCP port 9898) restart again and again, and a load balancer must confirm each pod before the Service `api` sends traffic to it.

1. Fix the probes: the liveness probe must be HTTP GET `/healthz` on port 9898 and a new readiness probe must be HTTP GET `/readyz` on port 9898, both with `periodSeconds: 5`.
2. Add the readiness gate `starfleet.io/lb-registered` to the pod template. No controller sets this condition, so set it to `True` on every `api` pod yourself.
3. Roll the change out so that three `api` pods with the readiness gate are ready endpoints of the Service `api` and `shuttle` gets HTTP 200 from `http://api:9898/readyz`.

Do not change the Service `api`, the replica count or the image.
