# tbgp-deploy

The release of the Turn-Based Game Platform: what runs, in which versions, and how it is wired. A platform release is
a tag of this repository; a server deploys a new tag by itself.

> Being built. In place: the infrastructure. Next: the services and both BFFs, the edge proxy, the versions, the
> release pipeline.

## What is here

| Path | What it is |
|---|---|
| `compose.yaml` | The platform: the services and the infrastructure, each image pinned by digest, on one Docker network |
| `config/` | Configuration the containers read: PostgreSQL's databases and users, Redis |
| `secrets/` | Throwaway credentials for `localhost`, one file per secret ([what each is](secrets/README.md)) |

## Run it locally

Docker with Compose v2. Nothing else: no SDK, no token.

```
docker compose up -d --wait
```

The log viewer (Seq) is at `http://localhost:5342`. Nothing else is published, and only on this machine's loopback.

`docker compose down` stops and removes the containers and keeps the data; `docker compose down --volumes` removes the
data too.

## The infrastructure

| Piece | Image | How it runs |
|---|---|---|
| PostgreSQL | `postgres:18.3` | The cluster as the services require it (UTF-8, the built-in `C.UTF-8` collation); one database and one user per service, the user owning only its database |
| Redis | `redis:8.6` | Password from a secret file; kept on disk in an append-only file synced every second |
| RabbitMQ | `rabbitmq:4.3-management` | Its own user from a secret file; a fixed host name, so its data stays its own across containers |
| Object storage | `dxflrs/garage` | Garage, S3-compatible, one node set up at start; its key from its environment file; no capability, a read-only file system |
| Seq | `datalust/seq` | The logs of every service; on `localhost` without a sign-in |

Every image is pinned by tag and digest, the tag being the version the services' tests and the development stack run.
Each piece keeps its data on a named volume, mounted where its image declares its volume. PostgreSQL stops with a fast
shutdown and has 60 seconds for it.

Nothing is sent outward but what the product needs. The platform's traffic runs on the `internal` network, which has
no route out of the machine, so no piece can call the internet whatever its image would do by itself; only what
publishes a port joins the `edge` network. MinIO's update check is switched off as well; Seq's update checks and usage
reports are off by default.

## How a server differs

A server runs this same `compose.yaml` with an overlay of its own on top: the credential and environment files its
operator placed on it instead of the ones in `secrets/`, a sign-in for the log viewer, the memory limits. None of its
values is in this repository.
