# Godzilla - A Microservice Playground on Kubernetes

A deliberately over-engineered session-based API gateway on Kubernetes, built with OpenResty (Lua), Ruby, Node.js, Go gRPC, Python, MongoDB and Redis. This project exists primarily as a learning exercise to explore microservice patterns, container orchestration, multi-language service integration, and cloud deployment with OpenTofu and GCP. Built with AI assistance.

```ascii
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣠⣤⡀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣠⣶⣿⣿⣿⡟⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⣾⣿⣿⣿⣿⣿⣀⣀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠠⣦⣄⣤⣤⣶⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠇⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣀⣠⣤⣠⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡟⠁⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣀⣀⣀⣙⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡟⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢈⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠁⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⣤⣄⣀⣻⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣏⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠐⠿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣤⣤⣼⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡟⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣧⡀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣬⣝⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣄⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣬⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠋⠻⢿⣿⣿⣷⣄⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣷⣄⠀⠈⢻⣿⣿⡄⠀
⠀⠀⠀⠀⠀⠀⠀⠀⣀⣤⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣷⡤⣼⣿⣿⣷⠀
⠀⠀⠀⠀⠀⢀⣴⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣆⠉⠉⠁⠀
⠀⠀⠀⢀⣾⣿⣿⣿⣍⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣧⠀⠀⠀
⠀⠀⣴⣿⣿⣿⣿⣼⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡆⠀⠀
⢀⣠⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡿⠟⠛⠛⣻⣿⣿⣿⣿⣿⣿⣿⠇⠀⠀
⠸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠏⠀⠀⠀⠀⠀⢹⣿⣿⣿⣿⣿⣿⡟⠀⠀⠀
⠘⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡿⠏⠁⠀⠀⠀⠀⠀⠀⠈⣿⣿⣿⣿⣿⣿⡇⠀⠀⠀
⠀⠻⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡿⠟⠋⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣿⣿⣿⣿⣿⣿⣧⣄⠀⠀
⠀⠀⠈⠻⢿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣿⣿⣿⣿⣿⣿⣿⣿⣷⡄
⠀⠀⠀⠀⠀⠀⠀⠸⣿⣿⣿⣿⣿⣿⣿⡿⠆⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠉⠉⠉⠉⠉⠉⠉⠉⠁
```

## Architecture

```mermaid
graph TD
    Client([Client]) -->|HTTP / WebSocket| Gateway

    subgraph K8s Namespace: godzilla
        Gateway["Nginx / OpenResty<br>:80"]

        Gateway -->|/user/register<br>/user/login<br>/user/logout| UserAPI["User API (Ruby/Sinatra)<br>:8081"]
        Gateway -->|/socket.io/| Chat["Chat Service (Node.js/Fastify)<br>:3000"]
        Gateway -->|/discussion/| History["History API (Python/FastAPI)<br>:8000"]
        Gateway -.->|Lua auth: session lookup| Redis

        UserAPI --> MongoDB["MongoDB<br>:27017"]
        UserAPI --> Redis["Redis<br>:6379"]
        Chat -->|discussion membership| History
        Redis -.->|revoked sessions| Chat
        Chat -->|gRPC| Presence["Presence Service (Go/gRPC)<br>:50051"]
        Chat -->|presence/typing events| Client
        History --> MongoDB
    end

    style Gateway fill:#2d6a4f,color:#fff
    style UserAPI fill:#1b4332,color:#fff
    style Chat fill:#1b4332,color:#fff
    style Presence fill:#0d6efd,color:#fff
    style History fill:#6f42c1,color:#fff
    style MongoDB fill:#6c757d,color:#fff
    style Redis fill:#6c757d,color:#fff
```

Only the gateway is reachable: it resolves the session cookie and forwards the username as `X-Authenticated-User`, which the services behind it trust. NetworkPolicies enforce that on GKE; minikube needs a CNI that supports them (`minikube start --cni=calico`).

## Auth Flow

```mermaid
sequenceDiagram
    participant C as Client
    participant N as Nginx Gateway
    participant U as User API
    participant M as MongoDB
    participant R as Redis

    C->>N: POST /user/login (JSON)
    N->>U: Proxy request
    U->>M: Find user by username
    U->>U: Verify password (bcrypt)
    U->>R: Store session (24h TTL)
    U-->>C: Set httpOnly session cookie

    C->>N: POST /user/logout
    N->>U: Proxy request
    U->>R: Delete session
    U-->>C: 200 Logged out
```

## Quick Start

`nix develop` provides every tool but Docker.

```bash
just setup         # dependencies of every service, git hooks
minikube start --cni=calico
just deploy        # or one service: just deploy chat
just seed          # sample users adri and camillou, password 1234
just port-forward  # localhost:8080 → gateway
```

`just ci` runs every check and `just test-e2e` tests the deployed stack; `just` lists the rest.

## API

| Method | Endpoint | Session | Description |
|--------|----------|---------|-------------|
| POST | `/user/register` | | Create a user: JSON `username` (1–32 of `a-zA-Z0-9_-`) and `password` (8–72 bytes) |
| POST | `/user/login` | | Set the session cookie, valid 24 h |
| POST | `/user/logout` | ✓ | Revoke the session |
| GET | `/discussion` | ✓ | The user's discussions, latest first |
| GET, POST | `/discussion/{id}/messages` | ✓ | Read or add messages ([details](services/history/README.md)) |
| PUT | `/discussion/{id}/users/{username}` | ✓ | Invite a user |
| WS | `/socket.io/` | ✓ | Real-time chat ([events](services/chat/README.md)) |

Login and registration share a limit of 1 request per second per IP, after a burst of 15.

```bash
http POST :8080/user/register username=alice password=secret123
http --session=./session.json POST :8080/user/login username=alice password=secret123
# Any new 24-hex-digit id starts a discussion.
http --session=./session.json PUT :8080/discussion/699b1f0e8c4a2d0012ab34cd/users/bob
cd services/chat && npm run chat-cli -- ../../session.json 699b1f0e8c4a2d0012ab34cd
```

![Chat TUI Screenshot](docs/chat-tui-screenshot.png)

## GKE

Needs `gcloud` logged in, `terraform/terraform.tfvars` filled from its example, and your domain in place of `example.com` in `k8s/gke/`.

```bash
just gke setup     # cluster and registry
just gke deploy    # build, push and deploy the current commit
just gke teardown
```

external-dns reads its OVH credentials from the `ovh-credentials` secret, created by hand in the `godzilla` namespace.
