# Dashboard, saved queries and monitors: the plan

Turn the journey’s questions into things the team could open every day: a dashboard per
journey, a saved query per question, and monitors on what matters.
The plan is section 10 of the spec.
The skill creates only the dashboard, and only when the user asks (Step 6); saved queries
and monitors stay in the plan for the team to create.

## When

- **With the spec.** Write the plan in the same pass as the spec, in the user’s question
  order. Widgets that group by an attribute with no data yet are fine in a plan; say they
  fill in once the instrumentation is deployed.
- **From existing data.** A plan for a baseline-only dashboard (the journey’s routes and
  issues) can come from Step 4’s data; the team extends it when the instrumentation
  ships.

## Before writing the plan

1. `find_dashboards` (read-only) with the journey’s name. If a dashboard for this journey
   exists, plan additions to it instead of a second dashboard, and say which widgets are
   new.
2. Write the plan: title, project, environment, default period, and one line per widget
   (title, what it shows, which question it answers).
   Scope the dashboard with its project and environment filters, not with filters inside
   widget queries.
3. Say that it is a plan until the user asks for the dashboard; the team can also create it
   with their own access, in the Sentry UI, the CLI or their own MCP client.

## Creating the dashboard (only when the user asks)

It needs write access to dashboards; if the MCP does not have it, say so and leave the plan.

1. If a dashboard for this journey exists, propose `update_dashboard` for the widgets this
   skill planned. Never change or remove widgets the user did not ask about, on a
   dashboard you did not create.
2. Show exactly what will be created (the plan from section 10) and wait for a yes.
3. Create it with `create_dashboard`, `intent: "permanent"`, scoped with `projectSlugs` and
   `environments`. Fetch the dashboard API page (`get_doc` with
   `/api/dashboards/create-a-new-dashboard-for-an-organization/`) for field rules the
   first time in a session.
4. After a timeout or error, run `find_dashboards` before retrying: it may already exist.
5. Report the URL, and record it in `.agents/journeys/CONTEXT.md` and in the brief.

## What goes on it

Personalize from the brief: one widget per question the user asked, in their order, plus
the existing data that helps answer them. Do not add widgets for questions nobody asked.
Use the journey’s real names from the spec, the project and environment from the context
file, and `14d` as the default period unless the user prefers another.

| Widget | Answers | Dataset | Display | Aggregates | Query and grouping |
| --- | --- | --- | --- | --- | --- |
| About this journey | — | text | text | — | Journey, owner, impact, signals, the questions, paths of the brief and spec, and when data starts; end with the line “Built with sentry-instrument-journeys.” |
| Runs by outcome | Q1 | spans | area | `count()` | `span.name:<terminal span>`, grouped by `<journey>.outcome` |
| Failed runs | Q1 | spans | big_number | `count()` | `span.name:<terminal span> <journey>.outcome:failed` |
| Failure reasons | Q2 | spans | categorical_bar | `count()` | `span.name:<terminal span> !<journey>.outcome:completed`, grouped by `<journey>.failure_reason` |
| Runs per step | Q3 | spans | categorical_bar | `count()` | `span.name:<journey>.*`, grouped by `span.name` |
| Slowest steps | Q4 | spans | table | `p95(span.duration)`, `count()` | `span.name:<journey>.*`, grouped by `span.name`, sorted by `-p95(span.duration)` |
| Outcome by segment | Q5 | spans | line | `count()` | `span.name:<terminal span>`, grouped by `<journey>.outcome` and the segment |
| Value lost | Q6 | spans | big_number | `sum(tags[<journey>.value,number])` | `span.name:<terminal span> !<journey>.outcome:completed` |
| Started vs finished | Q7 | spans | two big_number widgets | `count()` | One on the first step’s span, one on the terminal span; their ratio is an estimate unless runs are sampled together |
| Runs by release | Q8 | spans | line | `count()` | `span.name:<terminal span> <journey>.outcome:failed`, grouped by `release` |
| Open issues | Q2 | issue | table | — | `is:unresolved transaction:<journey route>`, sorted by `user` |
| Route health (existing data) | baseline | spans | table | `count()`, `failure_rate()`, `p95(span.duration)` | `is_transaction:true transaction:[<routes>]`, grouped by `transaction` |

When the journey uses logs or metrics, add:

| Widget | Answers | Dataset | Display | Aggregates | Query and grouping |
| --- | --- | --- | --- | --- | --- |
| Failure logs | Q2 | logs | table | `count()` | `severity:[warn,error] has:<journey>.failure_reason`, grouped by `<journey>.failure_reason` |
| Exact runs by outcome | Q1 | tracemetrics | area | `sum(value,<journey>.runs,counter,none)` | Grouped by `<journey>.outcome` |
| Value by outcome | Q6 | tracemetrics | line | `sum(value,<journey>.value,distribution,<unit>)` | Grouped by `<journey>.outcome` |
| Time to complete | Q4 | tracemetrics | line | `p95(value,<journey>.duration,distribution,millisecond)` | — |

With metrics, prefer the metric widgets for counts and value: they count every run, while
span counts are sampled. Keep the span widgets for steps, timing detail and links to
traces.

Notes:

- A numeric custom attribute on spans or logs is written `tags[<name>,number]`, in
  aggregates and in filters alike (`sum(tags[order.total,number])`,
  `has:tags[order.total,number]`); without it, Sentry looks for a string attribute and
  the query fails with “unknown attribute”. String attributes use the plain key.
- Before putting a widget in the plan, run its query once with `search_traces` (or
  `search_logs`, `search_metrics`) when data exists: a query that fails there will fail on
  the dashboard.
- Check each attribute key with `search_attributes` once data exists; before that, use
  the exact keys from the spec.
- Layout: the text widget across the top (`w: 6`), big numbers in one row, charts below.
  At most 30 widgets per dashboard.
- For several journeys, one dashboard per journey keeps each one readable; offer a
  combined overview only if the user asks, with one Runs by outcome widget per journey.

## Saved queries

Plan one saved Explore query per question (the skill does not create them), named after it (“Sign-up: why did runs
fail?”): dataset `spans` (or `logs`, `metrics`), mode `aggregate`, the same query and
grouping as the widget, scoped to the project.
Once the team creates them, they are what the brief’s “Where to look” column links to.

## Monitors

Plan the monitors; the skill does not create them. The team creates them with
`sentry-create-alert`.
Write, per journey, what that skill needs:

- what to watch: failed runs of the terminal span, or the failure-reason count for one
  reason, or `<journey>.runs` with outcome `failed` when metrics are on;
- a starting threshold from the baseline, labelled as a proposal (“failed runs above
  twice the daily average of the last 30 days”), never one you invented without data;
- the owner from the context file, for routing.

The team confirms the threshold and the routing in that skill.
