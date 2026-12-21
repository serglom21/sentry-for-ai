#!/usr/bin/env bash
# Pins the clauses that keep sentry-instrument-journeys honest. Each file in
# scripts/journey-clauses.d/ lists one clause per line as `path<TAB>clause`, where path is
# relative to the skill directory. Prose is joined and curly quotes straightened before
# matching, so wrapping and typography changes do not break it; a clause fails only when
# its words are gone. Each change that adds a rule adds its own file, so changes merge in
# any order.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
skill="$root/src/skills/sentry-instrument-journeys"
fail=0

for list in "$root"/scripts/journey-clauses.d/*.txt; do
    [ -e "$list" ] || continue
    while IFS=$'\t' read -r path clause; do
        case "$path" in ''|'#'*) continue ;; esac
        file="$skill/$path"
        if [ ! -f "$file" ]; then
            echo "error: $(basename "$list"): $path is missing." >&2
            fail=1
            continue
        fi
        if ! tr '\n' ' ' <"$file" | sed "s/[‘’]/'/g; s/[“”]/\"/g" | tr -s ' ' | grep -qiF -- "$clause"; then
            echo "error: $(basename "$list"): $path lost the clause: $clause" >&2
            fail=1
        fi
    done <"$list"
done

exit "$fail"
