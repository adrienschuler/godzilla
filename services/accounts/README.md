# Accounts

Registration, login and logout: users in MongoDB, sessions in Redis for 24 h.

| Method | Path | Description |
|--------|------|-------------|
| POST | `/user/register` | Create a user |
| POST | `/user/login` | Set the `auth_token` session cookie |
| POST | `/user/logout` | Revoke the session, and publish its token on `session:revoked` |
| GET | `/healthz` | Pings Redis and MongoDB |

| Variable | Default |
|----------|---------|
| `MONGO_URI` | `mongodb://localhost:27017/godzilla` |
| `REDIS_URL` | `redis://localhost:6379` |

```bash
bundle exec puma -p 8081
bundle exec ruby test/app_test.rb
```
