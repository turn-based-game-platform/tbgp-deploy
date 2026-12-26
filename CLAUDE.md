# tbgp-deploy — AI Agent Instructions

## Project Type
The platform release: a Docker Compose definition of every service and piece of infrastructure, with its configuration,
its local throwaway secrets and the release check (the platform on its released images and the platform host's E2E
suite). No service is built here — the services' images come from their own repositories' pipelines.

## Purpose
- `compose.yaml` is what ships together: at a platform tag it pins every image by digest (the bill of materials).
- It runs as it is on `localhost` (`docker compose up`) — for a reviewer, for this repository's CI and for checking a
  release before it is tagged; a server runs the same file with its own overlay (its credential and environment files,
  its limits), which lives outside this repository.
- The services run here as in production (`Production`), never in `Development`.

## Structure
```
compose.yaml                         # the platform
compose.local.yaml                   # builds the services' images from their repositories beside this one
config/postgres/initdb/              # one database + one user per service (runs on an empty volume)
config/redis/redis.conf              # behaviour; the password is included from a secret file
config/rabbitmq/10-memory.conf       # the broker's memory limit, the container's own (it does not see it)
config/rabbitmq/enabled_plugins      # the image's plugins and the shovel's: a failed message moved back from _error
config/garage/garage.toml            # the object storage's one node; its keys come from secrets/garage.env
config/seq/                          # Seq's setup: templates/ (signals, workspace, dashboard, retention) and setup.sh
config/nginx/nginx.conf              # the edge's behaviour: logs, limits, timeouts, headers, Docker's DNS
config/nginx/templates/              # its hosts and their paths; the host names filled from the environment at start
environment/                         # each process's environment file for localhost (throwaway values and keys)
secrets/                             # throwaway local credentials, one file per secret (README lists them)
scripts/pin-images.ps1               # pins each service's image by the digest its release reported, and the E2E suite
scripts/tests/pin-images-rehearsal.ps1  # its rehearsal on made-up releases, gh a stand-in - run after any change of it
scripts/tests/edge-check.ps1         # the edge's own behaviour on the running release: the client's address, network, headers
scripts/release-notes.ps1            # a platform release's page, made of this repository's files at its tag
.github/workflows/release-check.yml  # the release check: the platform on its images, the host's E2E suite through the edge
.github/workflows/release.yml        # a new signed tag gets its release page on GitHub
.github/dependabot.yml               # the actions the workflows call, pinned by commit, moved on by Dependabot
release-train.md                     # the versions of each platform release, its history, how a release is cut
.gitleaks.toml                       # the secret scanner: its own rules, the throwaway local credentials left out by path
LICENSE                              # GNU AGPL v3, as every repository of the platform
```

## Conventions
- **Images:** each pinned as `tag@sha256:digest`; the infrastructure's tag is the version the services' tests and the
  development stack run, and moves with them. Never `latest`. The services' and the email stub's images are GHCR's,
  each at the version and digest its release reported, and public: anyone pulls them with no sign-in.
  `compose.local.yaml` builds them instead
  (`tbgp-local/<name>:dev`) from the sibling repositories — a change of a service checked here before it is merged —
  the package token a BuildKit secret, each naming `local` as its revision (`GET /version`: a working tree, not a
  commit).
- **A service's release is pinned by `scripts/pin-images.ps1`,** never by hand: a service's main pipeline puts the
  annotated tag `vX.Y.Z` on its release, its message naming every image it pushed by digest (`image <name>@<digest>`,
  one line each — the Identity Service's names the email stub too); the script reads each service's newest release
  (`-Release` picks another) through `gh` and writes `<name>:<version>@<digest>` — the digest as the release reported
  it, never looked up by tag in the registry, where a tag can move. Every image of the platform's own is pinned by a
  release read in the same run — one a tag left out would keep an earlier release's digest — or it writes nothing;
  `-WhatIf` shows the pins without writing. Its rehearsal (`scripts/tests/pin-images-rehearsal.ps1`, a stand-in `gh`)
  runs after any change of it. It pins the E2E suite that checks the release the same
  way: the full hash of the platform host's newest `main` commit (`-E2ERevision` picks another) as `E2E_REVISION` in
  the release check's workflow — a release is checked by the suite of its time, and new tests reach the check only by a
  commit here, whose pull request runs them on the current images.
- **Memory:** every container has a `mem_limit`, measured on the E2E suite (the peak under it, never a restart); a
  server's overlay changes one only when its server differs. The .NET runtime keeps its heap under the limit by itself
  and is told two processors (`DOTNET_PROCESSOR_COUNT`, the server's); RabbitMQ and Redis do not see the limit, so
  `config/rabbitmq/10-memory.conf` tells RabbitMQ the same value, and `config/redis/redis.conf` keeps Redis's data under
  two thirds of it (`maxmemory`; past it the keys that expire soonest go — the services' cache —, never one without an
  expiry); the platform host's consistency checks hold both to their containers' limits.
- **A container that needs no privilege of its own** — the .NET processes, the object storage, the edge, the tunnel's
  connector, the email stub, Seq's setup — takes the `x-hardening` anchor: no capability, a read-only file system, no
  new privileges; what it must write goes to a tmpfs of its own.
- **The .NET processes** share the `x-dotnet` anchor (on `x-hardening`): `Production` and two processors
  (`x-dotnet-environment`), their environment file as the secret `environment.json` (`/run/secrets/environment.json`),
  `/tmp` in memory, `internal` only, 30 seconds at a stop. A merge is shallow: a service that sets variables
  of its own replaces the shared environment whole, so it merges `*dotnet-environment` in again (the platform host's
  tests fail otherwise). An environment file holds what a deployment's environment holds — addresses, connection
  strings, secrets, keys — and nothing of the behaviour, with two named exceptions, both the Identity Service's and both
  the development stack's too: its attempt limits per address are lifted, since every local player comes from one
  address, and its access tokens live 75 seconds, not 5 minutes, so the E2E suite can wait one out and see the BFF renew
  it (the platform host's tests hold the value to the one the suite waits out). A server's overlay keeps neither.
- **The platform's version** is the release's: one line, `x-platform-version`, which both BFFs get as
  `Platform__Version` (in `compose.yaml`, not in an environment file — a server's overlay replaces those, and the
  version is no deployment's). It changes only when the owner cuts a platform release: with `release-train.md`, the
  `CHANGELOG.md` section and the signed tag `platform-vX.Y.Z` — no BFF is released for it. The cut puts the same tag,
  signed by the same key, in every product repository: each service's and BFF's on its pinned release, the platform
  host's on the pinned E2E commit — one run of the owner's cut script, outside this repository, the key never leaving
  the owner's machine. The tag's push publishes the release's page (`release.yml`, `scripts/release-notes.ps1`): the
  section's head — the text before its first subsection — is the page's head, so it says what is new in plain words for
  a person; then what ships together, each component linked to its own release, what checked it, how to run it, and the
  section's subsections folded. The page names nothing outside the public product: no private repository, server,
  domain, brand or document of the owner's — a mechanism is told in general words.
- **Credentials and secrets:** files, mounted as Compose secrets (`/run/secrets/…` or the path an image reads) — never
  an environment value on a command line or in the compose file. The one exception is Garage, which reads its key
  from its environment only: an environment file (`secrets/garage.env`, `env_file`). The local ones in `secrets/` are
  throwaway and committed; a real secret never enters this repository.
- **Data:** a named volume per piece, mounted at the folder its image declares its volume (mounted elsewhere, every
  start leaves an anonymous volume behind). An image that runs as root and has nothing to drop to (Garage) runs with no
  capability, a read-only file system and no new privileges.
- **The object storage's key creates no bucket once the platform is up:** each service makes its own bucket at start
  with the key Garage sets up; then Garage's own CLI in its container takes the key's right to create buckets
  (`docker compose exec -T storage /garage key deny --create-bucket 'default access key'`) — a deploy, the release check
  and the local script run it; the right stays taken across restarts, and the key reaches the buckets made by then
  alone. A second service with a bucket gets a key of its own then.
- **Networks:** `internal` (`internal: true` — no route out of the machine) carries the platform's own traffic. Docker
  publishes no port from an internal network, so what publishes one joins `edge`, which has a route out — and only
  what does nothing but what this repository's files say may: nginx (its configuration names only the platform's own
  containers), the email provider's stub (it answers by its mappings, which the Identity Service's tests keep free
  of a proxy or a webhook) and, where a deployment runs it, the tunnel's connector (it dials Cloudflare alone). `edge`
  has a fixed range (`10.89.1.0/24`), so the connector has a fixed address. Anything whose own settings could call out (Seq: its update checks and reports, kept in its
  data with its vendor's defaults) stays on `internal` alone, and the edge publishes it; its health is checked (its own
  `/health`), while the processes start on its start alone — a log viewer's outage keeps nothing down; the platform host's E2E suite
  reads Seq's settings besides, for the local stack, where no network holds it in.
- **The log viewer is set up as code:** `seq-setup`, a one-shot container (seqcli, as Seq's user `seq`, which owns its
  data folder; the profile `setup`, so `up` never starts it), runs `config/seq/setup.sh` once Seq is healthy, run on its
  own after `up` — `docker compose run --rm seq-setup`, by a deploy and the release check: `up --wait` takes a one-shot
  container's end by its timing (Compose 5.8 fails the whole start on one that ends at once, 5.7 counts even a failure
  as done), and the run's own exit code is the answer. It imports `config/seq/templates` —
  Seq's signals by service, layer, kind and level (a service's finds its spans too; every span — Seq's own `Spans`,
  which no template repeats: a title given twice is two signals), the workspace,
  the dashboards `Platform` (the lines) and `Load` (the processes' metrics), the retention (below Information a day,
  Information and a span that ended well 14 days, everything else 30 — never past 30: the client's address is in the
  request lines; the metrics 14 days) — and removes a retention policy made by hand. The processes ship their spans and
  metrics to the same Seq (`Telemetry:Endpoint` in each environment file, its OpenTelemetry endpoint `/ingest/otlp`). seqcli's state, which entity each template made, lives in
  Seq's data (`/data/setup`), so an import again updates and never duplicates; a template's file name is its identity
  there — renamed, it makes a new entity, and what a template no longer there made (removed or renamed) the setup
  removes. Where Seq asks for a sign-in, the setup makes its API key once with the
  secret `seq-admin-password` — empty here, a server's overlay gives its file, as for every secret — and keeps the token
  Seq made beside the state. The release check runs it twice; the platform host's E2E suite reads the result from Seq.
  The platform host's AppHost mounts this folder and runs the same at its every start.
- **Published ports:** only on `127.0.0.1`, and only what a person or a test on this machine needs: the edge publishes
  the platform (port 80), the log viewer (Seq, 5342 — a server of its own in `nginx.conf`, no limits) and the processes'
  API documents and their pages (5343 — `templates/api-documents.conf.template`, no limits: each process under a host
  of its own, the BFFs' with their `/api`, so a BFF's page calls it with the session signed in on port 80), the email
  provider's stub its journal (5400 — the E2E suite reads it).
- **The edge:** nginx routes by host name (`PLATFORM_HOST`, `AUTH_HOST`, `ADMIN_HOST` — localhost names here, a
  server's own in its overlay) and only the paths a browser needs; any other path is a 404 — a new published path is
  added to `platform.conf.template` by name, never by opening a prefix. Upstreams are named through variables, so
  Docker's DNS is asked at request time. Inside `internal` it holds the fixed address `10.89.0.10` (the services trust
  it for the client's address and scheme) and the identity host's name as an alias. Its logs never quote a query: the
  access log writes the path alone (with the client's address and network), the error log only the critical. Its
  limits count a client's network — an IPv4 address, an IPv6 one by its /64, as the services count it. Every answer
  carries `X-Robots-Tag`, `Strict-Transport-Security`, `frame-ancestors 'none'`, `nosniff` and `Referrer-Policy`.
  `scripts/tests/edge-check.ps1` holds what no service shows — the client's address and network the edge takes, the
  headers — on the running release; the release check runs it.
- **The player's web app** (`user-web-app`, released by `tbgp-frontend`) gets every path of the player app's host that
  names no route of the user BFF: its page, its files, its 404s. `/health`, `/ready` and `/version` it answers inside
  alone — the edge refuses them by name —, since a server's deploy asks each image of the platform's own for the last two
  and returns to the release before when one does not answer; the release check asks the same. Its page's own policy is
  passed on beside the edge's.
- **The way in on a server — a Cloudflare tunnel:** `cloudflared` (the profile `tunnel`, off here; its token the secret
  `tunnel-token`, empty here) dials Cloudflare, so the machine opens no port, and passes the requests to the edge over
  TLS. It holds the fixed address `10.89.1.20` on `edge`, the one address the edge believes a client's address from
  (`CF-Connecting-IP`) — from anyone else the header changes nothing. Where a deployment mounts `/etc/nginx/tls`, each
  host listens with TLS too (`tls/host.conf`: port 443 and the certificate; `tls/default-server.conf`: 443 by default,
  refusing another name's handshake); here the folder is not there and the edge is plain http. The tunnel's routes, its
  DNS names and the zone's settings live at Cloudflare and are set as code outside this repository.
- **The API documents' port (5343)** routes by fixed local names (`localhost`, `admin.localhost`, `auth.localhost`,
  `chat.localhost`, …) whatever names the platform serves, so an operator's tunnel reaches it on a server too; a BFF's
  page calls its API only where the platform's names are those (here) — on a server the session is the domain's.
- **Shutdown:** PostgreSQL by `SIGINT` (a fast shutdown) with 60 s; a container that must finish its work gets its own
  `stop_grace_period`.
- **Line endings:** LF everywhere (`.gitattributes`) — Docker mounts the working tree's files as they are; a
  PowerShell script, which runs on Windows, keeps CRLF.
- **Never in this repository:** a domain, a server's address, the brand, a real secret.

## Checking a change
```
docker compose config --quiet
docker compose up -d --wait                       # the released images, public, with no sign-in
NUGET_TOKEN=<token> docker compose -f compose.yaml -f compose.local.yaml up -d --build --wait   # a service's change
docker compose run --rm seq-setup                 # Seq's setup, as a deploy runs it
docker compose down --volumes
```
Build the overlay's images one at a time (`docker compose … build <service>`): its seven builds at once (six .NET and
the email stub's) can take Docker Desktop's engine down. Each .NET image declares its own health check — the process run with `--healthcheck`
asks its own `/ready` (the image has no shell for anything else) — so `--wait` returns once every container is ready,
and a BFF starts once the identity provider is.
Then the E2E suite of the platform host through the edge (its `E2E_*` addresses: `http://localhost`,
`http://admin.localhost`, `http://auth.localhost`, the stub `http://localhost:5400`, Seq `http://localhost:5342`, the API
documents' port `http://localhost:5343`).

## The release check (CI)
`.github/workflows/release-check.yml` runs on every pull request to `develop` or `main` (a change of the documents alone —
`*.md`, `.github/assets/`, `LICENSE` — runs nothing), on every push to `main` whatever it changed (a platform is cut on
a commit of `main`, and the owner's cut script signs only one whose own run passed) and by hand: on the runner it brings the platform up
as `compose.yaml` pins it (`up --wait`), runs Seq's setup twice, as a deploy runs it, checks out the platform host at
`E2E_REVISION`, builds its E2E suite (a black
box — no project reference, packages of nuget.org) with the SDK the host's `global.json` names — built and run from the
host's folder, since `dotnet` looks for that file from the folder it runs in and the runner carries newer SDKs — and
runs it through the edge; on a failure it prints the containers'
state and logs; it always ends with `down --volumes`. The images and the host are public, so the run takes neither with a
token of its own. The services' scenario matrix is not run here — it reads each process's document on the process's own port, which
only the local stack publishes (here the edge's port for an operator routes the documents, and no process puts an
exception's stack into its answer: `Diagnostics:StackTraces` off in every environment file); the local stack runs it.
A job of its own beside it, `actionlint`, reads the workflows here (with shellcheck over their scripts, its image pinned
by digest): the release's page is made only at a signed tag, so a mistake in its workflow would otherwise show at a cut.
The cut script asks for the job `e2e` alone.
Every action a workflow here calls is pinned by its commit, its version in a comment, which Dependabot moves on.

The platform host's `ComposeSyncTests` hold this repository to the development stack (its AppHost), with no stack
running: the infrastructure's images at the AppHost's tags and with its environment, key and value (the credentials
aside — files here, throwaway variables there), and each process with the very keys the AppHost gives it, from its
environment file and its variables here together, none given by both — only the edge's trust (`ForwardedHeaders`) is
the release's alone — none outside a section, and the shared .NET environment on every one. A key or a variable added
here or removed is added or removed in the AppHost too.

## Commits
- Works by `feature/mvp` and a pull request to `develop`, then one from `develop` to `main` (a ruleset takes no other
  way in; a platform's cut is made on `main`): the release check runs on each pull request, and the owner merges it
  green — the check is not required, since a change of the documents alone runs none and a required one that never runs
  would hold such a pull request. `type(scope):
  description`, single line, no body, no co-author. Scope = the area: `compose`, `config`, `secrets`, `scripts`, `workflows`, `readme`, `claude`, `changelog`,
  `release`, `license`, `deps`.
