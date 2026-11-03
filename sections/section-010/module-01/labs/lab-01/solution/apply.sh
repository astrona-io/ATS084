#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch service probe --type json -p '[{"op":"replace","path":"/spec/selector","value":{"app":"probe"}}]'
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30080
---
apiVersion: v1
kind: Service
metadata:
  name: probe-direct
  namespace: starfleet
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - port: 9898
YAML
