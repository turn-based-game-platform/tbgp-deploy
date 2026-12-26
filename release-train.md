# Release train

> The platform's bill of materials: which service, library and contracts versions ship together as one platform
> release. The release itself is `compose.yaml` at a platform tag of this repository — every image pinned by digest;
> this file records the versions and their history. The **live** versions are each process's `GET /version`, gathered
> by the admin BFF at `GET /api/admin/systems`.

## Current release — platform 0.4.6 (2026-12-19)

| Component | Version | Where the version lives |
|---|---|---|
| **Platform** (the bundle) | **0.4.6** | `x-platform-version` in `compose.yaml`, which both BFFs get as `Platform__Version`, + this file + the tag `platform-vX.Y.Z`, signed by the owner's key, in this repository and in every product repository (0.4.0 and earlier were cut before this repository: their tags are not here) |
| identity-service | **0.9.1** | `<VersionPrefix>` in its `Directory.Build.props` + its `CHANGELOG.md` + the git tag `vX.Y.Z` on the merge commit in `main`, naming the image digest (the main pipeline puts it) |
| chat-service | **0.8.1** | same |
| game-service | **0.9.1** | same |
| notification-service | **0.10.1** | same |
| user-bff | **0.9.1** | same |
| admin-bff | **0.9.1** | same |
| **Platform.Shared.\*** libraries | **1.39.2** | `<VersionPrefix>` in `platform-libs` + its `CHANGELOG.md` + the git tag `v1.39.2` on the merge commit in `main` (the main pipeline packs and puts it); consumers pin it in `Directory.Packages.props` |
| **TurnBasedGame.Contracts** | **1.4.0** | `<VersionPrefix>` in `tbgp-contracts` + its `CHANGELOG.md` + the git tag `v1.4.0` on the merge commit in `main` (the main pipeline packs and puts it); consumers pin it in `Directory.Packages.props` |

## Release history

| Platform | Date | Composition | Highlights | Tag |
|---|---|---|---|---|
| **0.4.6** | 2026-12-19 | identity 0.9.1 · chat 0.8.1 · game 0.9.1 · notification 0.10.1 · user-bff 0.9.1 · admin-bff 0.9.1 · libs 1.39.2 · contracts 1.4.0; E2E suite — host `aed20d4` | A security release: every service on .NET's servicing release 10.0.16, which closes a denial of service; each image holds its own platform's files alone, the identity service's about a third of its size before; the object storage writes no line per health probe, the infrastructure's health asked every 30 seconds once it has started, the log viewer without swap. | `platform-v0.4.6` (signed) |
| **0.4.5** | 2026-12-08 | identity 0.9.0 · chat 0.8.0 · game 0.9.0 · notification 0.10.0 · user-bff 0.9.0 · admin-bff 0.9.0 · libs 1.39.1 · contracts 1.4.0; E2E suite — host `d5e41c0` | The foundation's audit, last part: every request a trace of its steps and every process's load in the log viewer, which the release sets up as code with its retention; a way in behind a tunnel, the server opening no port, the client's real address from the tunnel alone, limits by the client's network, security headers on every answer — closed to all but the owner until the player app's first release; the API document readable and alike in every service, for an operator alone; a failed message moved back and handled once. Everyone signs in again once. | `platform-v0.4.5` (signed) |
| **0.4.4** | 2026-12-02 | identity 0.8.0 · chat 0.7.0 · game 0.8.0 · notification 0.9.0 · user-bff 0.8.0 · admin-bff 0.8.0 · libs 1.34.0 · contracts 1.3.0; E2E suite — host `4b777e6` | The foundation's audit, third part: a password of 16 characters and more, not an obvious one, a random one suggested; the password changed and a forgotten one reset by an emailed link; the e-mail address changed and taken back from the previous one; passkeys for any account and a sign-in with one; the admin app by a passkey alone, signed in anew each time, its session eight hours at most; wrong passwords lock an account only for the network they came from; nothing tells which addresses are taken; every answer of the API typed and named in its document, a number only a number. Everyone signs in again once. | `platform-v0.4.4` (signed) |
| **0.4.3** | 2026-11-30 | identity 0.7.0 · chat 0.6.1 · game 0.7.1 · notification 0.8.0 · user-bff 0.7.0 · admin-bff 0.7.0 · libs 1.33.0 · contracts 1.2.0; E2E suite — host `4ee1b2c` | The foundation's audit, second part: a player is their account under one id, with a unique nickname and an optional display name, players and accounts apart in the routes, the databases holding their rows to each other; an account's access taken away — a ban, a closed account, an admin's rights — ends its sessions and live connections at once; signing out ends the sign-in at the identity provider too; a refused sign-in tells the app why; an expired token refused after 30 seconds; a log line for every consumed message. Everyone signs in again once. | `platform-v0.4.3` (signed) |
| **0.4.2** | 2026-11-27 | identity 0.6.0 · chat 0.6.0 · game 0.7.0 · notification 0.7.0 · user-bff 0.6.0 · admin-bff 0.6.0 · libs 1.30.0 · contracts 1.1.0; E2E suite — host `1a7dc00` | The foundation's audit, first part: every service on the libraries 1.30.0 and under the shared checks — a request's body bounded, every route closed unless declared open, the caller read by the platform, one "not found" that tells a stranger nothing, the time from the service's clock, a cache that never serves what a write replaced, a game's journal of the move as the game read it; gitleaks over every pull request; one .NET SDK pinned everywhere, the release check's too. | `platform-v0.4.2` (signed) |
| **0.4.1** | 2026-11-24 | identity 0.5.0 · chat 0.5.0 · game 0.6.0 · notification 0.6.0 · user-bff 0.5.0 · admin-bff 0.5.0 · libs 1.27.0 · contracts 1.1.0; E2E suite — host `9b8054a` | The delivery: every service an image released by its `main`, pinned here by digest; the platform in Compose with its edge, in Production, every container with a memory limit and a health check; each process's environment file; Garage for the object storage, the avatars re-encoded; the email provider's stub as an image; the release checked on every pull request — the platform on its images and the E2E suite through the edge. The first release a server deploys by itself. | `platform-v0.4.1` (signed) |
| **0.4.0** | 2026-11-09 | identity 0.3.0 · chat 0.3.0 · game 0.4.0 · notification 0.4.0 · user-bff 0.3.0 · admin-bff 0.3.0 · libs 1.23.0 · contracts 1.1.0 | The foundation: one error contract and explicit nulls on every channel; consumer retries, inbox and outbox; BFF sessions required by default, CSRF, a secret in the cookie; registration and sign-in on the Identity Service's pages with attempt guards; the owner and admins; lists by cursor and by page, each on a named index; real readiness; settings checked at start; scheduled jobs on Quartz; one database and one set of images from the tests to the local stack; the E2E suite rebuilt. Virtual release (no deployment yet). | before this repository |
| 0.3.0 | 2026-10-27 | identity 0.2.1 · chat 0.2.1 · game 0.3.0 · notification 0.3.0 · user-bff 0.2.2 · admin-bff 0.2.3 · libs 1.9.0 · contracts 1.1.0 | Server-authoritative games (outcome model, per-player views, setup phase, Battleship, Reversi, typed per-game contracts); realtime per-player push with a structured-JSON boundary; one platform JSON policy; typed error contract; message soft-delete and account deactivation; the admin systems matrix. Virtual release (no deployment yet). | before this repository |
| 0.2.0 | 2026-10-27 | Not recorded at the time; the services were around 0.2.0. | First platform version reported by the BFFs. | none |
| 0.1.0 | 2026-10-25 | Every service at 0.1.0 (the former lockstep train). | Baseline at the start of continuous changelog tracking. | none |

## Model

- **Each service** versions on its **own** SemVer track in its own repository (pre-1.0: minor = features, patch =
  fixes) — `<VersionPrefix>` + `CHANGELOG.md` + a git tag `vX.Y.Z`. **Every merge to `main` releases the service:** its
  main pipeline builds the image, pushes it to GHCR with the attestation of its build and puts the tag — naming the
  image digest — on the merge commit; a version tagged on another commit, one not above the last or one whose release
  before never ran stops the run, and the pull request to `main` checks it first, so every merge to `main` carries a new
  version, a dependency-only change included (a new runtime or library changes the image). Until that merge such a
  change is logged under `Dependencies` in the service's `[Unreleased]`. The build stamps the git commit into
  `AssemblyInformationalVersion` (`<service-version>+<gitSha>`), so `/version` pins the exact commit.
- **Libraries and the contracts package** version as a service does — `<VersionPrefix>` and `CHANGELOG.md`; every
  merge to their `main` releases them: their main pipeline tags the merge `vX.Y.Z` and publishes the packages with the
  attestation of their build.
- **The platform version** is the bundle. The owner cuts it by hand when declaring a release, so between cuts the
  services may run ahead of the last platform version. It is independent of the `Platform.Shared.*` libraries' version
  on purpose: the libraries are a generic, product-agnostic platform reused across products. It belongs to the release,
  not to a BFF: it lives here, beside the images, and the local development stack reports `local`.

## Cutting a platform release

1. Every service in the bundle is released: merged to `main`, its image in GHCR, its tag on the merge commit, its
   `CHANGELOG.md` with the version's section. The platform host ships no image, but its suite checks the release: its
   `CHANGELOG.md` gets its version's section in the `main` commit the release pins.
2. In `compose.yaml`, pin each service's image by the digest its pipeline reported — `scripts/pin-images.ps1` reads
   each service's newest release tag, whose message names its images by digest (the Identity Service's the email
   provider's stub too), and writes them, and pins the E2E suite that checks the release by the platform host's commit;
   review its diff — and set `x-platform-version` to the new version: both BFFs report it from there, and no BFF is
   released for it. The release check must be green on that commit — and on `main`'s commit that carries it, whose
   own run a push to `main` starts: the cut script asks GitHub and signs nothing otherwise.
3. Update the tables above (the current release and a history row, with the E2E suite's commit) and this repository's
   `CHANGELOG.md` in one commit, brought to `main` through `develop` by pull requests — the cut is made on `main`.
4. Tag `main`'s commit that carries it `platform-vX.Y.Z`, signed: the tag is the release, and a server deploys a new
   signed tag by itself; its push publishes the release's page (`.github/workflows/release.yml`), whose head is the head
   of the changelog's section — so that head says what is new in plain words.
   The same tag, signed by the same key, marks the release in every product repository: each service's and BFF's on
   its pinned release commit, the platform host's on the pinned E2E commit (not the libraries, not the contracts
   package). One run of the owner's cut script puts them all, the key never leaving the owner's machine: it reads where
   each tag goes from the release itself — the digests `compose.yaml` pins, which the service's own version tag must
   name, and the E2E commit the release check pins — and signs nothing unless every service's release is built on the
   libraries and the contracts the current release above names (its `Directory.Packages.props` at its tag), shows the
   plan first, and pushes this repository's tag last; a second run changes nothing.
5. Read the published page as a public text: what it says is true today (the page's fixed parts live in
   `scripts/release-notes.ps1`, not in the changelog), and it names no private repository, server, domain, brand or
   design document, nor an @-mention outside a code span. A fix goes into the script or the changelog, then the page is
   made again — `pwsh scripts/release-notes.ps1 -Tag <tag> -OutFile <file>` — and replaces the old one: `gh release edit
   <tag> --notes-file <file>`. An earlier release's page takes today's changelog (`-ChangelogRef origin/main`): a
   section's wording may have been fixed since (an @-mention taken out), while the facts stay the tag's; the page made
   again is compared with the published one first, and only what was meant to change may differ.

## Services in the train (deployable product components)

| Service | Repository | `/version` name | Role |
|---|---|---|---|
| Identity | `tbgp-identity-service` | `identity-service` | Auth (OpenIddict) + player profiles |
| Chat | `tbgp-chat-service` | `chat-service` | P2P chat + invites |
| Game | `tbgp-game-service` | `game-service` | GameSession state machine + game processors |
| Notification | `tbgp-notification-service` | `notification-service` | SignalR hub + RabbitMQ consumers |
| User BFF | `tbgp-user-bff` | `user-bff` | Public gateway for the user SPA |
| Admin BFF | `tbgp-admin-bff` | `admin-bff` | Privileged gateway for the admin SPA |
| The player's web app | `tbgp-frontend` | `user-web-app` | The page and files of the player app, its version the root `package.json`'s |

**Not part of the train:** `tbgp-platform-host` (the local .NET Aspire stack + the cross-service E2E tests —
development only, no product version; the release pins the commit whose E2E suite checks it) and `platform-libs`
(versioned on its own lockstep track).

## How to read live versions

- One process's own version: `GET /version` → `{ service, version, commit, buildTimeUtc, environment }`.
- The platform version (the player app's corner, signed-in players only): `GET /api/platform/version` on the user BFF →
  `{ platformVersion }`.
- The whole train at once: `GET /api/admin/systems` on the admin BFF — the platform version (`platformVersion`) plus
  every deployable component's version and readiness: the four services and the user BFF over HTTP, the admin BFF's own
  in-process (with a `degraded` flag when any is not ready).
