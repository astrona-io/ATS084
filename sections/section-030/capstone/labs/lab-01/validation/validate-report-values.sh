#!/usr/bin/env bash
# The report holds the live domain, DNS Service address and endpoint count
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
dom="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -E '^[[:space:]]*kubernetes ' | awk '{print $2; exit}' 2>/dev/null)"
ip="$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
n="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-pods -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' 2>/dev/null | grep -c .)"
expect_equal "cluster-domain" "$(evidence starfleet dns-report cluster-domain)" "$dom"
expect_equal "kube-dns-ip" "$(evidence starfleet dns-report kube-dns-ip)" "$ip"
expect_equal "headless-addresses" "$(evidence starfleet dns-report headless-addresses)" "$n"
pass "the report matches the live cluster"
