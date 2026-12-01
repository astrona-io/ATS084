#!/usr/bin/env bash
# The Corefile has a corp.test server block that forwards to 192.0.2.53
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
cf="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' 2>/dev/null)"
echo "$cf" | grep -Eq '^corp\.test(:53)?[[:space:]]*\{' || fail "no server block for corp.test"
echo "$cf" | grep -Eq 'forward[[:space:]]+\.[[:space:]]+192\.0\.2\.53' || fail "the corp.test block does not forward to 192.0.2.53"
pass "the stub zone is present"
