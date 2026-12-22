"""Serve the compiled social application."""
import errno
import http.client
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1] / "build/web"
HOST = "localhost:7357"
# Serve the SPA only for known application routes, never unknown API or asset URLs.
APP_PATHS = {"/home", "/explore", "/create", "/notifications", "/bookmarks", "/connect", "/connections", "/spaces", "/profile", "/settings", "/settings/profile"}


class VeyraHost(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def log_message(self, *args):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Cross-Origin-Opener-Policy", "same-origin-allow-popups")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "strict-origin-when-cross-origin")
        super().end_headers()

    def list_directory(self, path):
        self.send_error(404)

    def route(self):
        if self.headers.get("Host") != HOST:
            return self.send_error(403)
        path = urlsplit(self.path).path
        if self.command in ("GET", "HEAD") and path.rstrip("/") in APP_PATHS:
            self.path = "/index.html"
        if self.command == "GET":
            return super().do_GET()
        if self.command == "HEAD":
            return super().do_HEAD()
        return self.send_error(404)

    do_POST = do_GET = do_DELETE = do_HEAD = route


def veyra_running():
    """Check the web build independently of the optional FastAPI service."""
    conn = http.client.HTTPConnection("127.0.0.1", 7357, timeout=2)
    try:
        expected = (ROOT / "index.html").read_bytes()
        conn.request("GET", "/", headers={"Host": HOST})
        response = conn.getresponse()
        return response.status == 200 and response.read(len(expected) + 1) == expected
    except (OSError, http.client.HTTPException):
        return False
    finally:
        conn.close()


if __name__ == "__main__":
    if not (ROOT / "index.html").is_file():
        raise SystemExit("Run bash tool/run_web.sh to build first.")
    try:
        server = ThreadingHTTPServer(("127.0.0.1", 7357), VeyraHost)
    except OSError as error:
        if error.errno != errno.EADDRINUSE:
            raise
        if veyra_running():
            print("Veyra is already running at http://" + HOST)
            print("Save temporary work before refreshing your browser.")
            raise SystemExit(0)
        raise SystemExit(
            "Port 7357 is busy and Veyra could not be verified. "
            "Check the listener with ss -ltnp 'sport = :7357'"
        ) from None
    with server:
        print("Veyra at http://" + HOST, flush=True)
        server.serve_forever()
