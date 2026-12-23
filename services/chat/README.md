# Chat

Socket.io server at `/socket.io/`, WebSocket only. A socket belongs to one discussion, given as `auth.discussion`: history must confirm that the user is a member. Logging out closes the session's sockets, through the `session:revoked` Redis channel; an expired session's are closed within a minute. Messages are relayed, not stored: clients post them to history.

| Event      | From   | Payload                                                                     |
| ---------- | ------ | --------------------------------------------------------------------------- |
| `welcome`  | server | `{ username }`                                                              |
| `message`  | client | `{ text }`, up to 4096 characters                                           |
| `message`  | server | `{ from, data: { text }, timestamp }`, to the discussion's other sockets    |
| `typing`   | client | `{ isTyping }`                                                              |
| `typing`   | server | `{ users }` typing in the discussion                                        |
| `presence` | server | `{ online }`: every connected user, across discussions; at least every 30 s |

| Variable        | Default                  |
| --------------- | ------------------------ |
| `PORT`          | `3000`                   |
| `PRESENCE_HOST` | `localhost:50051`        |
| `HISTORY_URL`   | `http://localhost:8000`  |
| `REDIS_URL`     | `redis://localhost:6379` |

```bash
node src/server.js
npm test
SERVER_URL=http://127.0.0.1:8080 npm run chat-cli -- session.json 699b1f0e8c4a2d0012ab34cd
```
