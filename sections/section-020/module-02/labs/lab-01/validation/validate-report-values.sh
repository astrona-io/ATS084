#!/usr/bin/env bash
# The report holds the live kube-proxy and agent counts and the cluster IP
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
kp="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers 2>/dev/null | wc -l | tr -d ' ')"
ag="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}' 2>/dev/null)"
ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
expect_equal "kube-proxy-pods" "$(evidence starfleet datapath-report kube-proxy-pods)" "$kp"
expect_equal "cilium-agents-ready" "$(evidence starfleet datapath-report cilium-agents-ready)" "$ag"
expect_equal "probe-cluster-ip" "$(evidence starfleet datapath-report probe-cluster-ip)" "$ip"
pass "the report matches the live cluster"
