# Checks

What to check for each chosen journey before writing its spec.
Each failed check becomes a requirement; each passed one is listed as present and left
alone. Roles and naming are defined in [`journey-model.md`](journey-model.md).

## Sources

Evaluate against what Sentry received when the MCP is available, and against the code
otherwise. Say which in the spec: the code shows what is called, not what arrives — a
span can be in the code and never reach Sentry (sampled out, disabled SDK, wrong DSN).

- Span names and operations: `search_traces` with fields `span.description` and
  `count()`, then `span.op` and `count()`, sorted by `-count()`, period `30d`.
- Attributes: `search_attributes` with dataset `spans`, once without a query and once
  per journey term (`checkout`, `order`).
- Logs and metrics, unless declined: `search_logs` and `search_metrics` filtered to the
  journey’s names and attributes.
  `source` is `sentry` for SDK attributes and `user` for ones the application added.

## Finding spans that already cover a step

Before marking a step missing, look for a span that already measures it under a name
that is not the journey’s. The code shows these even when Sentry is not connected, and
with the MCP they show in the span names for the step’s route or function.
They come from two places:

- **The application’s own tracing wrapper.** Find it (a helper that starts and ends
  spans, and often a list of span names) and search the step’s call path for calls to
  it, including handlers that finish a unit of work (`on...`, `finish`, `complete`).
- **Generic spans created for a whole class of calls.** A messaging or RPC layer, a
  middleware chain or an HTTP client can name a span after the method it carries, so a
  step that goes through one has a span without any call in its own code.
  Read that layer for how it names spans and when it creates them (for example only when
  a build flag or an active parent span allows it).

For each span found, record its name, where it starts and ends, which outcomes it covers
(only success, only some terminal events), whether it carries data, and what the data
holds. A span that holds a whole object as data, instead of single values, is reported:
it may carry personal data.
Mark the step `present` when the span covers it, `partial: <what it does not cover>`
when it covers some of it, and `missing` only when the call path goes through no span.
Never add a second span for a step a generic span covers; tie the journey to it with the
correlation key or by making the journey span its parent.

## The checks

| ID | Check | Passes when | Impact |
| --- | --- | --- | --- |
| J1 | Start | The root span exists, or for a multi-request journey the first step’s span | Critical |
| J2 | Terminal step | The last step’s span exists | Critical |
| J3 | Every step | Each step’s span exists, including one that already measures it under another name; a span that covers only some outcomes is reported as partial | Per step; default Normal |
| J4 | No dark segment | No run of missing steps sits between two present ones | Important |
| J5 | No name drift | No present span differs from a step name only in punctuation or word order (`checkout.payment_authorized` vs `checkout.payment.authorize`) | Normal |
| J6 | Outcome | The outcome attribute exists, on the root span or the terminal step’s span | Critical |
| J7 | Outcome type | The outcome is a string, not a boolean | Important |
| J8 | Failure reason | A failure-reason attribute exists, when the outcome has non-success values | Important |
| J9 | Value | A value attribute exists, when the journey moves money or a quantity | Important |
| J10 | Value type | The value attribute is a number | Important |
| J11 | Segment | A segment attribute exists | Normal |
| J12 | Correlation key | The correlation key exists, when the journey crosses traces, and every span that carries it gets its value from the same identifier | Critical |
| J13 | Key is the application’s | The correlation key’s `source` is `user` | Low |
| J14 | Linked pages | For a multi-page browser journey: linked traces and consistent sampling are configured | Important |
| J15 | Early rejections | Rejections before the handler (rate limit, captcha, invalid state) record a failure outcome and reason | Important |
| J16 | Scrub-safe names | No attribute key or enumerated value contains a string Sentry’s default scrubbing matches (see the journey model) | Critical |
| J17 | Failures reach Issues | A `failed` outcome captures an error tagged and fingerprinted with the coded failure reason (not for `rejected`) | Important |
| J18 | Failure logs | Unless logs were declined or the spec says why spans are enough: one log per `failed` outcome (and per `rejected` outcome whose reason adds something), with the run ID, step and coded reason, through the logger the failure path already uses | Normal |
| J19 | Journey metrics | Unless metrics were declined or the spec says why spans are enough: a counter per terminal outcome (and value and duration distributions where they apply), with no ID attributes, and no second counter for an outcome the code already counts | Normal |
| J20 | Run sampling | A journey that crosses traces has its runs sampled together (by run, or journey traces at 100%), or the trace sample rate is 100% | Important |
| J21 | Outcome at the true end | The outcome is set where the business result is decided, not at a hand-off, and every way a run can end, including an unhandled error, sets one | Critical |
| J22 | SDK defaults | A requirement that changes an SDK option or default (a status-code or route drop, an ignore list, a sampler, scrubbing) names the default it changes, the evidence that it hides the journey, the option and integration that own it in the SDK version in use, and a local request that shows the change took effect | Critical |

A missing middle step (J4) is worse than a missing last one: its time and drop-off are
counted against the step before it.
Name drift (J5) produces no error and no data, and the fix is a rename, not new code —
report it separately from missing.

J12 fails silently when two spans carry the same key with values that never match.
This happens when one surface holds a request ID and another holds the record ID the
request created, or a UI-generated ID and a server-generated one, and the code names
both `id` or `actionId`. Nothing errors, and the runs simply cannot be joined.
For each span that will carry the key, open the code and name the variable and the line
it comes from, then confirm the variables hold the same identifier by reading where each
is assigned, not by reading its name.
If the identifier is not available yet at an earlier span (a record ID that exists only
after the first step), the spec says at which step it first appears and which span
carries it, and gives the earlier span a different attribute or no key, rather than a
value that will not match.

J20 is a decision for the user, not a missing line of code: show the sample rate and the
options in the journey model (“Sampling a run as a unit”), and record the choice.
Without one, the brief says that per-run questions (Q3, Q7) are answered as ratios of
counts only.

J21 fails when the result arrives later than the code that sets the outcome: a webhook,
a confirmation, a chain, a job.
The hand-off then needs its own non-terminal value (for example `submitted`) and a
requirement on the later path that sets the terminal one; if that path is not
observable, the spec says which value will be reported instead.
It also fails when an unhandled error ends a run with no outcome: the top-level error
path (a `finally` or the framework’s error hook) sets `failed`.

J22 is the check for a spec that edits the SDK instead of adding spans.
The SDK drops some traffic on its own (transactions for redirect and auth-failure
responses, ignored routes, health checks), and a journey step answered that way has a
log line and no span.
The Node SDK’s default drops 301 to 303, 305 to 399 and 401 to 404, and keeps 300 and
304 and the other 4xx; the Python WSGI default records all of them.
Those ranges are for the version the harness pins, so read the installed version’s
default before relying on them.
Before a requirement overrides a default, confirm from the SDK docs for the installed
version which integration owns the option, and use that integration’s own option instead
of adding a second integration next to it: the default one stays installed and keeps
applying its own default.
In the Node SDK the option is `dropSpansForIncomingRequestStatusCodes` on
`httpIntegration`. `httpServerSpansIntegration` takes the same list as
`ignoreStatusCodes`, but configuring it next to the default changes nothing, because the
default still drops what it dropped before.
The option replaces the default list, so the requirement writes the full list of
statuses to drop, not only the ones to keep.
The requirement then says, in its own words: the default being changed, the evidence
(the baseline numbers), the owning integration and option, and “RISK: SDK default”.
Its verification is a real request made locally before and after the change, with the
transaction shown in a captured event; a typecheck and unit tests do not count, and a
status the code cannot produce locally is reported as not exercised.
The same request set also includes a path no route matches and a path the repo’s own
config ignores (a health check, an auth route), and the check passes only if neither
shows up as a new transaction.
Keeping redirects and 401s lets in scanner probes, and requests the config skips on
purpose can appear as stray handler transactions, so the requirement names both as “must
not appear”.

J18 and J19 apply only to the signals settled in Step 3 (see
[`signals.md`](signals.md)); when a signal was declined, the check is not run and not
reported as missing.

## Reading the result

- J1 or J2 missing: the journey is not observable yet; say so first.
- Everything present: there is nothing to add.
  Say so, and do not write a spec with no requirements.
- Low sample rate (below about 5%): a span missing from Sentry may be sampled out rather
  than absent. Mark those findings low confidence and check the code before calling them
  missing.
