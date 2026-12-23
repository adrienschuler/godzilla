#!/usr/bin/env bash
set -euo pipefail

output() { tofu -chdir=terraform output -raw "$1"; }

main() {
    local repo tag context
    repo=$(output registry_url)
    context=$(output kube_context)
    tag=$(git describe --always --dirty --abbrev=12)

    gcloud auth configure-docker "${repo%%/*}" --quiet
    REPO=$repo TAG=$tag docker buildx bake --push --set '*.platform=linux/amd64'
    kustomize build k8s/gke \
        | sed -E "s|image: godzilla/([a-z]+):dev|image: $repo/\1:$tag|" \
        | kubectl --context "$context" apply -f -
    kubectl --context "$context" -n godzilla wait --for=condition=Available deployment --all --timeout=300s
}

main "$@"
