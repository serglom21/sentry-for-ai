# Using `ce` for Steps 2, 4 and 5

`ce`, the Critical Experience kit, is an optional command-line tool that automates parts
of this skill. Use it only if `ce --version` already works; do not install it unless the
user asks. It reads the code locally, and in the mode below it sends nothing anywhere:
you do the reading, and `ce` checks your work.

If the repository’s `AGENTS.md` says not to read `ce-work/`, that line was written by an
older `ce` and is about implementing specs.
Ask the user before using `ce` anyway; `ce report` from a current `ce` rewrites the
line.

What it adds:

- it checks that every cited file, line and symbol exists, and drops journeys with fewer
  than two verified steps;
- it scores each journey’s current state against the checks;
- it generates the spec, with SDK reference sections per platform, and copies it to
  `.agents/journeys/`.

## Commands

Run from the application’s root.
Working files go to `ce-work/`, which should stay out of version control.

```bash
# Step 2: write the discovery task, follow it, then load your result.
ce discover --explorer task
#   read ce-work/discovery-task.md and write ce-work/discovery.json as it describes
ce discover --explorer ingest --discovery ce-work/discovery.json
```

Report `ce-work/discovery-report.md` to the user: it lists journeys whose citations did
not check out.

```bash
# Step 3: record the user's choices, as they gave them.
#   write ce-work/review-decisions.json:
#   {"journeys": [{"id": "checkout", "keep": true, "business_impact": "critical"},
#                 {"id": "settings", "keep": false}]}
ce review --apply ce-work/review-decisions.json
```

```bash
# Step 4: add what Sentry received. With the Sentry MCP, save the search_traces and
# search_attributes results, unchanged, as one JSON array, then merge them.
ce snapshot --org <org> --from-mcp ce-work/mcp-spans.json --merge-into ce-work/observed.json
```

`ce discover` with `SENTRY_ORG` set writes `ce-work/SENTRY-MCP.md`, which lists the
exact calls.

```bash
# Step 5: generate the specs and copy them to .agents/journeys/.
ce report
```

Then continue with Step 6 of the skill: the optional dashboard, then the hand-over.
If a `ce` command fails, say so and continue with the skill’s own steps; do not work
around the failure.
