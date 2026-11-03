#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch deployment api -p '{"spec":{"template":{"spec":{"terminationGracePeriodSeconds":40,"containers":[{"name":"api","livenessProbe":{"httpGet":{"path":"/healthz","port":9898}},"readinessProbe":{"httpGet":{"path":"/readyz","port":9898},"periodSeconds":5},"lifecycle":{"preStop":{"exec":{"command":["sh","-c","sleep 5"]}}}}]}}}}'
kubectl -n starfleet rollout status deployment/api --timeout=180s
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: api-pdb
  namespace: starfleet
spec:
  maxUnavailable: 1
  selector:
    matchLabels:
      app: api
YAML
for _ in $(seq 1 30); do [ "$(kubectl -n starfleet get pdb api-pdb -o jsonpath='{.status.currentHealthy}' 2>/dev/null)" = "3" ] && break; sleep 2; done
kubectl -n starfleet create configmap availability-report \
  --from-literal=ready-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=api -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --from-literal=pdb-allowed="$(kubectl -n starfleet get pdb api-pdb -o jsonpath='{.status.disruptionsAllowed}')" \
  --dry-run=client -o yaml | kubectl apply -f -
