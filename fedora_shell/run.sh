#!/bin/bash
set -Eeuo pipefail
export LC_ALL=C.UTF-8
umask 077

fail() {
    printf 'Fedora Shell: %s\n' "$*" >&2
    exit 1
}

trap 'fail "Startup command failed at line $LINENO."' ERR

readonly home=/data/home
readonly identity_file=/data/.fedora-shell-identity
readonly options=/data/options.json

[[ -d /data && ! -L /data && $(stat -c '%u' /data) == 0 ]] ||
    fail '/data must be a root-owned Supervisor data directory.'
chmod 0711 /data
[[ -f $options && ! -L $options && $(stat -c '%u' "$options") == 0 ]] ||
    fail 'Supervisor options must be a root-owned /data/options.json file.'

# Validate before extracting to prevent shell substitutions from normalizing invalid JSON values.
identity=$(jq -er '
    if (.username | type == "string" and test("\\A[a-z_][a-z0-9_-]{0,30}\\z"))
       and (.uid | type == "number" and . == floor and . >= 1000 and . <= 60000)
    then "\(.username):\(.uid)"
    else error("Expected a valid username and an integer UID from 1000 to 60000")
    end
' "$options") || fail 'Invalid shell options.'
IFS=: read -r username uid <<< "$identity"

if [[ -e $identity_file || -L $identity_file ]]; then
    [[ -f $identity_file && ! -L $identity_file &&
        $(stat -c '%u:%a' "$identity_file") == 0:600 ]] ||
        fail 'Persistent identity file has unexpected ownership or permissions.'
    [[ $(< "$identity_file") == "$identity" ]] ||
        fail 'Username and UID are already set for this home. Restore the original options.'
elif [[ -e $home || -L $home ]]; then
    fail 'A home exists without a recorded identity. Restore the matching backup.'
fi

if group=$(getent group "$username"); then
    [[ -f $identity_file && $group == "$username:x:$uid:" ]] ||
        fail 'Username or GID conflicts with an existing group.'
else
    if getent group "$uid" >/dev/null; then
        fail 'GID conflicts with an existing group.'
    fi
fi

if account=$(getent passwd "$username"); then
    [[ -f $identity_file && $account == "$username:x:$uid:$uid::$home:/bin/bash" ]] ||
        fail 'Username or UID conflicts with an existing account.'
else
    if getent passwd "$uid" >/dev/null; then
        fail 'UID conflicts with an existing account.'
    fi
fi

if [[ ! -f $identity_file ]]; then
    # Record the identity before creating the account so interrupted setup can be retried.
    pending=$(mktemp /data/.identity.XXXXXXXX)
    printf '%s\n' "$identity" > "$pending"
    mv -T -- "$pending" "$identity_file"
fi

if [[ -z $group ]]; then
    groupadd --gid "$uid" -- "$username"
fi
if [[ -z $account ]]; then
    useradd --no-create-home --no-log-init --uid "$uid" --gid "$uid" \
        --home-dir "$home" --shell /bin/bash --comment '' -- "$username"
fi

if [[ ! -e $home && ! -L $home ]]; then
    pending=$(mktemp -d /data/.home.XXXXXXXX)
    cp -a /etc/skel/. "$pending/"
    chmod 0700 "$pending"
    chown -hR "$uid:$uid" "$pending"
    mv -T -- "$pending" "$home"
fi
[[ -d $home && ! -L $home && $(stat -c '%u:%g' "$home") == "$uid:$uid" ]] ||
    fail 'Persistent home has unexpected type or ownership.'

cd "$home"
setpriv --reuid "$uid" --regid "$uid" --clear-groups --no-new-privs \
    --inh-caps=-all --ambient-caps=-all --bounding-set=-all --reset-env \
    /usr/bin/ttyd --interface 127.0.0.1 --port 7681 --writable /bin/bash --login &
terminal=$!

cd /
nginx -c /etc/nginx/fedora-shell.conf -g 'daemon off;' &
proxy=$!

trap 'kill -TERM "$terminal" "$proxy" 2>/dev/null || true' EXIT
trap 'exit 0' TERM INT
status=0
wait -n "$terminal" "$proxy" || status=$?
fail "The terminal or ingress proxy exited unexpectedly (status $status)."
