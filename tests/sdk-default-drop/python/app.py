"""The application under test: a plain WSGI app with Sentry configured the way an
application would, DSN from the environment, no test hooks."""
import os
import threading
import urllib.request
from wsgiref.simple_server import WSGIRequestHandler, make_server

import sentry_sdk
from sentry_sdk.integrations.wsgi import SentryWsgiMiddleware

sentry_sdk.init(dsn=os.environ["SENTRY_DSN"], traces_sample_rate=1.0)


def app(environ, start_response):
    path = environ["PATH_INFO"]
    if path == "/redirect":
        start_response("302 Found", [("Location", "/ok")])
        return [b""]
    if path == "/unauth":
        start_response("401 Unauthorized", [])
        return [b""]
    start_response("200 OK", [])
    return [b"ok"]


class Quiet(WSGIRequestHandler):
    def log_message(self, *args):
        pass


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


server = make_server("127.0.0.1", 0, SentryWsgiMiddleware(app), handler_class=Quiet)
threading.Thread(target=server.serve_forever, daemon=True).start()
opener = urllib.request.build_opener(NoRedirect)
for path in ["/ok", "/redirect", "/unauth", "/api/health", "/auth/login"]:
    try:
        opener.open(urllib.request.Request(f"http://127.0.0.1:{server.server_port}{path}", data=b"x"))
    except Exception:
        pass
sentry_sdk.flush(5)
