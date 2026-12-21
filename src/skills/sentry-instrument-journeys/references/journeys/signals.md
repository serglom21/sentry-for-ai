# Signals: spans, errors, logs and metrics

Which Sentry signals a journey uses and the role each one plays.
Roles and naming are in [`journey-model.md`](journey-model.md); every rule there
(scrub-safe names, no IDs in names, coded values) applies to logs and metrics too.

## What each signal answers

| Signal | Answers | Sampled? | Proposed for |
| --- | --- | --- | --- |
| Spans | Where a run went, how long each step took, how it ended | Yes, by the trace sample rate | Every journey; tracing must be on |
| Errors | Which failures need someone to fix code, grouped as issues for triage and Seer | No | `failed` outcomes |
| Logs | The detail of one failure: provider response, decline code, the inputs that mattered | Not tied to the trace sample rate | Failure detail, for `failed` outcomes and for `rejected` ones whose reason adds something |
| Metrics | Exact counts and values for every run: completion rate, value at risk | Typically sent for every run | Pure counts and values |

Propose each signal for its role, by default:

- **Spans, always.** Every spec keeps them: the other signals correlate through the
  trace.
- **Errors for `failed` outcomes** (code or dependency broke), not for `rejected` ones
  (the user or a rule said no): a wrong password is not a bug.
- **Logs for failure detail:** one log per `failed` outcome (and per `rejected` one
  whose reason adds something), carrying the
  detail a span attribute should not hold (a provider’s decline code and message, a
  validation result), linked to the trace when there is one.
- **Metrics for pure counts:** the `<journey>.runs` counter, plus duration and value
  when the journey has them (see below).

## Choosing the signal for each fact

Do not add a signal because it exists.
For each fact the team wants (from the questions they ranked), pick the one signal that
answers it best, and say in the spec which question it serves.
A signal that serves no ranked question stays out, and the spec says so in one line.

| The fact | Signal | Why |
| --- | --- | --- |
| How long a step took, where a run stopped, what order things happened in | Span | Duration and flow are what spans are for |
| An exact count or rate: runs, completions, failures | Metric | Counts do not depend on the trace sample rate |
| A value summed or averaged across runs (money, items, bytes) | Metric | Distributions answer it without opening traces |
| The detail of one failure: the provider's code, the validation result | Log | Too large for a span attribute, wanted once per failure |
| Code or a dependency broke and someone must fix it | Error | Grouped into issues for triage |
| A fact about one run that other facts join on (outcome, step, segment) | Span attribute | It stays with the trace |

Four judgments the spec makes explicit:

- **A span that exists only to count something becomes a metric.**
  If a proposed span has no duration and no place in the flow (a marker emitted so that
  a dashboard can count it), propose the counter instead.
  Keep it as a span only when someone will want to open the trace.
- **A journey that crosses traces leans on metrics.**
  Its spans do not share one trace, so a count taken from spans depends on the runs being
  sampled together; the counter does not.
  Propose the counter, and say that the span-based count needs the J20 decision.
- **Log `failed` outcomes always; log `rejected` outcomes only when the coded reason adds
  something the span already lacks.**
  A rejection with a single known reason (a wrong password) is already a counted
  outcome: the counter and the span attribute carry it, so no log.
- **Reuse what the code already emits.**
  Before proposing a log, find the `logger.error` or `logger.warn` call on that failure
  path and extend it (route that logger to Sentry, add the coded reason and run ID).
  Before proposing a counter, search for an existing counter of the same outcome
  (Prometheus, StatsD, an analytics event) and say which one the spec would extend,
  replace or leave alone.
  Never add a second emission of a fact the code already sends.

When spans are enough, say so and say why.
A journey with a single process, a trace sample rate of 100%, outcome and failure reason
already on the span, and no ranked question about exact counts, value or failure detail
needs no log or metric; write one line under the spec header explaining which of those
holds.
A spec that proposes no log and no metric without that line is incomplete.

Three worked cases, to calibrate:

- **An import endpoint that already logs one summary line per run** with imported and
  skipped counts through the Sentry logger, and already uses the SDK's metrics API
  elsewhere. Reuse that log; do not add a success log.
  Propose one `<journey>.runs` counter by outcome in the same call style as the existing
  metrics, a log only on the `failed` path, and none for the validation rejections (one
  known reason each; the counter and the span attribute carry them).
- **A nightly admin job on one process**, trace sample rate 100%, outcome and failure
  reason on its span, and a duration metric already emitted. Spans are enough: write the
  one line saying so, and do not add a second duration.
- **A checkout that spans a redirect to a payment provider**, with a trace sample rate of
  20%. It crosses traces and money moves: propose the counter and the value distribution,
  a log with the provider's decline code on `failed`, and the J20 decision for the
  span-based count.

Signals matter most when:

- the trace sample rate is below 100%, so span counts are estimates and some failed runs
  leave no trace (metrics give the exact count; a log keeps the failure detail);
- the journey crosses traces, as above;
- the journey moves money, or the user set its impact to Critical.
  Impact counts only when the context file records who set it and when.
  An agent-written placeholder does not make a journey Critical.

## Quota and declining

Logs and Application Metrics come with an included quota on Team, Business and Developer
plans, so propose them like spans and errors: do not check quota or ask for a yes before
proposing them. The volume rules below keep them small (one log per failed run, at
most three metrics). Choosing which facts need them is a separate judgment, above.

If the user declines a signal, or the context file records it as not wanted (see
[`context.md`](context.md)), leave it out, note it in the spec header (`Signals`) and
the context file with the reason, and do not pitch it again.

## Delivery route constraints

| Route (settled in Step 1) | Logs | Metrics |
| --- | --- | --- |
| Sentry SDK | The SDK’s logger API, or its integration for the logger the code already uses | The SDK’s metrics API |
| OpenTelemetry over OTLP | Sentry’s OTLP logs endpoint, from the OpenTelemetry logs pipeline the code has or adds | Not supported: Sentry does not ingest OTLP metrics. Metrics need the Sentry SDK alongside, or are left out; ask. |

Check the platform’s logs and metrics docs pages for the minimum SDK version before
writing the spec; both are newer than tracing on every SDK.

## Logs: what to send

- **Use the logger the code already has.** Sentry SDKs integrate with common loggers
  (for Go: slog, zap and logrus; zerolog has no structured logs).
  Route that logger to Sentry rather than adding a second logging call next to it.
  Check the platform’s logs page.
- **One log per `failed` outcome**, at `error`, and per `rejected` outcome at `warn`
  only when its coded reason adds something the span lacks (see above), emitted where
  the outcome is recorded.
  Per-step logs only on a step’s failure path.
- **Never a log per successful run** unless the user asks for it: it is the volume that
  spends quota and says nothing a metric does not.
- **Parameterized message, structured attributes.** A fixed message (“checkout failed”)
  with attributes: the run ID, the step, the coded failure reason, the provider’s code.
  No free text interpolated into the message, no PII, no raw provider payload.
- Names follow the journey prefix and the scrub-safe rule (`checkout.failure_reason`,
  never `payment_token`).

## Metrics: what to send

At most three per journey, all emitted where the outcome is recorded:

| Metric | Type | Attributes | Answers |
| --- | --- | --- | --- |
| `<journey>.runs` | Counter, +1 per terminal outcome | outcome, failure reason, segment | Exact completion and failure rates, at any trace sample rate |
| `<journey>.duration` | Distribution, unit `millisecond` | outcome | Time to complete, from first step to terminal outcome, when one process sees both |
| `<journey>.value` | Distribution, with its unit (`usd`) | outcome | Value completed and value lost |

- **Never put an ID on a metric**: no run ID, user ID or order ID. Each distinct value
  is a new series; IDs explode cardinality.
  Keep attributes to a handful of known values.
- Metrics do not replace the span attributes: spans hold the per-run detail and the link
  to the trace; metrics hold the exact totals.
- A counter is per terminal outcome, not per step: step drop-off comes from spans.
- If the application already sends the same count (a Prometheus or StatsD counter, an
  analytics event), say so, name it, and ask whether the spec should extend it, send it
  to Sentry as well, or leave it alone; do not silently double-count.

## Errors: what to send

For each `failed` outcome (not `rejected`), capture the exception or an error event with
the SDK’s capture API, tagged with the coded failure reason and the run ID, and
fingerprinted on the coded reason so issues group by cause rather than by message.
This does not replace the outcome attribute.
If the code already captures the error, tag it instead of capturing twice.

## Acceptance queries to add

- **Logs:** in Explore → Logs, `severity:[warn,error] has:<journey>.failure_reason`,
  grouped by `<journey>.failure_reason`; opening a row shows its trace when it was
  sampled.
- **Metrics:** in Explore → Metrics, `sum` of `<journey>.runs` grouped by outcome; the
  completion rate as an equation, completed runs divided by all runs; `sum` of
  `<journey>.value` where the outcome is not success, for value lost.
- **Errors:** issues filtered by the `<journey>.failure_reason` tag, one issue per coded
  reason.
