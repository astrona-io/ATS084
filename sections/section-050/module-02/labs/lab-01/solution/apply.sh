#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch deployment web -p '{"spec":{"strategy":{"type":"RollingUpdate","rollingUpdate":{"maxUnavailable":0,"maxSurge":1}},"template":{"spec":{"terminationGracePeriodSeconds":45,"containers":[{"name":"web","lifecycle":{"preStop":{"exec":{"command":["sh","-c","sleep 5"]}}}}]}}}}'
kubectl -n starfleet rollout status deployment/web --timeout=180s
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: web-pdb
  namespace: starfleet
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: web
YAML
for _ in $(seq 1 30); do [ "$(kubectl -n starfleet get pdb web-pdb -o jsonpath='{.status.currentHealthy}' 2>/dev/null)" = "3" ] && break; sleep 2; done
kubectl -n starfleet create configmap availability-report \
  --from-literal=grace-seconds="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.terminationGracePeriodSeconds}')" \
  --from-literal=pdb-allowed="$(kubectl -n starfleet get pdb web-pdb -o jsonpath='{.status.disruptionsAllowed}')" \
  --dry-run=client -o yaml | kubectl apply -f -
