#!/bin/sh
# One database and one user per service, the user owning its database and reaching no other: a service creates its own
# tables at start (its migrations) and sees only its own data. The image runs this once, on an empty data volume.
# Each user's password is a secret file of its own - the one that service's connection string carries.
set -eu

for service in identity chat game notification; do
    password="$(cat "/run/secrets/${service}-db-password")"
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres \
        --set=name="${service}_service" --set=password="$password" <<'SQL'
CREATE ROLE :"name" LOGIN PASSWORD :'password';
CREATE DATABASE :"name" OWNER :"name";
REVOKE CONNECT ON DATABASE :"name" FROM PUBLIC;
SQL
done
