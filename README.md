<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/mark-dark.svg">
    <img alt="" src=".github/assets/mark-light.svg" width="96" height="96">
  </picture>
</p>

# Platform Release

The release of the Turn-Based Game Platform: what runs, in which versions, and how it is wired. A platform release is
a tag of this repository; a server deploys a new tag by itself.

> Being built. In place: the infrastructure, the edge, the services and both BFFs on their released images, the
> platform's version, the release check — the platform on its images and its E2E suite on every change —, a server
> deploying a signed release by itself, and a release page for each release.

## What is here

| Path | What it is |
|---|---|
| `compose.yaml` | The platform: the services and the infrastructure, each image pinned by digest, on two Docker networks — `internal`, with no route out, and the `edge` |
| `compose.local.yaml` | An overlay that builds the services' images from their repositories checked out beside this one |
| `config/` | Configuration the containers read: PostgreSQL's databases and users, Redis, RabbitMQ's memory limit, Garage, the edge (nginx) |
| `environment/` | Each process's environment file for `localhost`: addresses, connection strings, throwaway secrets and keys |
| `secrets/` | Throwaway credentials of the infrastructure, one file per secret ([what each is](secrets/README.md)) |
| `scripts/pin-images.ps1` | Pins each service's image in `compose.yaml` by the digest its release reported, and the E2E suite that checks the release by its commit |
| `.github/workflows/release-check.yml` | The release check: the platform on the images `compose.yaml` pins, and the E2E suite through its edge |
| `scripts/release-notes.ps1`, `.github/workflows/release.yml` | A release's page on GitHub, published at its tag: what is new, what ships together, what checked it, how to run it |
| [`release-train.md`](release-train.md) | The versions that ship together, the history of the platform's releases, how a release is cut |
| `LICENSE` | GNU AGPL v3, as every repository of the platform |

## How it fits together

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/architecture-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/architecture-light.svg">
  <img alt="C4 container diagram: a player and an admin use the player and admin apps, both to come, and sign in on Identity's pages; everything passes an nginx edge proxy; two backends-for-frontend keep their sessions and key rings in Redis, call Identity, Chat and Game over HTTP and the Notification hub over SignalR, and the admin one asks every process for its version and readiness; Identity, Chat and Game keep a best-effort cache in the same Redis; each service keeps its own PostgreSQL database, Identity its avatars in S3-compatible storage and its scheduled jobs on Quartz, clustered, their store in its own database; the services talk only through RabbitMQ events — Identity publishes an account's access ending and its own emails, Chat its messages and invitations, Game the game's events from an accepted invitation — which Notification pushes to the players and on which both backends-for-frontend end an account's sessions; Identity sends emails through an email provider; every process sends its logs, traces and metrics to Seq" src=".github/assets/architecture-light.svg" width="960">
</picture>

The platform's containers in the C4 style: who uses it, its processes and stores, and what passes between them; a link
drawn from the BFFs' group holds for both. The services never call each other: each keeps its own database, checks the
caller's access token itself with the keys the Identity Service publishes, and talks to the others only through events,
each leaving through a transactional outbox. One Redis holds two things, each process under a key prefix of its own: the
BFFs' sessions and key rings, without which a BFF answers 503, and the services' cache, which they read past to their
databases while Redis is down. The diagram draws who talks to whom, not the way there: inside the network a BFF's
sign-in and a service's look-up of the token keys reach the identity provider by its public name, through the edge
([below](#the-services)), while a BFF's proxied requests go to each service directly.

## Run it locally

Docker with Compose v2. Nothing else: no SDK.

```
docker compose up -d --wait
docker compose run --rm seq-setup
```

The second line sets the log viewer up — its signals, workspace, dashboard and retention (below). The services' images
are public in GHCR: no sign-in, no token.

### Build a service from source

A service restores the platform's packages (`Platform.Shared.*`, `TurnBasedGame.Contracts`) from GitHub Packages, which
asks for a token even for public packages. With a GitHub account: Settings → Developer settings → Personal access
tokens → Tokens (classic) → a token with `read:packages` alone. Then, with the .NET SDK its `global.json` names and
Docker running (the tests start their own containers):

```powershell
$env:NuGetPackageSourceCredentials_PlatformShared = "Username=<login>;Password=<token>"
$env:NuGetPackageSourceCredentials_TurnBasedGame = "Username=<login>;Password=<token>"
git clone https://github.com/turn-based-game-platform/tbgp-identity-service
cd tbgp-identity-service
dotnet build IdentityService.sln
dotnet test IdentityService.sln
```

The libraries (`platform-shared/platform-libs`) and the platform host's E2E suite build from a clone alone: everything
they take comes from nuget.org.

To check a change of a service before it is merged, its image is built from its repository, checked out beside this
one, with a token that may read the platform's packages (`read:packages`), which reaches only the restore step of each
build:

```
NUGET_TOKEN=<token> docker compose -f compose.yaml -f compose.local.yaml up -d --build --wait
```

The platform answers at `http://localhost` (the player app), `http://auth.localhost` (sign-in and registration) and
`http://admin.localhost` (the admin app) — a browser finds every `*.localhost` name on this machine by itself. The log
viewer (Seq) is at `http://localhost:5342`, the processes' API documents and their pages at
`http://localhost:5343/scalar/v1` (each process under a host of its own — below), the email provider's stub — nothing
is ever sent — at `http://localhost:5400` (every email in its journal, `/__admin/requests`). Nothing else is published,
and only on this machine's loopback. The local owner is `owner@test.com` / `local-dev-passphrase`; a new player confirms the address by the link
in the stub's journal.

## Versions

A platform release is the set of service versions that ship together: `compose.yaml` at a tag `platform-vX.Y.Z` of this
repository, every image pinned by digest. The same tag marks the release in every repository of the product: on each
service's release and on the commit of the E2E suite that checked it. The platform's own version is one line of it, `x-platform-version`, which both
BFFs report — the player app in its corner (`GET /api/platform/version`), the admin app in its systems overview
(`GET /api/admin/systems`, beside every component's own version and readiness). It is cut here, with the tag, and no
BFF is released for it; the development stack reports `local`. [`release-train.md`](release-train.md) lists the
versions of each release and how one is cut.

A service is released by its own repository: a merge to its `main` pushes its image to GHCR and tags the release,
naming the image by digest. `scripts/pin-images.ps1` (PowerShell and `gh`) reads each service's newest release and
writes its images into `compose.yaml` by those digests — never by a tag looked up in the registry, which can move;
`-WhatIf` shows what it would pin. An image built here by `compose.local.yaml` names `local` as its revision in its
`GET /version`: it comes from a working tree, not from a commit.

## The release check

Every change of the release reaches `main` by a pull request, checked before it is merged (a change of the documents
alone runs nothing; any commit can be checked by hand): the pipeline brings the platform up on the
images `compose.yaml` pins, as a server runs it, and runs the platform host's E2E suite through the edge — players
registering, chatting, playing, an admin acting, pushes and one trace across the broker. The suite is pinned by the
commit of the host that holds it (`E2E_REVISION`, which `scripts/pin-images.ps1` writes), so a release is always
checked by the suite of its time, built with the .NET SDK that commit pins.

## The services

The four services and both BFFs run as in production — `Production`, never `Development` — each with its environment
file (`environment/`, mounted as `/run/secrets/environment.json`), from an unprivileged image with no capability and a
read-only file system, on the internal network only, with 30 seconds to finish its work at a stop. Each image declares
its own health check — the process asks its own `/ready` — so `docker compose up --wait` returns once every one is
ready, and a BFF starts once the identity provider is. They reach the
identity provider by its public name, which leads to the edge inside the network too, so the tokens' issuer is one for
a browser and a service; they trust the edge alone for a client's address and scheme; each publishes its API document,
which only the edge's port for an operator routes, and none puts an exception's stack into its answer (`Diagnostics` in
each environment file). The email provider's stub runs
the Identity Service's own mappings as an image of that service. A process gets from its environment file and from
`compose.yaml` (the platform's version for the BFFs) the very keys the development stack gives it, the edge's trust the
one addition, and every one shares Production and the server's processor count — the platform host's tests check both
sides.

Every container has a memory limit, measured on the E2E suite: about 3.7 GB in all, sized for a 4 GB server, the
.NET processes for two processors.

`docker compose down` stops and removes the containers and keeps the data; `docker compose down --volumes` removes the
data too.

## The infrastructure

| Piece | Image | How it runs |
|---|---|---|
| PostgreSQL | `postgres:18.3` | The cluster as the services require it (UTF-8, the built-in `C.UTF-8` collation); one database and one user per service, the user owning only its database |
| Redis | `redis:8.6` | Password from a secret file; kept on disk in an append-only file synced every second; its memory under the container's limit (80 MB of 128), past it the keys expiring soonest go first — the cache, never a key ring |
| RabbitMQ | `rabbitmq:4.3-management` | Its own user from a secret file; a fixed node name, so its data stays its own across containers |
| Object storage | `dxflrs/garage` | Garage, S3-compatible, one node set up at start; its key from its environment file; no capability, a read-only file system |
| Seq | `datalust/seq` | The logs of every service; on the internal network alone, its viewer published by the edge; on `localhost` without a sign-in |
| Seq's setup | `datalust/seqcli` | One-shot, run on its own once the platform is up (`docker compose run --rm seq-setup`): imports Seq's signals, workspace, dashboard and retention from `config/seq` — below Information a day, Information 14 days, everything else 30 |

Every image is pinned by tag and digest, the tag being the version the services' tests and the development stack run,
and runs with the environment the development stack gives it, the credentials aside — the platform host's tests check
both. Each piece keeps its data on a named volume, mounted where its image declares its volume. PostgreSQL stops with a
fast shutdown and has 60 seconds for it.

Nothing is sent outward but what the product needs. The platform's traffic runs on the `internal` network, which has
no route out of the machine, so no piece on it can call the internet whatever its image would do by itself. Docker
publishes no port from such a network: what publishes one joins the `edge` network, which has a route out, and only
what does nothing but what this repository's files say — the edge itself and the email provider's stub, whose mappings
call nowhere. Seq, whose own settings could call out (its update checks and reports, off by default — the platform's
E2E suite reads them), stays on the internal network alone, and the edge publishes its viewer.

## The edge

nginx is the platform's one way in. It routes by host name — the player app to the user BFF and, for every path the BFF
does not own, to the player's web app (its page and files; what it tells the network of itself stays inside), the identity provider's
host to the Identity Service, the admin app to the admin BFF — and only the paths a browser needs: the API, the
avatars, the sign-in and the notification hub on the two apps; the account pages, the sign-in steps, the token and
revocation endpoints and the discovery document on the identity host. Everything else is a 404, the processes' own
`/health`, `/ready`, `/version` and API documents among them. Inside the network the identity host's name leads to the
edge as well, so a BFF or a service reaches the identity provider by the address a browser uses. On a port of its own,
5342, it publishes the log viewer for an operator on the machine, and on 5343 the processes' API documents and their
pages (`/openapi/v1.json`, `/scalar/v1`) under fixed local names: `localhost` and `admin.localhost` lead to the BFFs,
whose page calls their API with the session signed in on port 80 (a cookie does not tell ports apart), `auth.localhost`
to the Identity Service, and `chat.localhost`, `game.localhost`, `notification.localhost` to the other services, read
only.

On every answer it says `X-Robots-Tag: noindex, nofollow, noarchive, nosnippet` — nothing is indexed until the
platform opens — and what a browser keeps to: https alone once it reached a host over https, no framing by another page,
a body by its declared type only, no page's address sent to another site. A body is at most 1 MB, a slow client is cut
after 10 seconds, and one client network — an IPv4 address, an IPv6 one by its /64 — gets 30 requests a second (with
room for a burst) and 10 connections to the hub — a person never meets these limits, which sit in front of the
services' own, per account. Its log names the client's address and network and the path without its query: an emailed
link carries a token. It runs unprivileged, with no capability and a read-only file system; the host names come from its
environment and are filled into its configuration at start. `scripts/tests/edge-check.ps1` checks on the running
release what no service shows: the client's address and network it takes, the headers.

A server is reached through a Cloudflare tunnel: its connector (`cloudflared`, the profile `tunnel`, off on
`localhost`) dials Cloudflare itself, so the server opens no port, and passes the requests to the edge over TLS. The edge
believes the client's address the connector names (`CF-Connecting-IP`) from the connector's fixed address alone, and
listens with TLS where the server mounts a certificate.

## How a server differs

A server runs this same `compose.yaml` with an overlay of its own on top: the credential and environment files its
operator placed on it instead of the ones in `secrets/` and `environment/`, its own host names for the edge and its
certificate, the tunnel turned on with its token, the real email provider instead of the stub, a sign-in for the log
viewer, the memory limits. None of its values is in this repository.

## License

AGPLv3
