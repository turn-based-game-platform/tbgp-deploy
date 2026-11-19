# tbgp-deploy — AI Agent Instructions

## Project Type
The platform release: a Docker Compose definition of every service and piece of infrastructure, with its configuration,
its local throwaway secrets and (later) the release pipeline. No code is built here — the services' images come from
their own repositories' pipelines.

## Purpose
- `compose.yaml` is what ships together: at a platform tag it pins every image by digest (the bill of materials).
- It runs as it is on `localhost` (`docker compose up`) — for a reviewer, for this repository's CI and for checking a
  release before it is tagged; a server runs the same file with its own overlay (its credential and environment files,
  its limits), which lives outside this repository.
- The services run here as in production (`Production`), never in `Development`.

## Structure
```
compose.yaml                         # the platform
config/postgres/initdb/              # one database + one user per service (runs on an empty volume)
config/redis/redis.conf              # behaviour; the password is included from a secret file
config/garage/garage.toml            # the object storage's one node; its keys come from secrets/garage.env
config/nginx/nginx.conf              # the edge's behaviour: logs, limits, timeouts, headers, Docker's DNS
config/nginx/templates/              # its hosts and their paths; the host names filled from the environment at start
secrets/                             # throwaway local credentials, one file per secret (README lists them)
```

## Conventions
- **Images:** each pinned as `tag@sha256:digest`; the infrastructure's tag is the version the services' tests and the
  development stack run, and moves with them. Never `latest`.
- **Credentials and secrets:** files, mounted as Compose secrets (`/run/secrets/…` or the path an image reads) — never
  an environment value on a command line or in the compose file. The one exception is Garage, which reads its key
  from its environment only: an environment file (`secrets/garage.env`, `env_file`). The local ones in `secrets/` are
  throwaway and committed; a real secret never enters this repository.
- **Data:** a named volume per piece, mounted at the folder its image declares its volume (mounted elsewhere, every
  start leaves an anonymous volume behind). An image that runs as root and has nothing to drop to (Garage) runs with no
  capability, a read-only file system and no new privileges.
- **Networks:** `internal` (`internal: true` — no route out of the machine) carries the platform's own traffic; `edge`
  only what publishes a port or must reach out. An image's own outward calls (update checks, telemetry) are switched
  off as well, each found in that image's documentation.
- **Published ports:** only on `127.0.0.1`, and only what a person or a test on this machine needs: the edge (nginx,
  port 80) and the log viewer (Seq, 5342).
- **The edge:** nginx routes by host name (`PLATFORM_HOST`, `AUTH_HOST`, `ADMIN_HOST` — localhost names here, a
  server's own in its overlay) and only the paths a browser needs; any other path is a 404 — a new published path is
  added to `platform.conf.template` by name, never by opening a prefix. Upstreams are named through variables, so
  Docker's DNS is asked at request time. Inside `internal` it holds the fixed address `10.89.0.10` (the services trust
  it for the client's address and scheme) and the identity host's name as an alias. Its logs never quote a query: the
  access log writes the path alone, the error log only the critical.
- **Shutdown:** PostgreSQL by `SIGINT` (a fast shutdown) with 60 s; a container that must finish its work gets its own
  `stop_grace_period`.
- **Line endings:** LF everywhere (`.gitattributes`) — Docker mounts the working tree's files as they are.
- **Never in this repository:** a domain, a server's address, the brand, a real secret.

## Checking a change
```
docker compose config --quiet
docker compose up -d --wait
docker compose down --volumes
```

## Commits
- Works directly on `main`. `type(scope): description`, single line, no body, no co-author. Scope = the area: `compose`,
  `config`, `secrets`, `readme`, `claude`, `changelog`, `release`, `deps`, `ci`.
