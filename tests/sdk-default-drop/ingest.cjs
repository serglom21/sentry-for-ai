// A fake Sentry ingest endpoint. It accepts envelopes on any path, records the request
// path of every incoming-request transaction (or segment span, which newer SDKs send
// instead), and serves the list at GET /__seen. Node only, no dependencies.
// Usage: node ingest.cjs <port>
const http = require("node:http");
const zlib = require("node:zlib");

const seen = [];

function record(item, payload) {
  if (item.type === "transaction") {
    const data = (payload.contexts && payload.contexts.trace && payload.contexts.trace.data) || {};
    const path = data["http.target"] || (payload.request && payload.request.url && new URL(payload.request.url).pathname);
    if (path) seen.push(path.split("?")[0]);
  } else if (item.type === "span") {
    for (const span of payload.items || []) {
      if (span.parent_span_id || span.is_segment === false) continue;
      const attr = span.attributes && span.attributes["url.path"];
      if (attr && attr.value) seen.push(String(attr.value).split("?")[0]);
    }
  }
}

http
  .createServer((req, res) => {
    if (req.method === "GET" && req.url === "/__seen") {
      res.writeHead(200, { "content-type": "application/json" });
      return res.end(JSON.stringify(seen));
    }
    const chunks = [];
    req.on("data", (c) => chunks.push(c));
    req.on("end", () => {
      let body = Buffer.concat(chunks);
      try {
        if (req.headers["content-encoding"] === "gzip") body = zlib.gunzipSync(body);
        else if (req.headers["content-encoding"] === "deflate") body = zlib.inflateSync(body);
      } catch {}
      const lines = body.toString("utf8").split("\n");
      // Envelope: a header line, then (item header, item payload) line pairs.
      for (let i = 1; i + 1 < lines.length; i += 2) {
        try {
          record(JSON.parse(lines[i]), JSON.parse(lines[i + 1]));
        } catch {}
      }
      res.writeHead(200, { "content-type": "application/json" });
      res.end("{}");
    });
  })
  .listen(Number(process.argv[2]), "127.0.0.1");
