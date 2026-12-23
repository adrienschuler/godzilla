kubectl := "kubectl --context minikube --namespace godzilla"
all := "accounts chat gateway history presence"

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

[doc('Render both overlays and validate them without a cluster')]
k8s-check:
    @scripts/k8s-check.sh

[doc('Regenerate the Go code of proto/presence.proto')]
proto:
    protoc -I proto presence.proto \
        --go_out=services/presence --go_opt=module=github.com/adrienschuler/godzilla \
        --go-grpc_out=services/presence --go-grpc_opt=module=github.com/adrienschuler/godzilla

[doc('Build the images and load them into minikube: all of them, or e.g. just build chat')]
build *services=all:
    docker buildx bake --load {{ services }}
    minikube image load {{ prepend("godzilla/", append(":dev", services)) }}

[doc('Build, then deploy to minikube: every service, or e.g. just deploy chat')]
deploy *services=all: (build services)
    {{ kubectl }} apply -k k8s/base
    {{ kubectl }} rollout restart {{ prepend("deployment/", services) }}
    {{ kubectl }} rollout status deployment --timeout=120s

[doc('Replace the data in minikube with sample users and a discussion')]
seed:
    #!/usr/bin/env bash
    set -euo pipefail
    # On a free port: a fixed one could be a local MongoDB's, whose data the seed would wipe.
    exec 3< <(exec {{ kubectl }} port-forward svc/mongodb :27017)
    trap 'kill $!' EXIT
    read -r _ _ address _ <&3
    MONGO_URI="mongodb://$address/godzilla" uv run --script scripts/seed.py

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
