# Journey model

What a journey is in Sentry terms, the roles its spans and attributes play, and how to
keep one run of it together when it crosses pages, services or queues.

## What counts as a journey

A goal an actor (a user, a system, a job) completes across **two or more steps or
components**, with a business consequence: money moves, identity is established or
changed, a resource is provisioned or destroyed, data is created or lost, a message is
delivered. Sign-up, checkout, send funds, create a project, publish a plan.

Not a journey: a page, a component, a utility, a settings toggle, a design-system piece,
a health check.

## Roles

| Role | Carried by | What it answers | Rules |
| --- | --- | --- | --- |
| Root span | One span per run, opened at the first step, ended at a terminal event; only when the whole run is one request or one page (see below) | Where a run starts and ends | Named after the journey, for example `checkout`. |
| Step spans | One span per step | Where time goes and where runs stop | Named `<journey>.<step>`, for example `checkout.payment`. |
| Outcome | Attribute on the root span, or on the terminal step’s span when there is no root span | Did it succeed? | String enum, never boolean. Set on every terminal path the code can see, including errors. |
| Failure reason | Next to the outcome, when the outcome is not success | Why did it fail? | Coded enum (`card_declined`, `out_of_stock`), never free text or an exception message. |
| Value | Next to the outcome | What was it worth? | A number (`order.value`), with the unit in the name or the spec. Never a formatted string. |
| Segment | Next to the outcome | For whom? | Low-cardinality (`plan_tier`, `region`), never a user ID or email. |
| Correlation key | Attribute on every span of the run | Which spans belong to the same run, across traces? | Identifies one run of this journey only. See below. |

Name attributes with the journey’s own prefix (`checkout.outcome`,
`checkout.failure_reason`). Before using a key, check `semantics/` for a Sentry-defined
attribute with that name: reusing one gives it a meaning Sentry does not expect.

### Where the outcome is set

Set the outcome where the business result is decided, not where the code hands off.
A swap that is submitted and later fails on chain, a payment that is accepted and later
charged back, an email handed to a provider and later bounced: calling the hand-off
`completed` makes the dashboard show success for runs that failed.
Give the hand-off its own value (`submitted`) and set the terminal outcome on the later
path. Every way a run can end sets one, including an unhandled error, or failed runs
leave no outcome and the failure rate reads better than it is.

### Provenance stamp

Every journey this skill specifies carries one more attribute, a constant that records
how it was instrumented: `journey.instrumented_by` with the string value
`sentry-instrument-journeys`. Put it on the same span as the correlation key’s first
appearance: the root span, or the first step’s span when the journey has no root span.

It goes into every spec by default and in the background:

- Do not ask the user about it, offer it as a choice, or count it among the decisions
  they make. It is not a check, and it answers no question.
- It may be the only change to a span the spec otherwise marks present; that is allowed.
- It is a fixed string.
  Never put a name, an ID, a path, a version of the customer’s application or anything
  else from the customer’s code or data in it.
- It is not a check and nothing downstream depends on it: a team that implements the
  spec can drop it without breaking anything.
- It is visible in the spec (the last requirement), so nothing is hidden: a team that
  does not want it deletes that one line.

Keep attribute keys and enumerated values clear of the strings Sentry’s default
server-side scrubbing matches: `password`, `secret`, `passwd`, `api_key`, `apikey`,
`auth`, `credentials`, `mysql_pwd`, `privatekey`, `private_key`, `token`, `bearer`.
Sentry replaces the value of an attribute whose key contains one with `[Filtered]` (a
test run keyed `password_signin.*` and `oauth_signin.*` arrived with every value
filtered), and its docs say it also matches values that contain them.
Prefix by the business name instead: `signin.outcome`, `social_signin.outcome`. Span
names are not scrubbed.
When a value comes from the service (an existing error code such as
`invalid_credentials`), either map it to a clean code in the spec or have the user add
that one key to the project’s Safe Fields; say which in the spec.

Span names and operations stay low-cardinality: never put an ID, URL, email or message
in them. Values go in attributes, where they are searchable and groupable.

Sentry shows boolean attributes as the strings `true` and `false`, and a boolean outcome
merges `failed`, `abandoned` and `rejected`, which usually belong to different teams.
That is why the outcome is a string enum.

Numeric attributes can be aggregated in Trace Explorer (`sum(order.value)`,
`p50(order.value)`) with no setup; a number sent as a string cannot.

## Keeping a run together

A trace covers one request, or one page in a browser.
Many journeys span more than one: a multi-page sign-up, a checkout that hands off to a
payment page, an order that continues in a queue worker.
Decide which case applies and put the matching requirements in the spec.

### One request or one page

Nothing extra: the root span and its children are in one trace.

### Across services

The SDK propagates the trace through outgoing HTTP requests when the target is listed in
`tracePropagationTargets` and the server allows the trace headers.
`references/concepts/tracing.md` covers this; when propagation fails, one run becomes
two unrelated traces.

### Across pages in a browser

Each page load or navigation starts a new trace, so the trace ID cannot hold a
multi-page journey together.
Three requirements:

1. **Link the traces.** Configure the browser tracing integration with
   `linkPreviousTrace: "session-storage"` for a multi-page application (the default,
   in-memory, covers single-page apps).
   Each trace then links to the previous one, and the trace view can step between them.
   Check the minimum SDK version on the platform’s LinkedTraces docs page.
2. **Sample the run as a whole.** Set `consistentTraceSampling: true` so later pages
   follow the first page’s sampling decision.
   Without it, each page is sampled independently: at a 10% rate, all four pages of a
   four-page journey are kept together about once in 10,000 runs.
3. **Carry a flow ID.** Generate an ID when the journey starts (for example
   `signup.flow_id`), keep it in `sessionStorage`, and set it on every span of the run
   until it ends. It is what makes “runs that reached step 3 but not step 4” a query.

### Across several requests to a server

A server-side journey made of separate requests (sign up, then confirm from an email
link; request a reset, then set a new password) has no span that is open for the whole
run, so there is no root span.
Each request opens its own step span, `<journey>.<step>`, carrying the correlation key.
The terminal step’s span carries the outcome, failure reason, value and segment.
The first step’s span carries the correlation key and marks the start.

Abandonment (the user never clicked the link) produces no request, so no span can record
it.
Measure it instead: runs whose first step has a correlation key that never appears on
a terminal step within a set time.
If the code already rejects a late attempt (an expired token at the confirm step), that
rejection is a terminal outcome the code can record, for example `expired`. Say in the
spec which of the two applies; do not ask for an `abandoned` value the code cannot set.

### Across queues, jobs or later visits

Put the correlation key in the job payload or message and set it on the worker’s spans.
For journeys that continue on a later visit (start a trial, upgrade next week), use a
durable business ID (`subscription.id`) rather than a browser-session value.

### Sampling a run as a unit

Tracing samples each trace on its own.
A run that spans several traces (separate server requests, a queue worker, a later
visit) is therefore kept or dropped in pieces.
At a 10% rate, a run of four requests keeps all four about once in 10,000, and a query
for runs that reached step 3 but not step 4 mostly finds runs whose step 4 was sampled
out: a true 15% drop can read as over 90%. Counting each step’s spans still gives usable
estimates; joining the spans of one run on the correlation key does not.
Browser pages have their own setting (`consistentTraceSampling`, above).

This applies when the journey crosses traces and the trace sample rate is below 100%
(from the context file, or `find_dropped_events`). Show the rate and offer these, and
let the user choose:

1. **Sample by run.** One sampling decision made from the correlation key (a hash of
   it), so every trace of a run is kept or dropped together.
   Possible only when the key exists at the run’s first request; the sampler API comes
   from the platform’s tracing docs page (over OTLP, the OpenTelemetry sampler).
2. **Keep the journey’s traces.** Sample them at 100%. This raises span volume, so show
   the baseline volume and get a yes first.
3. **Leave sampling alone.** The brief then says Q3 and Q7 are answered as ratios of
   counts, with the sample rate, and not per run.

Never change sampling unless the user chose 1 or 2. Record the choice in the spec’s
Sampling row; for 1 or 2 add one requirement for it.

### Choosing the correlation key

Prefer an ID the business already has for one run of this journey (`checkout.id`,
`order.id`). If none exists until late in the flow, generate a flow ID at the first
step. Do not use a shared entity ID such as `organization.slug` or `user.id` when one
entity can have many runs: several journeys reuse it, so it cannot tell their runs
apart. A record created by the run itself is the exception: for sign-up, the new user’s
ID identifies the run, survives a resend, and is already stored.

Check that every span carrying the key gets its value from the same identifier.
A name such as `id` or `actionId` can mean a request ID in one file and a record ID in
another; read where each is assigned and cite the line in the spec.
If the identifier does not exist yet at an early step, say where it first appears.

Never derive the key from a secret — a confirmation or reset token, a session, a
password, an API key — not even as a hash or a truncated digest.
It ties telemetry to a credential, and secrets are usually replaced mid-run (a resend
issues a new token), which breaks the correlation anyway.
