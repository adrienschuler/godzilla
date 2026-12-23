# Gateway

OpenResty in front of every service. `/socket.io/` and `/discussion` need a session: `gateway.lua` looks the cookie up in Redis (`REDIS_HOST`, fully qualified) and forwards `X-Authenticated-User` and `X-Session-Token`, replacing whatever the client sent.

```bash
busted test/gateway_test.lua
```
