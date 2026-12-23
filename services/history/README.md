# History

Discussions and messages, in MongoDB (`MONGO_URI`). Every endpoint needs `X-Authenticated-User`, and a discussion the user does not belong to answers 404.

| Method | Path | Description |
|--------|------|-------------|
| GET | `/discussion` | The user's discussions, latest first |
| GET | `/discussion/{id}/messages` | A page of messages |
| POST | `/discussion/{id}/messages` | Add 1–100 messages `[{"text": "…"}]`, creating the discussion if it is new |
| PUT | `/discussion/{id}/users/{username}` | Invite a user, creating the discussion if it is new. The username is not checked against accounts |
| GET | `/health` | |

```bash
uv run uvicorn src.main:app
uv run pytest
```
