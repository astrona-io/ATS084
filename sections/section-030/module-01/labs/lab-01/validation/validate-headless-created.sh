#!/usr/bin/env bash
# The Service probe-pods is headless and has two ready endpoints
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
cip="$(kubectl -n starfleet get service probe-pods -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
[ "$cip" = "None" ] || fail "clusterIP is '$cip'"
n="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-pods -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' 2>/dev/null | grep -c .)"
[ "$n" = "2" ] || fail "expected 2 ready endpoints, found $n"
pass "probe-pods is headless with 2 endpoints"
