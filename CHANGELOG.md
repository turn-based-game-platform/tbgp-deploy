# Changelog

All notable changes to the platform release are documented here: what ships together and how it runs.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). A platform version is the set of
service versions that ship together, cut as a tag of this repository.

## [Unreleased]

### Added

- **The player's web app ships with the platform:** its image beside the services', and the edge gives it every path of
  the player app's host that is not the gateway's — but `/health`, `/ready` and `/version`, kept inside.
- **The release check opens the web app in a real browser** through the edge, by the app's own tests of the very commit
  its image was built from, and asks every image of the platform's own for its readiness and its version, as a server's
  deploy does.

### Changed

- **Changes come in by `develop`:** a feature branch's pull request goes to `develop`, then one from `develop` to
  `main`, where a platform is cut; the release check runs on both.
- **Every push to `main` runs the release check,** whatever it changed: a platform is cut on a commit of `main`, and
  only one whose own run passed is signed.
- **The release check reads the workflows too** (actionlint, with shellcheck over their scripts): the release's page is
  made only at a signed tag, so a mistake in its workflow showed at a cut.

### Fixed

- A platform release's page says the images pull with no sign-in: its "Run it" still asked for `docker login` with a
  token, as while the repositories were private.

### Security

- **The workflows call every action by its commit**, not by a tag its author could move to other code, its version in
  a comment; Dependabot proposes the next one by a pull request (`.github/dependabot.yml`).

## [0.4.6] - 2026-12-19

**A security release: the platform on .NET 10.0.16, with lighter images and a quieter server.**

- **Every service on .NET's servicing release 10.0.16,** which closes a denial of service (CVE-2026-128145): identity
  0.9.1, chat 0.8.1, game 0.9.1, notification 0.10.1, both BFFs 0.9.1, on the platform's libraries 1.39.2.
- **Each image holds its own platform's files alone,** the identity service's about a third of its size before.

### Changed

- The repositories and the services' images are public now: the release check takes the platform host's E2E suite and
  the images with no token of its own — no GitHub App, no sign-in to GHCR — and running the platform here needs no
  sign-in either. The README tells how to build a service from source.
- **The object storage writes no line per health probe:** its two modules a probe goes through log at Warning, the rest
  of its lines as before, without colour codes - four lines every five seconds made nearly all of a server's journal.
- **The infrastructure's health is asked every 5 seconds while a container starts and every 30 after** (one shared
  setting, three failures in a row for unhealthy), not every 5 seconds all the time.
- **The log viewer gets no swap beyond its memory limit,** as its vendor advises for Docker.

## [0.4.5] - 2026-12-08

**The foundation's audit, last part: the platform run and watched as in production.**

- **Every request seen whole:** each service ships its traces and metrics to the log viewer — a request shows as the
  steps it took, through the services, the database and the message bus — and a dashboard shows each process's load.
- **The log viewer set up as code:** its views, dashboards and how long it keeps a line come with the release, the same
  locally and on a server.
- **A way in from the internet, closed for now:** the platform sits behind a tunnel, its server opening no port; the
  edge takes the client's real address from the tunnel alone, counts its limits by the client's network and tells a
  browser what it may do with every answer. Until the player app's first release only the owner gets in.
- **The API document readable and alike in every service,** for an operator on the machine alone.
- **A failed message can be moved back** to its consumer and is handled once.

Everyone signs in again once after this release. Identity 0.9.0, chat 0.8.0, game 0.9.0, notification 0.10.0, user-bff
0.9.0, admin-bff 0.9.0; libraries 1.39.1, contracts 1.4.0; checked by the platform host's E2E suite at `d5e41c0`.

### Added

- **A way in through a Cloudflare tunnel, where a deployment runs one:** the tunnel's connector (`cloudflared`, the
  profile `tunnel`, its token a file) dials Cloudflare itself, so the machine opens no port, and passes the requests to
  the edge over TLS. The edge takes the client's address from the connector alone (`CF-Connecting-IP`, believed from its
  fixed address on the edge network) - its log, its limits and the services see the client, not the tunnel; and it
  listens with TLS where a deployment mounts a certificate (`/etc/nginx/tls`), plain http on localhost as before. Off
  on localhost.
- **The edge's limits count a client's network:** an IPv4 address, an IPv6 one by its /64, as the services count it -
  one household or phone holds a whole /64. The access log names the network beside the address.
- **What every answer tells a browser:** https alone once it reached a host over https (`Strict-Transport-Security`),
  no framing by another page (`frame-ancestors 'none'`), a body by its declared type only (`nosniff`, once), no page's
  address sent to another site (`Referrer-Policy: same-origin`).
- **The edge's own behaviour is checked** (`scripts/tests/edge-check.ps1`, the release check runs it): whose address it
  takes, the network it counts, the headers every answer carries.

- **The processes' API documents, for an operator on the machine:** each process publishes its document and the page
  that reads it (`Diagnostics:ApiDocument` on in each environment file; an exception's stack stays out of its answers),
  and the edge routes them on a port of its own, 5343, on the loopback alone — the platform's port routes none of them.
  Each process under a host of its own: `localhost` and `admin.localhost` lead to the BFFs, whose page calls their API
  with the session signed in on port 80; `auth.localhost`, `chat.localhost`, `game.localhost`, `notification.localhost`
  to the services, read only — these local names whatever names the platform serves, so an operator's tunnel reaches
  them on a server too (there the page only reads: the session is the domain's, over https). The release check's E2E
  suite holds both sides (`E2E_API_DOCUMENTS`).
- **The log viewer's health is checked:** Seq answers its own health endpoint, so `up --wait` and a deploy see whether
  the logs are taken; the processes still start on its start alone — their Seq sink keeps the first lines and sends
  them once it answers, and the platform does not wait on its log viewer.
- **The log viewer is set up as code** (`config/seq`): once the platform is up, a one-shot container run on its own
  (`docker compose run --rm seq-setup` — never by `up`, whose `--wait` takes a one-shot's end by its timing) imports
  Seq's signals — by service, by layer (the platform's code, its libraries, the database,
  the bus, the proxy, the identity provider, the scheduler), by kind (requests, slow ones, server errors, consumed
  messages, the bus's failures, business lines, scheduled jobs), by level —, a workspace and a dashboard, and how long
  it keeps a line: below Information a day, Information 14 days (the request lines, the client's address among them),
  everything else 30 days; a retention policy made by hand is removed. An import again updates what the last one made
  and never makes a second: its state lives in Seq's own data; what a template no longer there made — removed or
  renamed — it removes. Where Seq asks for a sign-in, the setup makes its API key
  once with the administrator's password given to it, and Seq makes the token. The release check runs it twice, and
  the E2E suite reads the result from Seq.

- **The processes' spans and metrics go to the log viewer** (`Telemetry:Endpoint` in each environment file — Seq's
  OpenTelemetry endpoint): a request is a trace of its steps — its calls, its database commands, the messages it sent
  and their consumption —, and the processes' load is a dashboard of its own, `Load` (memory, processor time, requests
  and their mean time, garbage collections, each by process). A span that ended well is kept as long as an Information
  line (14 days), a failed one 30 days, the metrics 14 days; each service's signal finds its spans too, and Seq's own
  signal `Spans` all of them. A process ships them once it runs on the platform's libraries that do.

- **The object storage's key creates no bucket once the platform is up:** each service still makes its own bucket at
  start; then Garage's own CLI takes the key's right to create buckets (`/garage key deny --create-bucket 'default
  access key'`), and it stays taken across the storage's restarts — the key reaches the buckets made by then alone. A
  deploy does it and says so; the release check does it and reads Garage's account of the key.
- **`scripts/pin-images.ps1` refuses an incomplete release:** a service's tag that names fewer images than the release
  runs left an image pinned by an earlier release at its old digest — beside a newer service — where only an image with
  no digest at all was refused. Every image of the platform's own is now one a release read in the same run names. Its
  rehearsal, `scripts/tests/pin-images-rehearsal.ps1`, runs it on made-up releases with a stand-in `gh`.

- **A failed message can be moved back:** RabbitMQ runs its image's plugins and the shovel's
  (`config/rabbitmq/enabled_plugins`), so an operator moves a message its consumer failed past every retry from its
  `_error` queue back to the consumer ("Move messages" of the management UI), with its id and headers.

- **How it fits together, in one picture:** the README shows the platform's container diagram in the C4 style, light
  and dark (`.github/assets/architecture-*.svg`) — every process and store, and what passes between them: the calls,
  the BFFs' sessions and the services' cache in Redis, the events and who takes each.

### Changed

- **The services' releases are pinned:** identity 0.9.0 (and the email provider's stub at its version), chat 0.8.0,
  game 0.9.0, notification 0.10.0, user-bff 0.9.0, admin-bff 0.9.0 — each image by the digest its release tag names;
  the E2E suite at the platform host's `d5e41c0`.

### Fixed

- **Redis keeps under its container's limit:** it did not see the limit (128 MB), and told none it would have grown
  until the kernel killed it, the sessions with it. It keeps its data under 80 MB (room left for the fork that rewrites
  its append-only file), and past it sheds the keys that expire soonest — the services' cache — never one without an
  expiry (a BFF's key ring). The platform host's consistency checks hold Redis's and RabbitMQ's memory to their
  containers' limits.

## [0.4.4] - 2026-12-02

**The foundation's audit, third part: an account's security, and the API described whole.**

- **Passwords done right:** 16 characters and more, not an obvious one, with a random one suggested on the page; a
  player changes the password, and a forgotten one is reset by an emailed link.
- **The e-mail address changes, and comes back:** a player changes it by a link sent to the new address; the previous
  one is told, and can take the account back for a week.
- **Passkeys:** any account adds one and signs in with it, no address or password typed. The admin app takes a passkey
  alone, a sign-in made anew each time, and keeps a session eight hours at most.
- **Guessing a password locks out only the guesser:** wrong passwords lock an account for the network they came from,
  never for its owner elsewhere.
- **Nothing tells which addresses are taken,** and an account nobody confirmed is gone after a week.
- **The API described whole:** every answer of every route typed in the API document; a number is only a number.

Everyone signs in again once after this release. Identity 0.8.0, chat 0.7.0, game 0.8.0, notification 0.9.0, user-bff
0.8.0, admin-bff 0.8.0; libraries 1.34.0, contracts 1.3.0; checked by the platform host's E2E suite at `4b777e6`.

### Changed

- **The services' releases are pinned:** identity 0.8.0 (and the email provider's stub at its version), chat 0.7.0,
  game 0.8.0, notification 0.9.0, user-bff 0.8.0, admin-bff 0.8.0 — each image by the digest its release tag names; the
  E2E suite at the platform host's `4b777e6`.
- **The local owner's password is 16 characters and more** (`local-dev-passphrase`, the identity provider's environment
  file), as a password now must be.
- **The identity provider's environment file no longer names its email template** (`Resend:ConfirmationTemplateId`):
  the templates are the provider's own setting.
- **The edge serves the account pages' script** (`/account.js` on the identity provider's host): the registration page
  suggests a random password.
- **The edge serves the password page** (`/account/password` on the identity provider's host): a player signed in
  there changes the password.
- **The edge serves the password reset's pages** (`/forgot-password`, `/forgot-password/sent`, `/reset-password` on the
  identity provider's host): a forgotten password is reset by an emailed link.
- **The edge serves the e-mail change's pages** (`/account/email`, `/account/email/confirm` on the identity provider's
  host): a player signed in there changes the address by a link sent to the new one.
- **The edge serves the account's security page** (`/account/security` and its passkeys' paths on the identity
  provider's host): a player signed in there adds and removes passkeys, each by an emailed link.
- **The edge serves the sign-in with a passkey** (`/login/passkey`, `/login/passkey/request-options` on the identity
  provider's host).
- **The edge serves the way back of an e-mail change** (`/restore-email` on the identity provider's host): the link of
  the notice to the previous address gives it back.
- **Every process says it shows a developer nothing** (`Diagnostics:ApiDocument`, `Diagnostics:StackTraces` — `false` in
  each environment file): the processes now decide the API document and an error's stack by setting, not by their
  environment's name; the development stack turns both on.

## [0.4.3] - 2026-11-30

**The foundation's audit, second part: a player's name and a player's access, done right.**

- **A unique nickname and an optional display name:** the name a player is known by is theirs alone; their own name
  may be written in any language. A player is one id everywhere on the platform.
- **Access taken away ends at once:** a ban, a closed account or an admin's rights taken end the account's sessions and
  live connections the moment it happens, and a banned player is told why first.
- **Signing out really signs out:** the next sign-in in the same browser asks for the password again.
- **A refused sign-in says why:** a player who is no admin is sent back to the admin app with the reason, not a bare
  error page.
- **An expired sign-in token is refused within half a minute,** not five.

Everyone signs in again once after this release. Identity 0.7.0, chat 0.6.1, game 0.7.1, notification 0.8.0, user-bff
0.7.0, admin-bff 0.7.0; libraries 1.33.0, contracts 1.2.0; checked by the platform host's E2E suite at `4ee1b2c`.

### Changed

- **The services' releases are pinned:** identity 0.7.0 (and the email provider's stub at its version), chat 0.6.1,
  game 0.7.1, notification 0.8.0, user-bff 0.7.0, admin-bff 0.7.0 — each image by the digest its release tag names; the
  E2E suite at the platform host's `4ee1b2c`.
- **Ready for ending an account's access at once and for signing out at the identity provider:** both BFFs' environments
  name the broker and the address the identity provider sends the browser back to once it ended its sign-in
  (`Bff:PostLogoutRedirectUri`), the identity provider's clients name the same addresses, and the BFFs wait for the
  broker. The edge routes the BFFs' `/signout-callback-oidc` and the identity provider's `/connect/endsession`, and no
  longer the identity provider's own `/logout`, which is gone.
- **Access tokens live 75 seconds on localhost** (the identity provider's environment file; a server keeps the 5
  minutes): long enough for the BFFs' refresh window, short enough for the release check's E2E run to see a session
  outlive its token.

## [0.4.2] - 2026-11-27

**The foundation's audit, first part: every service renewed on the platform's libraries and held to one set of checks.**

- **Nothing is open by mistake:** every route of every service needs a signed-in caller unless it is declared open,
  and a game, a conversation, an invitation or a profile that is missing or not yours answers the same "not found" — a
  stranger learns nothing from it.
- **A request's size is bounded everywhere:** 64 KB unless a route needs more (an avatar, an email template), refused
  as it is read.
- **Players see the current state:** a game board or a profile is never served from before its last change.
- **A game keeps only what its rules understand:** a move carrying anything beyond its game's rules is refused, and the
  record of a game holds the move as the game read it.
- **Every change of a service is checked by one set of rules:** the analyzers as errors, the banned shortcuts, the
  boundaries between a service's layers, vulnerable packages, and a secret scanner over every pull request.

Identity 0.6.0, chat 0.6.0, game 0.7.0, notification 0.7.0, user-bff 0.6.0, admin-bff 0.6.0; libraries 1.30.0,
contracts 1.1.0; checked by the platform host's E2E suite at `1a7dc00`.

### Added

- **A release page on GitHub for every platform release** (`.github/workflows/release.yml`, `scripts/release-notes.ps1`):
  at a new tag, the release's section of this changelog — its head in plain words —, what ships together (each
  component linked to its own release), what checked it and how to run it, then everything in the release. It is made
  of this repository's files at the tag alone, and stops rather than publish a page with a hole in it.

### Changed

- **The services' releases are pinned:** identity 0.6.0 (and the email provider's stub at its version), chat 0.6.0,
  game 0.7.0, notification 0.7.0, user-bff 0.6.0, admin-bff 0.6.0 — each image by the digest its release tag names; the
  E2E suite at the platform host's `1a7dc00`.
- **The release check builds the E2E suite with the .NET SDK the platform host pins** (its `global.json`), building and
  running it from the host's folder: the runner image carries a newer SDK, which a build from elsewhere would take.
- **The 0.4.1 section opens with what is new in plain words**, for its release page; what it records is unchanged.
- **The platform's tag is signed in every product repository**, not only here (it was to be annotated elsewhere):
  each service's and BFF's on its pinned release, the platform host's on the E2E commit, all by the owner's key in one
  run of the cut script, which reads where each goes from the release itself — `compose.yaml`'s digests, which the
  service's own version tag must name, and the release check's E2E commit — and pushes this repository's tag last.
  0.4.1 is marked so.

## [0.4.1] - 2026-11-24

**The delivery: the platform runs from its released images, on any machine with Docker.**

- **One command brings it all up** — the four services, both gateways, the database, the cache, the message broker,
  the object storage, the log viewer and the edge proxy: `docker compose up`, no SDK, no setup.
- **Every piece is a released image, pinned by its digest:** what was checked is exactly what runs, on a reviewer's
  machine and on a server alike.
- **A server deploys a new release by itself** — only a release tag signed by the owner's key, every service checked to
  answer with its version, the release before brought back if a check fails.
- **Every change of the release is checked end to end before it is merged:** the platform on its images, players
  registering, chatting and playing through the edge.
- **Built to run in production:** every container with a memory limit; every service with a health check, without
  privileges, on a read-only file system; the platform on a network with no route out of the machine.

Identity 0.5.0, chat 0.5.0, game 0.6.0, notification 0.6.0, user-bff 0.5.0, admin-bff 0.5.0; libraries 1.27.0,
contracts 1.1.0; checked by the platform host's E2E suite at `9b8054a`.

### Added

- **The platform's infrastructure in `compose.yaml`**, each image pinned by tag and digest — the versions the services'
  tests and the development stack run:
  - PostgreSQL 18.3 with the cluster the services require (UTF-8, the built-in `C.UTF-8` collation, SCRAM passwords);
    one database and one user per service, the user owning its database and refused by every other; a fast shutdown
    with 60 seconds for it;
  - Redis 8.6 with a password and an append-only file synced every second, so the BFFs' sessions and key rings survive
    a restart or a crash, losing at most the last second;
  - RabbitMQ 4.3 with its own user and a fixed node name — the local stack's — so its data stays its own across
    containers;
  - Garage, the S3-compatible object storage (MinIO is no longer maintained): one node set up at start, its key from its
    environment file, no capability, a read-only file system, no new privileges;
  - Seq, the log viewer, on the internal network alone; the edge publishes it on this machine's loopback only.

  Each runs with the very environment the development stack gives it, the credentials aside (files here, throwaway
  variables there), which the platform host's tests check.
- **The edge, nginx 1.30, unprivileged** — the one way into the platform, on this machine's loopback: the player app on
  `localhost`, the identity provider on `auth.localhost`, the admin app on `admin.localhost`, each routed to its BFF or
  service, and only the paths a browser needs; everything else is a 404, the processes' own `/health`, `/ready`,
  `/version` and API documents among them. The host names come from the environment, so a server sets its own; inside
  the network the identity host's name leads to the edge too. Every answer says `X-Robots-Tag: noindex, nofollow,
  noarchive, nosnippet`. A body is at most 1 MB, a slow client is cut after 10 seconds, one address gets 30 requests a
  second (with a burst of 200) and 10 hub connections. No log quotes a query — an emailed link carries a token: the
  access log writes the path and the upstream, the error log only the critical. No capability, a read-only file
  system, no new privileges. On a port of its own (5342) it publishes the log viewer, for an operator on the machine.
- **The four services and both BFFs, in Production** — never Development — each with its environment file
  (`environment/`, mounted as `/run/secrets/environment.json`: addresses, connection strings, the throwaway secrets
  and keys of `localhost`), an unprivileged image with no capability and a read-only file system, the internal network
  only, 30 seconds at a stop. They reach the identity provider by its public name, which leads to the edge inside the
  network, so a browser and a service see one issuer; they believe a client's address and scheme from the edge alone.
  The edge listens on port 80 inside the network as outside it. The email provider's stub is an image of the Identity
  Service's mappings, its journal on this machine's port 5400. `compose.local.yaml` builds their images from their
  repositories beside this one instead, to check a change of a service here before it is merged; the E2E suite of the
  platform host runs green through the edge. An environment file holds the very keys the development stack gives its process — the
  edge's trust (`ForwardedHeaders`) the one addition — which the platform host's tests check both ways.
- **A memory limit on every container**, measured on the E2E suite through the edge — the services 256 MB, the
  Identity Service 384 (it re-encodes avatars), PostgreSQL 512, RabbitMQ 512, Redis 128, Garage 128, Seq 768, nginx 64
  (about 3.7 GB in all, for a 4 GB server; the peak of the run was about 1.4 GB), with no restart under them. The .NET
  processes size themselves for two processors; RabbitMQ, which does not see a container's limit, is told it, so its
  own flow control starts before the limit would stop it.
- Every credential is a file mounted as a Compose secret; the throwaway local ones are in `secrets/`.
- **Nothing is sent outward but what the product needs:** the infrastructure and the services sit on a network with no
  route out of the machine (`internal`). Only what publishes a port joins the `edge` network, and only what does nothing
  but what this repository's files say: the edge itself and the email provider's stub, whose mappings call nowhere.
  Seq, whose own settings could call out (its update checks and reports — off by default, which the platform host's E2E
  suite reads), stays on the internal network alone, and the edge publishes its viewer.
- **The platform's version lives here** — one line of `compose.yaml`, `x-platform-version` (0.4.1, this release), which
  both BFFs get as `Platform__Version` and report: the player app in its corner, the admin app in its systems overview.
  It is the release's, not a BFF's: it is cut with this repository's tag, and no BFF is released for it any more. What
  every .NET process shares (Production, two processors) is an anchor of its own, which a service that sets variables
  of its own merges in again — a merge replaces a service's environment whole.
- **`release-train.md`** — the versions each platform release ships, the history of the releases since 0.1.0 and how a
  release is cut: the services released, their digests and the platform's version in `compose.yaml`, this file and the
  changelog in one commit, a signed tag `platform-vX.Y.Z` — the same tag name, annotated, marking the release in every
  product repository.
- **`LICENSE`** — GNU AGPL v3, as every repository of the platform.
- **`.gitleaks.toml`** — the secret scanner's own rules, with the throwaway credentials and keys of localhost
  (`secrets/`, `environment/`) left out by path: they are committed on purpose, and nothing else is let through.
- **`scripts/pin-images.ps1`** pins a release's images: from each service's newest release tag (or the one asked for),
  whose message names every image the service's pipeline pushed by digest, it writes each image into `compose.yaml` as
  `<name>:<version>@<digest>` — the digest as the release reported it, not a tag looked up in the registry, which can
  move. It writes nothing unless every image of the platform's own ends up pinned; `-WhatIf` shows the pins.
- **An image `compose.local.yaml` builds names `local` as its revision** in its `GET /version`: it comes from a working
  tree, not from a commit. The build was given no revision and asked git, which its context lacks — a warning in the
  build's output (MSB3073) and no revision at all.
- **The services' releases are pinned:** identity 0.5.0 (and the email provider's stub at its version), chat 0.5.0,
  game 0.6.0, notification 0.6.0, user-bff 0.5.0, admin-bff 0.5.0 — each image by the digest its release tag names. The
  platform runs on them as it is; the images are private while their repositories are, so pulling them takes
  `docker login ghcr.io` with a token that may read packages.
- **Docker knows when a service is ready:** each service's image declares its own health check — the process run with
  `--healthcheck` asks its own `/ready` — so `docker compose up --wait` returns once every container is ready, and both
  BFFs start once the identity provider is healthy, not merely started. A service that crashes and restarts makes
  `up --wait` fail, naming it; before, it was reported running.
- **The release checks itself** (`.github/workflows/release-check.yml`): every pull request to `main` — a change of the
  documents alone runs nothing — and a run by hand bring the platform up on the runner on the images `compose.yaml` pins and runs the platform host's E2E suite through
  the edge; a failure prints the containers' state and logs. The images come from GHCR with the run's own token, the
  host with an hour's token of a GitHub App that may read it alone.
- **The E2E suite is pinned with the release:** `scripts/pin-images.ps1` writes the platform host's commit whose suite
  checks the release (`E2E_REVISION`, its newest `main` by default), beside the images — a release is checked by the
  suite of its time, and new tests reach the check by a commit here.

### Fixed

- **A server's overlay can leave the email provider's stub out:** the Identity Service waited for the stub as a
  dependency that had to exist, so an overlay switching the stub off by a profile made the whole project invalid
  (`depends on undefined service`). The dependency is no longer required — waited for where the stub runs, skipped
  where it does not.
