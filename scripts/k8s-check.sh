#!/usr/bin/env bash
set -euo pipefail

readonly crds='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

main() {
    local overlay
    for overlay in base gke; do
        kustomize build "k8s/$overlay" >"$tmp/$overlay.yaml"
    done
    kubeconform -strict -summary -schema-location default -schema-location "$crds" "$tmp"
    trivy config --quiet --skip-check-update --skip-version-check \
        --severity HIGH,CRITICAL --exit-code 1 "$tmp"
}

main "$@"
