#!/bin/sh
# Seq's own configuration as code - its signals, workspace, dashboard and retention policies, from templates/ beside
# this script - imported by a one-shot container once Seq is healthy, at every deploy. seqcli keeps which
# entity each template made in a state file, so an import again updates them in place and never makes a second; the
# file lives in Seq's own data, kept and lost with what it describes.
set -eu

seqcli=/bin/seqcli/seqcli
setup=/seqdata/setup
state=$setup/import.state
key=$setup/api-key
admin=admin
# Seq's administrator's password where Seq asks for a sign-in (a server's file); empty or absent where it asks none.
password=/run/secrets/seq-admin-password

mkdir -p "$setup"

# A Seq with a sign-in takes an API key. Its first is made with the administrator's password, read from stdin, and Seq
# makes the token, kept beside the state: no token is set anywhere, and a Seq made anew makes its own. A key that no
# longer opens Seq (removed by hand) is made anew.
if [ -s "$password" ]; then
    if [ ! -s "$key" ] || ! SEQCLI_CONNECTION_APIKEY=$(cat "$key") "$seqcli" retention list >/dev/null 2>&1; then
        umask 077
        "$seqcli" apikey create -t "Platform setup" --permissions Read,Write,Project \
            --connect-username "$admin" --connect-password-stdin <"$password" >"$key.new"
        mv "$key.new" "$key"
    fi
    SEQCLI_CONNECTION_APIKEY=$(cat "$key")
    export SEQCLI_CONNECTION_APIKEY
fi

"$seqcli" template import -i /setup/templates --state "$state"

# A retention policy deletes events, so only the templates' stand: one made by hand is removed.
policies=$("$seqcli" retention list)
for policy in $(echo "$policies" | cut -d' ' -f1); do
    grep -q "\"$policy\"" "$state" || "$seqcli" retention remove -i "$policy"
done
echo "Seq is set up from $(ls /setup/templates | wc -l) templates"
