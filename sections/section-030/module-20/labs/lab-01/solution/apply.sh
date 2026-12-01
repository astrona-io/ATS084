#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-030-02-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
work_directory="$(mktemp -d)"
trap 'rm -rf "$work_directory"' EXIT
# The same edit that solution.md makes with kubectl edit: keep the live Corefile,
# add the rewrite rule and the hosts block after the ready line of the root
# server block, and add the corp.test server block at the end.
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > "$work_directory/Corefile"
awk -v additions="$solution_directory/corefile-additions.txt" '
  { print }
  $1 == "ready" && !added { while ((getline line < additions) > 0) print line; added = 1 }
' "$work_directory/Corefile" > "$work_directory/Corefile.new"
printf '\n' >> "$work_directory/Corefile.new"
cat "$solution_directory/corefile-stub-zone.txt" >> "$work_directory/Corefile.new"
kubectl -n kube-system create configmap coredns --from-file=Corefile="$work_directory/Corefile.new" --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f "$solution_directory/pod-tuned.yaml"
kubectl -n starfleet-084-030-02-01 wait --for=condition=Ready pod/tuned --timeout=180s
