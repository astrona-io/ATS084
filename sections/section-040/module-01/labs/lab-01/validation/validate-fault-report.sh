#!/usr/bin/env bash
# The report names the original cause of each Service
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
expect_equal "orders-cause" "$(evidence starfleet fault-report orders-cause)" "selector"
expect_equal "billing-cause" "$(evidence starfleet fault-report billing-cause)" "target-port"
expect_equal "catalog-cause" "$(evidence starfleet fault-report catalog-cause)" "readiness"
pass "the causes are correct"
