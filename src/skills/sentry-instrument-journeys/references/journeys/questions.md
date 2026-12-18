# Questions first

A journey is instrumented so someone can answer questions about it.
Start from those questions, derive every requirement from one, and hand the team a brief
that says what they will be able to answer and how.

## Asking

For each chosen journey, ask the user what they want to be able to answer once it ships,
and offer the starter set below so they can pick instead of inventing.
Ask once, for all chosen journeys together.
If an SE or an earlier run recorded questions in `.agents/journeys/CONTEXT.md`, start
from those.

Starter questions — adapt the wording to the journey and keep the user’s own phrasing
when they give it:

| # | Question | Needs |
| --- | --- | --- |
| Q1 | How many runs completed, failed or were rejected, per day? | Outcome on the terminal span; a runs counter if metrics are on |
| Q2 | Why did they fail? | Coded failure reason; errors for `failed` runs |
| Q3 | Where do runs stop? | A span per step, and the run ID across requests or pages; across traces, runs sampled together or step counts read as estimates |
| Q4 | Which step is slow? | Step spans (timing comes with them) |
| Q5 | Is it worse for some users? (plan, platform, region, method) | A segment attribute with the dimension they name |
| Q6 | What did failures cost? | A numeric value attribute; a value distribution if metrics are on |
| Q7 | How many never finish? | The run ID on first and terminal steps; abandonment measured by query; across traces, runs sampled together |
| Q8 | Did a release make it worse? | The release set on every event: the SDK’s `release` option, or for OpenTelemetry the resource attribute Sentry maps to it (check the OTLP docs) |

Add the team’s own questions as Q9 onward.
A question that needs a dimension (Q5) is only useful with the dimension named: ask
which one.

## From questions to requirements

- **Every requirement traces to a question.** The spec writes it next to the requirement
  (`answers Q2, Q5`). The exceptions are the ones every journey needs to be measurable
  at all: the start and terminal spans and the outcome (checks J1, J2, J6), and the
  safety rules (no personal data, scrub-safe names).
- **No question, no requirement.** If nobody asked for a value or a segment, leave it
  out and list it in the brief as available later.
  A smaller spec the team asked for beats a complete one they did not.
- **Each question gets a query.** The spec’s acceptance criteria are one query per
  question, in the order the user ranked them, using the journey’s names and the project
  and environment from the context file.
- **A question the signals cannot answer is said plainly.** “How many never finish” over
  several requests needs the run ID on both ends; “exact counts at a 10% sample rate”
  needs metrics. If the needed signal was declined, say what the answer will and will not
  be.

## The brief

Write `.agents/journeys/<journey_id>-BRIEF.md` next to the spec.
It is for the people who asked the questions, not whoever implements the spec:
one page, no code.

```markdown
# <Journey name>: what you can answer

Impact: <level, set by user> · Owner: <team> · Signals: <spans, errors, logs, metrics>
Dashboard: <URL if created in Step 6, or planned in spec §10>

## Today
<The baseline: what Sentry already shows for this journey and what it cannot tell you.
See baseline.md. Numbers come from Sentry queries, with the period and query.>

## After this ships
| # | Question | Where to look | Query |
| --- | --- | --- | --- |
| Q1 | How many sign-ups failed yesterday, and why? | Explore → Traces | `span.name:signup.confirm` grouped by `signup.outcome`, `signup.failure_reason` |

## Not covered
<Questions asked but not answerable with the chosen signals, and why. Things available
later (a value attribute, metrics) if someone asks.>

## Status
<specced on date; the team updates this when they ship>
```

Show the user the brief together with the spec’s requirements: it is the version most
people will read.
