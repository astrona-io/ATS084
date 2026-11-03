#!/usr/bin/env bash
# The report holds the live cluster domain and first search entry
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
live_domain="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -E '^[[:space:]]*kubernetes ' | awk '{print $2; exit}' 2>/dev/null)"
live_search="$(kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf | awk '/^search/{print $2; exit}' 2>/dev/null)"
expect_equal "cluster-domain" "$(evidence starfleet dns-report cluster-domain)" "$live_domain"
expect_equal "first-search" "$(evidence starfleet dns-report first-search)" "$live_search"
pass "the domain and search values match"
