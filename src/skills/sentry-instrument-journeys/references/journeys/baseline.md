# Baseline: what Sentry shows today

Before anything changes, show the team what their own data already says about the
journey, and what it cannot say.
It makes the case for the work with their numbers, gives a before to compare with after,
and often finds a live problem worth fixing first.

Needs the Sentry MCP. Without it, skip the numbers and write the gap statement from the
code alone, saying so.

## Find the journey in existing data

Map each step you cited to what automatic instrumentation already records:

- server routes and handlers: `search_traces` with
  `span.op:http.server is_transaction:true`, grouped by `transaction`, and match the
  journey’s routes (`POST /signup`, `/callback`);
- browser pages: page-load and navigation transactions for the journey’s pages;
- background jobs and queue consumers: their transaction names, if the SDK instruments
  them.

Steps with no matching data are part of the gap; do not guess a match.

A step with log lines or other evidence that it ran but no span is a different finding
from a step that is not instrumented.
Rule out the SDK’s own drops before blaming the code: transactions for redirect and
auth-failure responses (the Node SDK’s default drops 301 to 303, 305 to 399 and 401 to
404; other SDKs and versions differ, so check the installed one), ignored or
health-check routes, a sampler that excludes it, and scrubbing.
Say which one the data points to and how the numbers show it; the spec
then handles it as an SDK-default override (check J22), never as a guess.

## The numbers

Scope every query to the project and production environment from the context file, over
`30d` unless the user wants another period.

| What | Query | Report |
| --- | --- | --- |
| Volume per step | `search_traces`, fields `transaction`, `count()`, filtered to the matched transactions | Runs per step; a sharp drop between consecutive steps is worth showing |
| Failure rate per step | add `failure_rate()` | The share of requests that ended in an error status |
| Latency per step | add `p95(span.duration)` | Slowest steps first |
| Issues in the journey | `search_issues` with `is:unresolved transaction:<name>` per matched transaction, sorted by users | Open issues with occurrences and users impacted, most users first |
| Data actually kept | `find_dropped_events` for `spans`, reason `sample_rate` | The trace sample rate in effect, which qualifies every count above |

Report each number with its period, the query, and a link when the tool returns one.
At a trace sample rate below 100%, say that span counts are estimates.
Never extrapolate, average across steps, or fill a gap with an estimate; if a number is
not in the results, it is not in the baseline.

## The gap statement

End with what the data cannot answer, mapped to the user’s questions:

> Sentry shows `POST /signup` with 41,200 requests and a 1.2% failure rate over the last
> 30 days (sample rate 20%), and two open issues in `signup.go` affecting 310 users.
> It cannot tell you why a sign-up failed in business terms, which users never confirmed
> their email, or whether SSO sign-ups fail more than email ones (Q2, Q7, Q5).

The numbers in that example are illustrative; use only what the queries return.

## How the baseline is used

- **A light version in the candidates table** (Step 2): for each candidate, the failure
  rate of its entry route and its open issues with affected users.
  A journey with live issues may be worth doing first.
  It never sets the impact level, and candidates are still not ordered by traffic.
- **The full baseline for the chosen journeys** (Step 4).
- **Written to the brief** under “Today”, as the before.
- **Live problems are surfaced, not fixed here.** If an issue in the journey affects
  many users, say so and offer to hand it to `sentry-debug-issue`; instrumentation
  continues either way.
- **Re-run after the journey ships**, with the same queries, for the after.
