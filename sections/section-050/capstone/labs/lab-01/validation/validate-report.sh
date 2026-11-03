#!/usr/bin/env bash
# The report holds the live endpoint count and allowed disruptions
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
for _ in $(seq 1 20); do [ "$(kubectl -n starfleet get pdb api-pdb -o jsonpath='{.status.currentHealthy}' 2>/dev/null)" = "3" ] && break; sleep 3; done
n="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=api -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' 2>/dev/null | grep -c .)"
expect_equal "ready-endpoints" "$(evidence starfleet availability-report ready-endpoints)" "$n"
expect_equal "pdb-allowed" "$(evidence starfleet availability-report pdb-allowed)" "$(kubectl -n starfleet get pdb api-pdb -o jsonpath='{.status.disruptionsAllowed}' 2>/dev/null)"
pass "the report matches"
