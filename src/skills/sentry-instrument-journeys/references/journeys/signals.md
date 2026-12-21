# Signals: spans, errors, logs and metrics

Which Sentry signals a journey uses and the role each one plays.
Roles and naming are in [`journey-model.md`](journey-model.md); every rule there
(scrub-safe names, no IDs in names, coded values) applies to logs and metrics too.

## What each signal answers

| Signal | Answers | Sampled? | Proposed for |
| --- | --- | --- | --- |
| Spans | Where a run went, how long each step took, how it ended | Yes, by the trace sample rate | Every journey; tracing must be on |
| Errors | Which failures need someone to fix code, grouped as issues for triage and Seer | No | `failed` outcomes |
| Logs | The detail of one failure: provider response, decline code, the inputs that mattered | Not tied to the trace sample rate | Failure detail on non-success outcomes |
| Metrics | Exact counts and values for every run: completion rate, value at risk | Typically sent for every run | Pure counts and values |

Propose each signal for its role, by default:

- **Spans, always.** Every spec keeps them: the other signals correlate through the
  trace.
- **Errors for `failed` outcomes** (code or dependency broke), not for `rejected` ones
  (the user or a rule said no): a wrong password is not a bug.
- **Logs for failure detail:** one log per non-success terminal outcome, carrying the
  detail a span attribute should not hold (a provider’s decline code and message, a
  validation result), linked to the trace when there is one.
- **Metrics for pure counts:** the `<journey>.runs` counter, plus duration and value
  when the journey has them (see below).

Say in the spec what each one adds for this journey.
They matter most when:

- the trace sample rate is below 100%, so span counts are estimates and some failed runs
  leave no trace (metrics give the exact count; a log keeps the failure detail);
- the journey is Critical, or moves money, so exact completion and value matter.

## Quota and declining

Logs and Application Metrics come with an included quota on Team, Business and Developer
plans, so propose them like spans and errors: do not check quota or ask for a yes before
proposing them. The volume rules below keep them small (one log per non-success run, at
most three metrics).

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
- **One log per non-success terminal outcome**, at `warn` (`rejected`) or `error`
  (`failed`), emitted where the outcome is recorded.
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
- If the application already sends the same count to another metrics system (Prometheus,
  StatsD), say so and ask whether to add it to Sentry too; do not silently double-count.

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
