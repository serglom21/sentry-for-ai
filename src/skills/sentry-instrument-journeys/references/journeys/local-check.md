# Proving an SDK-recording requirement locally

Read this when a requirement changes what the SDK records (check J23, high-risk tier) and
you are writing its Test line in section 7 of the spec.
The spec is read by someone who may not have this skill, so put the short version of the
recipe in the Test line itself, with the note for the platform you detected.
The repository’s own test setup and guidance win over everything here; the recipe adds no
dependency other than the Sentry SDK.

## The recipe

Observe what the SDK actually sends, at a fake ingest endpoint, rather than through a hook
in the application:

1. **A fake ingest endpoint on localhost.** It accepts `POST` requests on any path,
   decompresses a gzip body, and reads the body as lines: an envelope header, then pairs of
   an item header and an item payload.
   For items of type `transaction`, or `span` (newer SDKs send the segment span instead),
   it records the request path, and it serves the list it recorded.
   Any language will do; it is about 30 lines.
2. **Point the application at it.** Set the DSN in the environment to
   `http://key@127.0.0.1:<port>/1`.
   Do not add a test hook to the application’s Sentry configuration: the point is to test
   the configuration as it will ship.
   If the application hard-codes the DSN, override it in the test only.
3. **Drive the real routes** with the repository’s own test client, or with local
   requests, then flush the SDK and read the list.
4. **Run it twice.** On the unchanged code, the check for the journey step fails; on the
   changed code it passes.
   Run the must-not-appear requests in both runs: they must be absent in both.
5. **Volume.** Count what is recorded for a representative mix of requests and compare it
   with the predicted change in section 7.

A sample rate below 1 hides requests: the test sets it to 1 only when the application’s
configuration reads it from the environment; otherwise say that sampling can hide
results.

A sketch of the endpoint, to adapt to the repository’s language and conventions:

```js
const http = require("node:http");
const zlib = require("node:zlib");
const seen = [];
http.createServer((req, res) => {
  if (req.url === "/__seen") return res.end(JSON.stringify(seen));
  const chunks = [];
  req.on("data", (c) => chunks.push(c));
  req.on("end", () => {
    let body = Buffer.concat(chunks);
    if (req.headers["content-encoding"] === "gzip") body = zlib.gunzipSync(body);
    const lines = body.toString().split("\n");
    for (let i = 1; i + 1 < lines.length; i += 2) {
      const head = JSON.parse(lines[i]), payload = JSON.parse(lines[i + 1]);
      if (head.type === "transaction") seen.push(payload.contexts.trace.data["http.target"]);
      if (head.type === "span") for (const s of payload.items) if (!s.parent_span_id) seen.push(s.attributes["url.path"].value);
    }
    res.end("{}");
  });
}).listen(Number(process.argv[2]), "127.0.0.1");
```

## What it cannot prove

- **Scrubbing.** `[Filtered]` is applied by Sentry’s servers; check attribute names
  statically (J16).
- **Real traffic and production volume.** List them under what was not exercised.
- **Browser and mobile SDKs.** A page needs cross-origin headers on the endpoint, and a
  device needs a route to it; say so rather than assume it works.

## Notes by platform

These were observed with the versions named; check the SDK docs for the one in use.

- **Node (`@sentry/node` 10.52).**
  Incoming requests arrive as `transaction` items.
  By default, responses 301 to 303 and 401 to 403 produce none.
  The owning option is `dropSpansForIncomingRequestStatusCodes` on the HTTP integration; a
  second integration next to the default leaves the default drop in place.
  Instrument with CommonJS, or with the SDK’s own loader for ESM.
- **Python (`sentry-sdk` 3.1, WSGI).**
  Incoming requests arrive as segment `span` items, with `url.path` and
  `http.response.status_code`.
  The generic WSGI middleware records redirects and 401 responses, so no override is
  needed there.
  A framework integration may differ.
- **Any other SDK.**
  Check the SDK docs for how the DSN is read and which item type carries a request.
  Start with the application’s default configuration and note what is recorded before
  proposing an override.

The defaults differ by SDK and by version, which is why a requirement states the behavior
it needs, not the option to set.
