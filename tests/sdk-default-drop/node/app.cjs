// The application under test: a plain Node HTTP server with Sentry configured the way
// an application would, DSN from the environment, no test hooks. CommonJS on purpose:
// ESM does not instrument http. Usage: node app.cjs <default|second|owner>
const Sentry = require("@sentry/node");
const http = require("node:http");

const variant = process.argv[2];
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

Sentry.init({ dsn: process.env.SENTRY_DSN, tracesSampleRate: 1, ...(integrations ? { integrations } : {}) });

(async () => {
  const server = http.createServer((req, res) => {
    if (req.url === "/redirect") { res.writeHead(302, { location: "/ok" }); return res.end(); }
    if (req.url === "/unauth") { res.writeHead(401); return res.end(); }
    res.writeHead(200); res.end("ok");
  });
  await new Promise((r) => server.listen(0, r));
  const base = `http://127.0.0.1:${server.address().port}`;
  for (const p of ["/ok", "/redirect", "/unauth", "/api/health", "/auth/login"]) {
    await fetch(base + p, { method: "POST", redirect: "manual" });
  }
  await Sentry.flush(3000);
  server.close();
  process.exit(0);
})();
