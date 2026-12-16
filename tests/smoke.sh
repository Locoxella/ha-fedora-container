#!/bin/bash
set -euo pipefail

image=${1:?Usage: bash tests/smoke.sh IMAGE}
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
name="fedora-shell-smoke-$$"
updated="$name:replacement"
started=0
volume=0
network=0
replacement=0

cleanup() {
    if (( started )); then docker rm -f "$name" >/dev/null; fi
    if (( network )); then docker network rm "$name" >/dev/null; fi
    if (( volume )); then docker volume rm "$name" >/dev/null; fi
    if (( replacement )); then docker image rm "$updated" >/dev/null; fi
}
trap cleanup EXIT

docker volume create "$name" >/dev/null
volume=1
docker network create --internal --subnet=172.30.32.0/29 "$name" >/dev/null
network=1

configure() {
    docker run --rm -i -v "$name:/data" --entrypoint /bin/bash "$image" \
        -c 'cat > /data/options.json' <<< "$1"
}

start() {
    docker run --name "$name" --init -d --network "$name" --ip 172.30.32.3 \
        -v "$name:/data" -e SUPERVISOR_TOKEN=smoke-test-sentinel "$1" >/dev/null
    started=1
}

check_terminal() {
    local code=000
    for ((attempt=0; attempt<30; attempt++)); do
        if [[ $(docker inspect -f '{{.State.Running}}' "$name") != true ]]; then
            break
        fi
        if code=$(docker exec "$name" curl -s -o /dev/null -w '%{http_code}' \
            http://127.0.0.1:7681/) && [[ $code == 200 ]]; then
            break
        fi
        sleep 1
    done
    if [[ $code != 200 ]]; then
        docker logs "$name" >&2
        return 1
    fi

    # A peer outside the Supervisor address cannot open the terminal.
    code=$(docker exec "$name" curl -s -o /dev/null -w '%{http_code}' \
        -H 'X-Forwarded-For: 172.30.32.2' http://127.0.0.1:8099/)
    [[ $code == 403 ]] || { echo "Expected ingress denial; got $code" >&2; return 1; }
    docker run --rm -i --network "$name" --ip 172.30.32.2 node:24.17.0-alpine \
        node --input-type=module - "$1" 172.30.32.3 < "$root/terminal.mjs"
}

reject_options() {
    configure "$1"
    start "$image"
    [[ $(timeout 15s docker wait "$name") == 1 ]]
    docker logs "$name" 2>&1 | grep -F "$2"
    docker rm "$name" >/dev/null
    started=0
}

reject_options '{"username":"root","uid":0}' 'Invalid shell options.'
configure '{"username":"terminaluser","uid":1500}'
start "$image"
check_terminal seed
docker restart "$name" >/dev/null
check_terminal check
docker rm -f "$name" >/dev/null
started=0

reject_options '{"username":"terminaluser","uid":1501}' 'Username and UID are already set'
configure '{"username":"terminaluser","uid":1500}'
docker build --build-arg "BASE=$image" -t "$updated" - <<'DOCKERFILE'
ARG BASE=ha-fedora-shell:local-test
FROM ${BASE}
LABEL io.hass.version="1.0.1-smoke-test"
DOCKERFILE
replacement=1
start "$updated"
check_terminal check
