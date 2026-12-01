#!/usr/bin/env bash
# The NodePort Service probe-node uses local endpoints
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
type="$(kubectl -n starfleet get service probe-node -o jsonpath='{.spec.type}' 2>/dev/null)"
etp="$(kubectl -n starfleet get service probe-node -o jsonpath='{.spec.externalTrafficPolicy}' 2>/dev/null)"
tp="$(kubectl -n starfleet get service probe-node -o jsonpath='{.spec.ports[0].targetPort}' 2>/dev/null)"
[ "$type" = "NodePort" ] || fail "type is '$type'"
[ "$etp" = "Local" ] || fail "externalTrafficPolicy is '$etp'"
[ "$tp" = "http" ] || fail "targetPort is '$tp'"
pass "probe-node is a NodePort Service with Local policy"
