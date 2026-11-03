#!/usr/bin/env bash
# The report holds the live controller name and Accepted status
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
expect_equal "class-controller" "$(evidence starfleet gateway-report class-controller)" "$(kubectl get gatewayclass eg -o jsonpath='{.spec.controllerName}' 2>/dev/null)"
expect_equal "route-accepted" "$(evidence starfleet gateway-report route-accepted)" "$(kubectl -n starfleet get httproute web -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)"
pass "the report matches"
