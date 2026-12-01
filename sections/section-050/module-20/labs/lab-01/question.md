# Make A Deployment Safe To Disrupt

In namespace `starfleet-084-050-02-01`, clients of the Service `web` see failed requests during every rollout and node drain of the Deployment `web` (three replicas, container `web`).

1. Change the Deployment `web` to a rolling update with `maxUnavailable: 0` and `maxSurge: 1`, and set `minReadySeconds: 5`.
2. In the pod template, set `terminationGracePeriodSeconds: 45` and give the container `web` a `preStop` hook that uses the `sleep` action for 5 seconds.
3. Create a PodDisruptionBudget `web-pdb` for the pods labelled `app: web` with `minAvailable: 2` and `unhealthyPodEvictionPolicy: AlwaysAllow`.
4. Roll the change out so that three `web` pods with the new settings are ready and `shuttle` gets HTTP 200 from `http://web:9898/readyz`.

Do not change the Service `web`, the readiness probe, the replica count or the image.
