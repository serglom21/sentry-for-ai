# Signals: spans, errors, logs and metrics

Which Sentry signals a journey uses, when each one earns its place, and the gate for the
ones that cost the customer quota.
Roles and naming are in [`journey-model.md`](journey-model.md); every rule there
(scrub-safe names, no IDs in names, coded values) applies to logs and metrics too.

## What each signal answers

| Signal | Answers | Sampled? | Gate |
| --- | --- | --- | --- |
| Spans | Where a run went, how long each step took, how it ended | Yes, by the trace sample rate | Tracing must be on |
| Errors | Which failures need someone to fix code, grouped as issues for triage and Seer | No | None: part of every plan |
| Logs | The detail of one failure: provider response, decline code, the inputs that mattered | Not tied to the trace sample rate | Opt-in, confirmed by the user |
| Metrics | Exact counts and values for every run: completion rate, value at risk | Typically sent for every run | Opt-in, confirmed by the user |

Spans are the base and are always in the spec.
Errors are added for `failed` outcomes (code or dependency broke), not for `rejected`
ones (the user or a rule said no): a wrong password is not a bug.

Logs and metrics are worth proposing when:

- the trace sample rate is below 100%, so span counts are estimates and some failed runs
  leave no trace (metrics give the exact count; a log keeps the failure detail);
- the journey is Critical, or moves money, so exact completion and value matter;
- failures need detail a span attribute should not hold (a provider’s decline code and
  message, a validation result) — a log carries it, linked to the trace when there is
  one.

Otherwise say spans are enough, and why.

## The gate for logs and metrics

Logs and Application Metrics are available on Team, Business and Developer plans, with
an included quota and pay-as-you-go beyond it.
Whether a given organization has room for them is a business decision the code cannot
see. Never add them by default.

1. **Look for evidence** with the Sentry MCP, scoped to the project when known:
   - In use: `search_logs` and `search_metrics` with `count()` over `30d`. Data means
     the product is set up for this organization.
   - Quota trouble: `find_dropped_events` with dataset `logs` or `metrics` and outcome
     `rate_limited`. Drops for a quota reason mean adding more volume needs a budget
     conversation first.
2. **Ask the user**, with what you found: “Logs are in use in this org and nothing is
   being dropped for quota.
   Add one log per failed run to checkout?
   Metrics show no data in this org; is Application Metrics on your plan?”
   Offer each signal separately.
3. **Record the answer** in the spec header (`Signals`) and in the journey context file
   (see [`context.md`](context.md)), with who confirmed it and when.
   Without a yes, the spec is spans and errors only, and §8 notes logs and metrics as
   available, once, without repeating the pitch.

If the user or an SE has already recorded the decision in the context file, use it and
say so instead of asking again, but only when it names who confirmed it and when, it is
less than 90 days old, and you have read it back to the user in Step 3. Otherwise ask.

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
