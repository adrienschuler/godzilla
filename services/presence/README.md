# Presence

gRPC service holding who is online and who is typing, in memory: run one replica. The contract is [`proto/presence.proto`](../../proto/presence.proto). A typing status expires after 8 s.

```bash
go run ./cmd          # PORT, default 50051
go test -race ./...
```
