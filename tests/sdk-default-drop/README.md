# SDK default-drop harness

This pins which incoming HTTP requests each Sentry SDK records by default, by observing
the SDK at a fake ingest endpoint on localhost.
The skills in this repo that advise changing an SDK default rely on it: defaults differ per
SDK and per version, so a spec must state the behavior it needs, and this harness is how
we know what the default is.
Run it with `scripts/check-sdk-default-drops.sh`.

## How a case works

1. `ingest.cjs` listens on a local port, accepts Sentry envelopes (gzip or plain), records
   the request path of every `transaction` item and of every segment `span` item, and
   serves the list at `/__seen`.
   SDK 3.x for Python sends segment spans rather than transactions, which is why both are
   read.
2. The application under test is started with `SENTRY_DSN` set to
   `http://key@127.0.0.1:<port>/1` and nothing else changed: it keeps its own Sentry
   configuration, so the real send path is exercised and no per-language fake transport is
   needed.
3. The application serves five paths to itself and exits: `/ok`, `/redirect` (302),
   `/unauth` (401), `/api/health` and `/auth/login` (both 200).
4. The script compares the recorded paths with the expected set for that case.

## Adding a platform

Only add a platform whose behavior you have run.
A case that was not observed is a guess written down as a test.

1. Put a small app under `tests/sdk-default-drop/<platform>/` that configures the SDK the
   way an application would, reads the DSN from `SENTRY_DSN`, serves the five paths
   above (the redirect must not be followed), flushes the SDK, and exits.
   Pin the SDK version in the platform's own manifest.
2. Add one `run "<label>" '<expected paths as sorted JSON>' <command>` line to
   `scripts/check-sdk-default-drops.sh`, and an install step above it if the platform needs
   one.
   Take the expected set from running the app once and reading `/__seen`, then check it
   against the SDK's docs; do not copy it from another platform.
3. Show the case fails: change the expected set and confirm the script exits non-zero.
4. Keep SDK-specific facts out of the skills.
   If the new case changes what a spec should say, that goes in the skill's references in
   a separate pull request.

## What this does not cover

- Sentry's server-side processing, such as default scrubbing, which a local endpoint
  cannot observe.
- Sampling, which the fixtures set to record everything so that drops are the SDK's, not
  the sampler's.
- OpenTelemetry exporters, which do not send Sentry envelopes.
- Platforms that have not been run here.
  The harness runs Node and Python today; Ruby, PHP, Java and Go were not installable in
  the session that wrote this, so they have no case and the skills treat them as unknown.
