# Presence

gRPC service holding who is online and who is typing, in memory: run one replica. Chat sends it the whole list of connected users on every change and every 30 s, so a crash of either heals by itself. The contract is [`proto/presence.proto`](../../proto/presence.proto). A typing status expires after 8 s.

```bash
go run ./cmd          # PORT, default 50051
go test -race ./...
```
