#!/usr/bin/env bash
# Three updated Pods are ready and the Service returns 200
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
ok=0
for _ in $(seq 1 30); do
  r="$(kubectl -n starfleet get deployment api -o jsonpath='{.status.readyReplicas}' 2>/dev/null)"
  u="$(kubectl -n starfleet get deployment api -o jsonpath='{.status.updatedReplicas}' 2>/dev/null)"
  if [ "${r:-0}" = "3" ] && [ "${u:-0}" = "3" ]; then ok=1; break; fi
  sleep 4
done
[ "$ok" = "1" ] || fail "api does not have 3 ready and updated replicas"
[ "$(http_code starfleet shuttle http://api.starfleet:9898/healthz)" = "200" ] || fail "api did not return 200"
pass "the rollout is complete and the Service works"
