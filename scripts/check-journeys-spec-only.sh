#!/usr/bin/env bash
# sentry-instrument-journeys stops at the spec: it never changes application code or
# runs the application, and the only thing it may create in Sentry is the journey
# dashboard, when the user asks. This guard fails if its instructions start to name a
# tool or step that does more.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
skill="$root/src/skills/sentry-instrument-journeys"

# Sentry MCP tools that write. The skill may read (search_*, find_*, get_*) and may use
# create_dashboard and update_dashboard (Step 6), but not these.
writes='delete_dashboard|create_explore_saved_query|update_explore_saved_query|create_alert_rule|update_alert_rule|create_metric_monitor|create_monitor|create_uptime_monitor|create_project|update_project|create_dsn|update_issue|add_issue_note'

fail=0

# 1. No write tool is named as something to call. Mentions that tell the user the skill
#    does not use them are not matched because they do not name a tool.
if grep -rnE "\`($writes)\`" "$skill" --include='*.md'; then
    echo "error: sentry-instrument-journeys names a Sentry write tool (above); the skill stops at the spec." >&2
    fail=1
fi

# 2. The playbook has no implement, verify or create step.
if grep -nE '^## Step [0-9]+ — (Implement|Verify|Dashboards)' "$skill/SKILL.md"; then
    echo "error: SKILL.md has an implement, verify or dashboard-creation step; the skill stops at the spec." >&2
    fail=1
fi

# 3. The hard rule is still there.
if ! grep -q '^- \*\*Stop at the spec\.\*\*' "$skill/SKILL.md"; then
    echo "error: SKILL.md lost its 'Stop at the spec' ground rule." >&2
    fail=1
fi

# 4. The description still says so, since it is what a user reads first.
if ! grep -q 'stops at the spec' "$skill/SKILL.md"; then
    echo "error: SKILL.md description no longer says the skill stops at the spec." >&2
    fail=1
fi

# 5. The dashboard is written to a file before anything is created from it.
if ! grep -q 'DASHBOARD.json' "$skill/SKILL.md" "$skill/references/journeys/dashboards.md"; then
    echo "error: the dashboard file (-DASHBOARD.json) is no longer part of the skill." >&2
    fail=1
fi

# 6. J22 (SDK defaults) is still a check, since it is the rule that keeps a spec from
#    overriding an SDK default without proof.
if ! grep -q 'J22' "$skill/references/journeys/checks.md"; then
    echo "error: check J22 (SDK defaults) is missing from checks.md." >&2
    fail=1
fi

# 7. J23 (checks as behavior) and J24 (the repository's own guidance first) are still
#    checks, since they keep a spec from prescribing mechanisms the repo would not choose.
for id in J23 J24; do
    if ! grep -q "$id" "$skill/references/journeys/checks.md"; then
        echo "error: check $id is missing from checks.md." >&2
        fail=1
    fi
done

exit "$fail"
