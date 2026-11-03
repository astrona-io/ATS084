#!/usr/bin/env bash
# The report holds the live kube-proxy mode
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
live="$(kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' 2>/dev/null | grep -E '^mode:' | awk '{print $2}' | tr -d '"')"
[ -n "$live" ] || live="iptables"
expect_equal "proxy-mode" "$(evidence starfleet proxy-report proxy-mode)" "$live"
pass "proxy-mode matches the live configuration"
