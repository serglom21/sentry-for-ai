#!/usr/bin/env bash
# Pins which incoming HTTP requests the Sentry SDKs record, observed the way any SDK can be
# observed: at a fake ingest endpoint on localhost. The application under test keeps its
# own Sentry configuration and only has its DSN pointed at the endpoint, so the check
# covers the real send path and needs no per-language fake transport.
#
# Node: the default drops 301-303, 305-399 and 401-404 responses, a second integration
# does not change that, and the owning integration's own option does.
# Python (WSGI): the default records all of them.
# Skills in this repo that advise changing these defaults rely on this, so a change in an
# SDK shows up here first.
#
# Needs node, npm and python3. Installs the pinned SDKs into a temporary directory; the
# DSN points at 127.0.0.1, so nothing goes to Sentry.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$root/tests/sdk-default-drop"
work="$(mktemp -d)"
ingest_pid=""
cleanup() {
    if [ -n "$ingest_pid" ]; then kill "$ingest_pid" 2>/dev/null || true; fi
    rm -rf "$work"
}
trap cleanup EXIT

cp -r "$src/." "$work/"
(cd "$work" && npm install --silent --no-audit --no-fund >/dev/null)
python3 -m venv "$work/venv"
"$work/venv/bin/pip" install --quiet -r "$work/python/requirements.txt"

fail=0
port=18900

# run <label> <expected sorted paths as JSON> <command...>
run() {
    local label="$1" want="$2" got
    shift 2
    port=$((port + 1))
    node "$work/ingest.cjs" "$port" &
    ingest_pid=$!
    sleep 1
    (cd "$work" && SENTRY_DSN="http://key@127.0.0.1:$port/1" SENTRY_AGENT_HINTS=0 "$@" >/dev/null 2>&1) || true
    got="$(curl -s "http://127.0.0.1:$port/__seen" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.stringify([...new Set(JSON.parse(s))].sort())))')"
    kill "$ingest_pid" 2>/dev/null || true
    ingest_pid=""
    if [ "$got" != "$want" ]; then
        echo "error: $label changed." >&2
        echo "  expected: $want" >&2
        echo "  got:      $got" >&2
        fail=1
    else
        echo "ok: $label"
    fi
}

all='["/api/health","/auth/login","/ok","/redirect","/unauth"]'
run "node default"            '["/api/health","/auth/login","/ok"]' node node/app.cjs default
run "node second integration" '["/ok"]'                             node node/app.cjs second
run "node owning option"      '["/ok","/redirect","/unauth"]'       node node/app.cjs owner
run "python wsgi default"     "$all"                                "$work/venv/bin/python" python/app.py
exit "$fail"
