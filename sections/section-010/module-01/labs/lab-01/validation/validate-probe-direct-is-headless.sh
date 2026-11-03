#!/usr/bin/env bash
# The Service probe-direct is headless and selects the probe Pods
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
ip="$(kubectl -n starfleet get service probe-direct -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
sel="$(kubectl -n starfleet get service probe-direct -o jsonpath='{.spec.selector.app}' 2>/dev/null)"
[ "$ip" = "None" ] || fail "probe-direct clusterIP is '$ip'"
[ "$sel" = "probe" ] || fail "probe-direct selector app is '$sel'"
pass "probe-direct is headless"
