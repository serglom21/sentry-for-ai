# Handoff prompt

The spec is written for whoever implements it.
Most teams will point their own coding agent at it.
This file is the prompt the skill hands over for that, so the agent starts with the same
rules the spec’s section 0 states, and with the cases where it should stop rather than
guess.

Writing this prompt is part of the spec.
It is text the user copies; the skill does not run it, and it does not implement
anything.

## How the skill uses it

1. Fill the placeholders from the journey: `<journey_id>`, the spec path, the brief
   path, and the sandbox named in the spec’s Effects row.
2. Write the result to `.agents/journeys/<journey_id>-HANDOFF.md`, next to the spec, and
   show it to the user in the final message.
3. Never add anything that is not in the spec or the repository’s own guidance.
   If the spec has no sandbox, leave the placeholder as `NO SANDBOX NAMED` so the agent
   stops on it.

## The prompt

Copy everything below the line.

* * *

Implement the journey spec at `.agents/journeys/<journey_id>-SPEC.md`, and only that.
Read the whole spec first, including section 0 (instructions for the implementer),
section 7 (acceptance criteria) and section 9 (open questions).

Before you change anything:

1. Read this repository’s own guidance (AGENTS.md, CLAUDE.md, CONTRIBUTING, lint and
   test configuration) and follow it.
   Where it conflicts with the spec, or with this prompt, the repository’s guidance wins
   on how to do the work.
   If the conflict is about what the spec requires, stop and report it; do not pick a
   side.
2. Check that the spec still matches the code.
   For each file and line the spec cites, open it and confirm the code is still there.
   If a cited location has moved or changed, find the new one and say so.
   If you cannot find it, stop and ask.
3. Run the existing tests once, so you know what was already failing.

While you work:

- Implement only the numbered requirements in section 4, one at a time.
  Leave everything the spec marks as already present untouched.
- Use span names and attribute keys exactly as written.
  A misspelled key produces no error and no data.
- Use only the APIs in section 5 and avoid those in section 6.
- If the spec names a correlation key, check where each span gets its value: read where
  the variable is assigned and confirm every span uses the same identifier (a request ID
  and a record ID are different identifiers, whatever they are called).
  If they differ, stop and report it.
- If a span the spec asks you to add already exists under another name, do not add a
  second one; stop and report it.
- Never put an ID, URL, email or free text in a span name or operation.
- Instrumentation must not change behavior.
  Keep control flow, return values and thrown errors as they are, rethrow anything you
  catch, and make sure a failure in a Sentry call cannot break the journey.
- If a requirement has no clear place in the code, or it depends on an item in section 9
  marked NEEDS CLARIFICATION, stop and ask.
  Do not guess a name, a location or a value.
- If the repository holds more than one service or package, change only the one the spec
  names.
- If a requirement changes what the SDK does by default (a dropped status code, a sample
  rate, a filter), do not assume the option you would set is the one that applies.
  Follow the spec’s check for it, and report what you observed.

Verification:

- Verify only against the sandbox the spec names: <sandbox from the spec’s Effects row>.
  Never trigger a real effect (a payment, an email, a deploy), and never use production
  credentials or a production DSN.
- Do the checks in section 7 that can run locally.
  Say plainly which ones you could not run, and leave those for the team to check after
  deploy.
- If the spec asks for an automated test, add it, and show that it fails without your
  change.

Finish:

- Work on a branch and leave a pull request for the code owners to review.
  Do not push to the main branch, merge, or deploy.
  Have the owners named in the spec review any change to code that moves money or
  identity.
- Do not set `business_impact` or any attribute the spec does not list.
- Report each requirement with the file and line that implements it, which checks you
  ran and their result, what you could not run, and anything you stopped on.
