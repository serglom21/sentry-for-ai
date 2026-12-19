#!/usr/bin/env bash
# Pins the SDK behavior that check J22 in sentry-instrument-journeys depends on: the
# default drops incoming 301-303 and 401-403 responses, a second integration does not
# change that, and the owning integration's own option does. If a new @sentry/node
# changes any of this, J22's wording needs a second look.
#
# Needs node and npm. Installs the pinned SDK into a temporary directory; no network
# traffic goes to Sentry (placeholder DSN, fake transport).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$root/tests/sdk-default-drop"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cp "$src/package.json" "$src/repro.cjs" "$work/"
(cd "$work" && npm install --silent --no-audit --no-fund >/dev/null)

expect() {
    local variant="$1" want="$2" got
    got="$(cd "$work" && node repro.cjs "$variant" 2>/dev/null | tail -n 1)"
    if [ "$got" != "$want" ]; then
        echo "error: variant '$variant' changed." >&2
        echo "  expected: $want" >&2
        echo "  got:      $got" >&2
        fail=1
    else
        echo "ok: $variant"
    fi
}

fail=0
expect default '{"/ok":true,"/redirect":false,"/unauth":false,"/api/health":true,"/auth/login":true}'
expect second  '{"/ok":true,"/redirect":false,"/unauth":false,"/api/health":false,"/auth/login":false}'
expect owner   '{"/ok":true,"/redirect":true,"/unauth":true,"/api/health":false,"/auth/login":false}'
exit "$fail"
