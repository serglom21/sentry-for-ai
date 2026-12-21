# Spec format

One file per journey: `.agents/journeys/<journey_id>-SPEC.md`. The spec is written for
whoever implements it, an engineer or a coding agent working outside this skill, so it
states what to add and nothing they should decide.
Keep the section numbers: the requirements and acceptance criteria refer to each other
by number.

## Template

````markdown
# Sentry instrumentation spec: <Journey name>

| | |
| --- | --- |
| Journey | <Journey name> (`<journey_id>`) |
| Impact | <critical, important or normal, as the user set it> |
| Current state from | <Sentry org and project, last 30 days> or <the code> |
| Platform and SDK | <SDK package and version, or "not installed: see §5 Setup"> |
| Span delivery | <Sentry SDK, or OpenTelemetry over OTLP> |
| Signals | Spans, errors<, logs><, metrics> — <who confirmed logs and metrics, and when> |
| Sampling | <trace sample rate; how runs are sampled: by run, journey traces at 100%, or unchanged> |
| Who is measured | <everyone, or only users who opted in, with the file and line of the gate; "not checked" if the code was not read for it> |
| Effects and sandbox | <steps with an external effect and the sandbox or test mode for each, or “none: do not run for real”> |
| Owner | <team or CODEOWNERS entry, from the context file> |
| Requirements | <n> |

## 0. Instructions for whoever implements this

- Implement only the numbered requirements in §4. Everything marked present in §2 and
  §3 already works: do not change it.
  The one exception is the provenance requirement, which adds one attribute to a span
  that is otherwise left alone.
- Use the span names and attribute keys exactly as written. A misspelled key produces
  no error and no data.
- Use only the APIs in §5. §6 lists APIs to avoid.
- Never put an ID, URL, email or free text in a span name or operation.
- If a required span has no clear location in the code, stop and ask.
- Verify only against the sandbox in the Effects row; never trigger a real effect.
- Instrumentation must not change behavior: keep control flow, return values and thrown
  errors as they are, rethrow anything you catch, and make sure a failure in a Sentry call
  cannot break the journey.
- Run the existing tests after the change, and have the code owners review changes to
  code that moves money or identity.
- When done, list each requirement with the file and line that implements it.

## 1. Why this journey

<One or two sentences in the user’s words: the consequence if it breaks.>

Questions this answers, in the user’s order (from
`.agents/journeys/<journey_id>-BRIEF.md`):

- **Q1** — <question>
- **Q2** — <question>

## 2. Spans

| # | Span name | Surface | Step | State |
| --- | --- | --- | --- | --- |
| 1 | `checkout` | browser | start | present |
| 2 | `checkout.payment` | backend | payment | missing: add |

State is `present`, `partial: <what it does not cover>` or `missing: add`.
A span that already covers a step under another name is listed as present with its real
name and where it starts and ends; do not add a second one.

## 3. Attributes

| Key | Type | Role | Values | State |
| --- | --- | --- | --- | --- |
| `checkout.outcome` | string | outcome, root span | completed, failed, abandoned | missing: add |
| `journey.instrumented_by` | string | provenance stamp, root span | `sentry-instrument-journeys` | missing: add |

For the correlation key, the Values cell names the identifier and, for each span that
carries it, the file, line and variable it comes from.
If the identifier first exists after the first step, say at which step and which span
carries it.

## 3b. Logs and metrics

<Only for the signals settled in Step 3. One row per log or metric.>

| Signal | Name or message | Type and unit | Attributes | Emitted at | State |
| --- | --- | --- | --- | --- | --- |
| Log | `checkout failed` (fixed message) | error | `checkout.id`, `checkout.step`, `checkout.failure_reason` | terminal `failed` outcome | missing: add |
| Metric | `checkout.runs` | counter | `checkout.outcome`, `checkout.failure_reason` | every terminal outcome | missing: add |
| Metric | `checkout.value` | distribution, `usd` | `checkout.outcome` | every terminal outcome | missing: add |

## 4. Requirements

**R1** — <One requirement per failed check, in the form "A span named X MUST be created
in <surface> for step Y, as a child of Z" or "The root span MUST carry X as a string
with one of: a, b, c, set on every terminal path". End each with the questions it
answers: (answers Q1, Q2).>

**Rn** — <When a step is hidden by an SDK default (check J22), its own requirement,
marked RISK: SDK default: the default being changed, the baseline evidence, the option
and the integration that owns it in the SDK version in use (change that integration's
option; do not add a second integration next to it), and the local check in §7.>

**Rn** — No personal data, card data, token or raw provider payload in any span name,
operation or attribute.

**Rn+1** — The root span MUST carry `journey.instrumented_by` set to the string
`sentry-instrument-journeys` (provenance; delete this requirement to leave it out). On a
journey with no root span, set it on the first step’s span.

## 5. SDK reference

<Setup, only when the SDK is not installed: the platform’s install and init, with
tracing enabled and the DSN read from the environment.>

<For OpenTelemetry over OTLP: the exporter setup, then the OpenTelemetry calls the
code already uses. Span and attribute names are the same either way.>

<For the Sentry SDK, the exact calls for this platform, copied from its
custom-instrumentation docs page:
start the root span, start a child span, set an attribute, mark an error status, and
— for a multi-page journey — the browser tracing options from the journey model.>

## 6. Do not use

| Avoid | Use instead |
| --- | --- |
| <deprecated or wrong-SDK API from the docs> | <the current API> |

## 7. Acceptance criteria

One per question in §1, in the same order, each a query that works in Explore with no
setup. The examples below are the usual ones; replace them with the user’s questions.
Write every span name and value exactly as the spec spells it, quoted when it contains a
space, so a query pasted into Explore or the dashboard file matches.

**A1** — Completion: group the span that carries the outcome by `checkout.outcome`;
every completed run has exactly one value.

**A2** — Drop-off: count each step span; each step’s count is at most the previous
step’s.

**A3** — Failure reasons: filter `checkout.outcome:failed`, group by
`checkout.failure_reason`.

**A4** — Value at risk: `sum(tags[checkout.value,number])` for failed runs, when the journey has a
value.

**A5** — Failures in Issues: one issue per coded `checkout.failure_reason` for `failed`
runs; none for `rejected` runs.

**A6** — When logs are opted in: Explore → Logs,
`severity:[warn,error] has:checkout.failure_reason`, grouped by
`checkout.failure_reason`.

**A7** — When metrics are opted in: Explore → Metrics, `sum` of `checkout.runs` grouped
by `checkout.outcome`; completion rate as an equation (completed runs divided by all
runs).

Order the criteria by the goals in the context file: the query that answers the team’s
first question comes first.

**How to verify (for the implementer).** Exercise the journey once end to end and then run
the queries above.
Use only the sandbox in the Effects row; never production credentials, and never trigger
money moving, a message to a real person, a signature or a deletion for real.
If a step has an effect and no sandbox, stub the effect at its boundary in a test, or have
someone drive it, and note which step was not exercised.
Include one failing path, and — when the code has a global error handler — a run that ends
in an unhandled error (a test throw at a safe point, removed afterwards): the outcome must
read `failed`.
No journey attribute may read `[Filtered]`.
Follow the repository’s own guidance for how to test and build; where it differs from
this section, the repo wins and the difference is reported back.

**Checks by risk.** For a new span, attribute or outcome, the run above and the queries
are enough.
For a requirement that changes what the SDK records (RISK: SDK default, sampling,
scrubbing, an ignore or drop list), also write:

- **Must appear:** <the behavior, for example "a 401 from the intake route produces a
  transaction named like the other intake steps">.
- **Must not appear:** <traffic that is still dropped, from the baseline: health checks,
  static files, scanner redirects>.
- **Volume:** <predicted change from the baseline counts (transactions per day now
  kept) and the limit the team sets; or NEEDS CLARIFICATION when the baseline cannot
  give it>.
- **Test:** an automated check in the repo’s own test setup that boots the application’s
  real Sentry configuration and routes, run on the unchanged code to see it fail, then on
  the changed code to see it pass; report both results. With no test setup, a throwaway
  local script is enough; add no framework.
  Observe what the SDK sends by pointing its DSN at a local endpoint that accepts
  envelopes and lists the request paths it received, with no hook in the application’s
  configuration (see [`local-check.md`](local-check.md); write its short version here,
  with the note for the detected platform, because the implementer may not have this
  skill).

**Not exercised locally.** One row per thing that cannot be proven before release:

| Item | Why not locally | Look at in Sentry after release | What it would mean |
| --- | --- | --- | --- |
| <real scanner traffic> | <no such traffic in a sandbox> | <the query or issue to open> | <what a surprising result says and what to do> |

Omit the table when everything was exercised.

## 8. Out of scope

Do not: add dependencies other than the Sentry SDK; change sampling or other SDK options
beyond what §4 requires; enable logs or metrics that the Signals row does not list;
instrument other journeys; create dashboards or alerts; refactor unrelated code.

<If logs or metrics were not chosen: one line saying they are available for this
journey and what each would add, without repeating it elsewhere.>

## 9. Open questions

<If the journey's outcomes are already recorded as analytics events, an item asking
whether the owner also wants them in Sentry, and which is the source of truth for counts.
Each item the user did not settle, marked NEEDS CLARIFICATION: success values, the
correlation key, a step boundary, a failure-reason list. Do not guess them.>

## 10. Dashboard, saved queries and monitors (proposal)

<The plan from [`dashboards.md`](dashboards.md): the dashboard (title, project, environment,
period, one line per widget with the question it answers), one saved Explore query per
question, and the monitors (what to watch, a starting threshold from the baseline, the
owner). Name the dashboard file, `.agents/journeys/<journey_id>-DASHBOARD.json`, which
holds the dashboard in the form the Sentry MCP takes. The skill creates only the
dashboard, and only when the user asks; the team creates the saved queries and monitors.
Omit the section, and the file, if the user does not want one.>
````

## Notes

- Only failed checks from [`checks.md`](checks.md) become requirements, plus the
  provenance stamp, which every spec carries as its last requirement (see the journey
  model). If no check failed, there is no spec to write: the stamp alone is not a reason
  to write one.
- If the SDK is not installed, R1 is the setup, and §5 starts with it.
  Take the steps from the platform page in `sdk-docs.md`; keep it to errors and tracing.
- Fetch the platform’s custom-instrumentation page for §5 and §6 at the time of writing.
  Training data contains removed APIs; the docs are current.
- For a journey that crosses pages, services or queues, add the requirements from the
  journey model’s “Keeping a run together” section.
- Logs, metrics and errors follow [`signals.md`](signals.md); their §5 calls come from
  the platform’s logs and metrics pages, routed through the logger the code already
  uses.
- A journey that crosses traces at a sample rate below 100% gets the sampling
  requirement the user chose (journey model, “Sampling a run as a unit”). If they left
  sampling alone, add none and say in §1 which questions are estimates.
- §10 is written from [`dashboards.md`](dashboards.md).
  It proposes; the skill creates only the dashboard, and only when the user asks.
- A journey whose result arrives after the code that sets the outcome gets a requirement
  on the later path too (check J21).
