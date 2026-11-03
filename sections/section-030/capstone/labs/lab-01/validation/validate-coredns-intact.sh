#!/usr/bin/env bash
# CoreDNS is ready and keeps the kubernetes and forward plugins
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
ready="$(kubectl -n kube-system get deployment coredns -o jsonpath='{.status.readyReplicas}' 2>/dev/null)"
[ -n "$ready" ] && [ "$ready" -ge 1 ] || fail "coredns has no ready replica"
cf="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' 2>/dev/null)"
echo "$cf" | grep -Eq '^[[:space:]]*kubernetes ' || fail "the kubernetes plugin is missing"
echo "$cf" | grep -Eq '^[[:space:]]*forward ' || fail "the forward plugin is missing"
pass "CoreDNS is ready and keeps its plugins"
