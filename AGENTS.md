# AGENTS.md

## Project Overview

Godzilla is a deliberately over-engineered microservice playground on Kubernetes. It implements a session-based API gateway with real-time chat, built across multiple languages as a learning exercise.

## Architecture

```
Client → OpenResty (gateway, :80) → Ruby/Sinatra (accounts, :8081)
                                  → Node.js/Fastify (chat, :3000) → Go/gRPC (presence, :50051)
                                  → Python/FastAPI (history, :8000)
Backing stores: Redis (:6379), MongoDB (:27017)
```

The gateway resolves the session cookie in Redis and sets `X-Authenticated-User`. The services trust that header, so nothing else may reach them: keep `k8s/base/networkpolicies.yaml` in step with every new caller.

## Layout

- `services/<name>/`: self-contained, with its Dockerfile, README and tests
- `proto/presence.proto`: gRPC contract; `just proto` regenerates `services/presence/gen/`
- `docker-bake.hcl`: builds every image
- `k8s/base` runs on minikube, `k8s/gke` adds what only GKE has; `base/hardening.yaml` patches every base Deployment
- `terraform/`: the GKE cluster, run with `tofu`
- `tests/`: end-to-end tests of a deployed stack

## Commands

```bash
nix develop      # the toolchain
just ci          # hooks, manifests and unit tests
just deploy      # build and deploy to minikube, or one service: just deploy chat
just test-e2e    # against minikube, or BASE_URL
```

## Conventions

- Conventional Commits, checked by a hook
- Recipes name their kubectl context: never rely on the current one
- Images are digest-pinned; Renovate updates them
- No secrets in the repo
