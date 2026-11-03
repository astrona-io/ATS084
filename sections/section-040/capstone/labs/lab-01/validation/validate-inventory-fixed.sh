#!/usr/bin/env bash
# The Service inventory has a ready endpoint and returns 200
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
n="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=inventory -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' 2>/dev/null | grep -c .)"
[ "$n" -ge 1 ] || fail "inventory has no ready endpoint"
[ "$(http_code starfleet shuttle http://inventory.starfleet:9898/healthz)" = "200" ] || fail "inventory did not return 200"
pass "inventory works"
