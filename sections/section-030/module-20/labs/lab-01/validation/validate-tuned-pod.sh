#!/usr/bin/env bash
# The Pod tuned runs with ndots 2
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
phase="$(kubectl -n starfleet get pod tuned -o jsonpath='{.status.phase}' 2>/dev/null)"
[ "$phase" = "Running" ] || fail "tuned is '$phase'"
kubectl -n starfleet exec tuned -- cat /etc/resolv.conf | grep -q '^options.*ndots:2' || fail "ndots:2 not found in resolv.conf"
pass "tuned uses ndots 2"
