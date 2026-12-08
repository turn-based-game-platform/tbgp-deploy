#!/bin/sh
# Seq's own configuration as code - its signals, workspace, dashboard and retention policies, from templates/ beside
# this script - imported by a one-shot container once Seq is healthy, at every deploy. seqcli keeps which
# entity each template made in a state file, so an import again updates them in place and never makes a second, and
# what a template no longer there made is removed; the file lives in Seq's own data, kept and lost with what it
# describes.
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

# What the earlier imports made, read before this one: the state names each template's entity.
made=
if [ -s "$state" ]; then
    made=$(grep -o '"[^"]*\.template": *"[^"]*"' "$state" | sed 's/"\([^"]*\)": *"\([^"]*\)"/\1 \2/')
fi

"$seqcli" template import -i /setup/templates --state "$state"

# What an earlier import made from a template that is gone - removed or renamed - is removed: the templates alone
# stand. An entity's id says its kind (signal-, dashboard-, workspace-, retentionpolicy-); one already gone is passed
# over, so a run again changes nothing.
echo "$made" | while read -r template id; do
    [ -n "$template" ] || continue
    [ -e "/setup/templates/$template" ] && continue
    kind=${id%%-*}
    [ "$kind" = retentionpolicy ] && kind=retention
    if "$seqcli" "$kind" list | grep -q "^$id "; then
        "$seqcli" "$kind" remove -i "$id"
        echo "Removed $id, made from $template"
    fi
done

# A retention policy deletes events, so only the templates' stand: one made by hand is removed.
policies=$("$seqcli" retention list)
for policy in $(echo "$policies" | cut -d' ' -f1); do
    grep -q "\"$policy\"" "$state" || "$seqcli" retention remove -i "$policy"
done
echo "Seq is set up from $(ls /setup/templates | wc -l) templates"
