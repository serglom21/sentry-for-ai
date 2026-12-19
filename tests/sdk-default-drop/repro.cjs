// Runs a local HTTP server under one Sentry configuration and prints which incoming
// requests produced a transaction. CommonJS on purpose: ESM does not instrument http.
// The DSN is a placeholder; without one, tracing is off. Nothing leaves the process.
const Sentry = require("@sentry/node");
const http = require("node:http");

const variant = process.argv[2];
const seen = [];
const ignoreIncomingRequests = (p) => {
  const x = p.split("?")[0];
  return x === "/api/health" || x.startsWith("/auth/");
};
const range = [404, [305, 399]];

const integrations = {
  default: undefined,
  // A second integration next to the default one: the default keeps its own drop list.
  second: [
    Sentry.httpServerIntegration(),
    Sentry.httpServerSpansIntegration({ ignoreIncomingRequests, ignoreStatusCodes: range }),
  ],
  // The owning integration's own option.
  owner: [Sentry.httpIntegration({ ignoreIncomingRequests, dropSpansForIncomingRequestStatusCodes: range })],
}[variant];

Sentry.init({
  dsn: "https://abc@o0.ingest.sentry.io/1",
  tracesSampleRate: 1,
  transport: () => ({ send: async () => ({}), flush: async () => true }),
  beforeSendTransaction: (e) => { seen.push(e.transaction); return null; },
  ...(integrations ? { integrations } : {}),
});

(async () => {
  const server = http.createServer((req, res) => {
    if (req.url === "/redirect") { res.writeHead(302, { location: "/ok" }); return res.end(); }
    if (req.url === "/unauth") { res.writeHead(401); return res.end(); }
    res.writeHead(200); res.end("ok");
  });
  await new Promise((r) => server.listen(0, r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const paths = ["/ok", "/redirect", "/unauth", "/api/health", "/auth/login"];
  for (const p of paths) await fetch(base + p, { method: "POST", redirect: "manual" });
  await new Promise((r) => setTimeout(r, 800));
  await Sentry.flush(2000);
  const out = {};
  for (const p of paths) out[p] = seen.some((t) => t.endsWith(p));
  console.log(JSON.stringify(out));
  server.close();
  process.exit(0);
})();
