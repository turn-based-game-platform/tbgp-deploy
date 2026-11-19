# Changelog

All notable changes to the platform release are documented here: what ships together and how it runs.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). A platform version is the set of
service versions that ship together, cut as a tag of this repository.

## [Unreleased]

### Added

- **The platform's infrastructure in `compose.yaml`**, each image pinned by tag and digest — the versions the services'
  tests and the development stack run:
  - PostgreSQL 18.3 with the cluster the services require (UTF-8, the built-in `C.UTF-8` collation, SCRAM passwords);
    one database and one user per service, the user owning its database and refused by every other; a fast shutdown
    with 60 seconds for it;
  - Redis 8.6 with a password and an append-only file synced every second, so the BFFs' sessions and key rings survive
    a restart or a crash, losing at most the last second;
  - RabbitMQ 4.3 with its own user and a fixed host name, so its data stays its own across containers;
  - Garage, the S3-compatible object storage (MinIO is no longer maintained): one node set up at start, its key from its
    environment file, no capability, a read-only file system, no new privileges;
  - Seq, the log viewer, on this machine's loopback only.
- Every credential is a file mounted as a Compose secret; the throwaway local ones are in `secrets/`.
- **Nothing is sent outward but what the product needs:** the infrastructure sits on a network with no route out of the
  machine (`internal`); only what publishes a port joins the `edge` network (for now Seq). MinIO's update check at
  every start is switched off, its health reports to the vendor stated off; Seq's update checks and usage reports are
  off by default.
