#!/usr/bin/env bash
# The report holds the live grace period and allowed disruptions
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
for _ in $(seq 1 20); do [ "$(kubectl -n starfleet get pdb web-pdb -o jsonpath='{.status.currentHealthy}' 2>/dev/null)" = "3" ] && break; sleep 3; done
expect_equal "grace-seconds" "$(evidence starfleet availability-report grace-seconds)" "$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.terminationGracePeriodSeconds}' 2>/dev/null)"
expect_equal "pdb-allowed" "$(evidence starfleet availability-report pdb-allowed)" "$(kubectl -n starfleet get pdb web-pdb -o jsonpath='{.status.disruptionsAllowed}' 2>/dev/null)"
pass "the report matches"
