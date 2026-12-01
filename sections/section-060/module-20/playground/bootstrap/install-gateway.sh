#!/usr/bin/env bash
# Installs Envoy Gateway 1.9.3 and the Gateway API definitions that its chart bundles.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-playground-060-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
chart_dir="$(mktemp -d)"
trap 'rm -rf "$chart_dir"' EXIT
helm pull oci://docker.io/envoyproxy/gateway-helm --version v1.9.3 --destination "$chart_dir"
python3 - "$chart_dir/gateway-helm-v1.9.3.tgz" <<'CHECKSUM'
import hashlib, sys
assert hashlib.sha256(open(sys.argv[1], 'rb').read()).hexdigest() == '1a152513adbcdb0527d7bbe3ea9b090abeb87e4ec9f34b2c18ac8c37f3177541', 'Chart checksum differs'
CHECKSUM
helm install eg "$chart_dir/gateway-helm-v1.9.3.tgz" --namespace envoy-gateway-system --create-namespace --wait --timeout 300s
kubectl wait --namespace envoy-gateway-system --for=condition=Available deployment/envoy-gateway --timeout=300s
kubectl wait --for=condition=Established crd/gatewayclasses.gateway.networking.k8s.io crd/gateways.gateway.networking.k8s.io crd/httproutes.gateway.networking.k8s.io crd/grpcroutes.gateway.networking.k8s.io crd/referencegrants.gateway.networking.k8s.io crd/envoyproxies.gateway.envoyproxy.io --timeout=120s
