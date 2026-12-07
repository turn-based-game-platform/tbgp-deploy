# Local secrets

Throwaway credentials of the platform on `localhost`, one file per secret, mounted into the containers as Compose
secrets. They open nothing outside the containers of this compose file, and a fresh clone must start the platform
without any setup, so they are committed. A server never uses them: its own overlay mounts the files its operator
placed there instead.

| File | What it is |
|---|---|
| `postgres-password` | PostgreSQL's superuser (`postgres`) |
| `identity-db-password`, `chat-db-password`, `game-db-password`, `notification-db-password` | Each service's own database user; the same value is in that service's connection string |
| `redis-auth.conf` | Redis' password (`requirepass`), included by its configuration |
| `rabbitmq-credentials.conf` | RabbitMQ's user (`default_user`, `default_pass`), read from its `conf.d` |
| `garage.env` | The object storage's RPC secret and its S3 key (`GARAGE_*`): Garage reads its key from its environment only |
| `seq-admin-password` | Seq's administrator's password, with which its setup makes its API key — empty here: the local Seq asks for no sign-in |
| `tunnel-token` | The token of the Cloudflare tunnel a deployment runs (`cloudflared`, the profile `tunnel`) — empty here: on `localhost` no tunnel runs |
