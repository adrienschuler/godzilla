kubectl := "kubectl --context minikube --namespace godzilla"

default:
    @just --list --list-submodules

[doc('Every check: the hooks, gitleaks over history, the manifests, the unit tests')]
ci:
    prek run --all-files
    prek run --all-files --hook-stage manual gitleaks-history
    just k8s-check
    just test

[doc('Install the dependencies of every service, and the git hooks')]
setup:
    cd services/accounts && bundle install
    cd services/chat && npm ci
    cd services/history && uv sync
    prek install

[doc("Every service's unit tests")]
test:
    cd services/accounts && bundle exec ruby test/app_test.rb
    cd services/chat && npm test
    cd services/gateway && busted test/gateway_test.lua
    cd services/history && uv run pytest
    cd services/presence && go test -race ./...

[doc('End-to-end tests against minikube, or the gateway at BASE_URL')]
test-e2e:
    uv run --project tests pytest tests

[doc('Render both overlays and validate them offline')]
k8s-check:
    @scripts/k8s-check.sh

[doc('Regenerate the Go code of proto/presence.proto')]
proto:
    protoc -I proto presence.proto \
        --go_out=services/presence --go_opt=module=github.com/adrienschuler/godzilla \
        --go-grpc_out=services/presence --go-grpc_opt=module=github.com/adrienschuler/godzilla

[doc('Build the images inside minikube: all of them, or e.g. just build chat')]
build *services:
    eval "$(minikube docker-env)" && docker buildx bake {{ services }}

[doc('Build, then deploy to minikube: everything, or restart only e.g. just deploy chat')]
deploy *services: (build services)
    {{ kubectl }} apply -k k8s/base
    {{ kubectl }} rollout restart {{ if services == "" { "deployment" } else { prepend("deployment/", services) } }}
    {{ kubectl }} wait --for=condition=Available deployment --all --timeout=120s

[doc('Replace the data in minikube with sample users and a discussion')]
seed:
    #!/usr/bin/env bash
    set -euo pipefail
    {{ kubectl }} port-forward svc/mongodb 27017 >/dev/null &
    trap 'kill $!' EXIT
    uv run --script scripts/seed.py

[doc('Forward localhost:8080 to the gateway')]
port-forward:
    {{ kubectl }} port-forward svc/gateway-svc 8080:80

[doc('Pods and services in minikube')]
status:
    {{ kubectl }} get pods,services

[doc('Delete everything from minikube, data included')]
clean:
    kubectl --context minikube delete namespace godzilla --ignore-not-found

mod gke 'just/gke.just'
