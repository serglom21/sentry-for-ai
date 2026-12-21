# Specs for OpenTelemetry apps (OTLP)

Read this when the application already traces with OpenTelemetry and the user chose to
keep it and send to Sentry over OTLP (Step 1). Everything below was read from Sentry’s
OTLP pages on 2026-12-19; the fetch tool served stored copies dated 2026-12-01 and
2026-12-04 for the traces and logs pages.
The pages change, so fetch them again when writing a spec, and treat a mismatch as the
page being right.

- Overview: https://docs.sentry.io/concepts/otlp.md
- Direct export, traces: https://docs.sentry.io/concepts/otlp/direct/traces.md
- Direct export, logs: https://docs.sentry.io/concepts/otlp/direct/logs.md
- Through a Collector: https://docs.sentry.io/concepts/otlp/forwarding.md
- Sentry SDK and OpenTelemetry in one service:
  https://docs.sentry.io/concepts/otlp/sentry-with-otel.md

## What the docs say, and what the spec does with it

| Docs say | The spec then |
| --- | --- |
| Traces and logs are supported; Sentry does not support OTLP metrics | Leaves journey metrics out, or adds the Sentry SDK alongside for them if the user agrees (`signals.md`). |
| Span events are not supported: all of them are dropped at ingestion | Records a step’s outcome as span attributes and span status, never as a span event. An outcome kept only in an event never arrives. |
| Array attributes and span links are only partly supported: they are shown but cannot be searched, filtered or aggregated | Uses single-value attributes for every key a query, dashboard or check relies on. |
| Direct export sends to the project’s OTLP endpoints for traces and logs, with the public key in the `x-sentry-auth` header | Takes the endpoint and key from the user’s project settings (Client Keys), and names the environment variable in the spec instead of copying a value into it. |
| For sampling, transforming or routing to several projects, use a Collector | Puts sampling and filtering in the OpenTelemetry SDK or the Collector, not in a Sentry option. |
| With `propagateTraceparent`, the frontend’s sampling decision travels in the header, and a parent-based sampler honors it, skipping a Collector’s tail sampling | Says so when the journey starts in a Sentry-instrumented frontend and the backend uses OTLP: set the sampler to always-on in the backend to keep tail sampling. |
| When a Sentry SDK and OpenTelemetry run in one service, the OTLP integration sends the OTel spans and attaches Sentry errors to the active OTel trace | Uses that integration, listing the supported SDKs from the page, rather than two exporters. |

## What the docs do not say

Do not fill these in from memory.
Where a requirement depends on one, mark it NEEDS CLARIFICATION and send the implementer
to the page for the platform:

- how the OpenTelemetry resource attributes for release, environment and service name
  map to Sentry’s fields (needed for the release requirement in `questions.md`, Q8);
- whether Sentry’s default scrubbing of sensitive-looking key names applies to OTLP
  attributes (it is documented for Sentry SDK data; for OTLP it is untested here, so
  test with a span before relying on it);
- how a failure is recorded so it becomes an issue, when only OpenTelemetry is in use.

## Verifying locally

The fake-ingest approach for Sentry SDKs captures the SDK’s envelopes, which an
OpenTelemetry exporter does not send.
For an OTLP app, the check needs a receiver for the exporter’s OTLP protocol on a local
address, with the exporter’s endpoint pointed at it.
This repository has not run that path; the spec must say so in its “not exercised
locally” list rather than imply it was checked, and must not claim that the exporter,
the sampler or the resource attributes behave as intended until someone has looked at
real data in Sentry.
