# Discovering journeys in code

How to find candidate journeys and cite them so the user can check each one.
The definition of a journey is in [`journey-model.md`](journey-model.md).

## 0. Existing specs

If `.agents/journeys/` already holds specs, list their journeys as candidates and check
each one against the code: do the cited steps still exist, and does the spec target this
application’s language and SDK? Keep what checks out, mark what does not, and still look
for journeys they miss (steps 1–3 below).
An existing spec is earlier work to verify, not a decision already made.

## 1. Start from what people wrote down

These name the product’s flows in the team’s own words.
Collect them before reading code:

- **End-to-end tests** — Playwright, Cypress, Detox, Selenium, Capybara spec and
  `describe` names.
- **Analytics events** — calls to the product analytics client (`track(...)`,
  `capture(...)`, `logEvent(...)`) and their event names.
- **Docs** — headings in user-facing docs and READMEs (“Getting started”, “Billing”).
- **Existing Sentry spans** — custom span names already in the code, and, with the MCP,
  in `search_traces`.

When a candidate’s outcomes already appear as analytics events, note which events.
The spec asks the owner whether Sentry should also record them and which is the source
of truth for counts; it does not decide.

Group what you find by vocabulary: `checkout.spec.ts`, `track("Checkout Started")` and a
“Checkout” docs page are one candidate.

## 2. Look for what the tests miss

Revenue and identity flows are often untested and are the ones that matter most.
Look for: sign-up and sign-in, billing and subscription changes, payments, team or
organization invites, provisioning and deletion, data export, anything that signs or
sends.

## 3. Trace each candidate through the code

For each candidate, follow it from entry point (a route, a handler, a form submit, a CLI
command) through the intermediate steps to its effect (a payment call, a database write,
an email sent). Use directory listings, search and file reads.
Do not infer a step from a file or function name alone: open it.

Trace past the entry point: a route or handler is where a step starts, not the step.
Each step records:

- an ID (`payment`), a one-line description, and the surface it runs on (browser,
  backend, worker, mobile);
- evidence: the file path, line and symbol (a function, handler or component in that
  file at that line) that you read;
- whether it has an external effect (money moving, a message sent, something signed or
  published, data deleted), because the spec’s verification plan must not trigger it for
  real.

List steps in execution order.

Include the rejections that happen before the handler: rate limits, captcha, request
validation, expired or invalid state in a callback, authentication middleware.
They are often the most common way a journey fails, and they are easy to miss because
the handler you traced never runs.
Record where each is decided, so the spec can say where the failure gets recorded.

Also record where the true end of the run is decided.
It is often later than the handler you traced: a webhook, a confirmation, a background
job. The outcome belongs there (see the journey model, “Where the outcome is set”).

## 4. Filter

Drop:

- candidates with fewer than two cited steps;
- tests, mocks, stories, fixtures, design systems, marketing or docs sites, example and
  demo apps, benchmarks, CI and developer tooling;
- internal tools, unless the product is one.

Keep a short list of what you dropped and why; the user may disagree.

## 5. Propose, don’t decide

For each remaining candidate, propose:

- a business name (“Checkout”, “Create project”) — not a route or file name;
- why it matters, in one sentence: the consequence if it breaks;
- outcome values and a correlation key — as proposals the user confirms;
- a confidence: high when tests, analytics or docs and the code agree; medium when only
  the code shows it; low when a step is inferred.

Put anything you could not verify in open questions.
Do not set an impact level, and do not order candidates by how often they run.

Five to ten candidates is usually right for one application.
Several signals may be one journey, and one signal may hold several; split a journey
that covers unrelated flows.
