"""Exercise the actual Envoy listener against a disposable CrossPoint stand-in."""

import http.client
import http.server
import json
from pathlib import Path
import socket
import socketserver
import subprocess
import sys
import threading
import time


class Origin(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass  # Unix sockets have no IP address for the default request logger.

    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps([self.path, dict(self.headers)]).encode())

    do_PUT = do_GET
    do_POST = do_GET


def request(path, method="GET", status=200, host="reader.example.invalid"):
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(5)
        sock.connect("envoy.sock")
        client = http.client.HTTPConnection(host)
        client.sock = sock
        client.request(method, path, headers={
            "authorization": "Basic fixture",
            "cf-access-client-secret": "fixture",
            "cf-access-jwt-assertion": "fixture",
            "x-forwarded-proto": "http",
        })
        response = client.getresponse()
        assert response.status == status, (method, path, response.status)
        if status == 200:
            assert "no-store" in response.getheader("cache-control")
            upstream, headers = json.load(response)
            assert headers["authorization"] == "Basic fixture"
            assert headers["x-forwarded-proto"] == "https"
            assert not any(h.startswith("cf-access-") for h in headers)
            return upstream


def check():
    root = "http%3A%2F%2Fopdshelf%3A3000%2F"
    link = "/opds/12?u=" + root
    assert request("/opds/12") == link
    for path in (
        "/opds", "/users/auth", link, link + "opds%2Fbooks%3Fpage%3D2",
        link + "download%2FExample%2520Book.epub", link + "thumb%2Fbook.epub",
        link + "cover%2Fbook.epub%3Fv%3D1",
        "/opds/12?q=hello%20world&u=" + root + "opds%2Fsearch%3Fq%3D%7BsearchTerms%7D",
        "/syncs/progress/" + "a" * 32 + "?position_kinds=locator,percentage",
        "/api/v1/bookmarks/abc?limit=1&cursor=0", "/api/v1/clippings/abc?format=reader",
    ):
        assert request(path) == path
    for path in ("/syncs/progress", "/api/v1/bookmarks/abc", "/api/v1/clippings/abc", "/api/v1/stats/sessions"):
        assert request(path, "PUT") == path
    for path in (
        "/", "/app/", "/admin", "/api/v1/opds/sources", "/opds/crosspaper",
        "/opds/12?u=http%3A%2F%2Fother%2F", "/opds/12?extra=1",
        link + "&u=other", link + "admin", link + "api%2Fbooks",
        link + "download%2F..%2Fadmin", link + "opds%2F%252E%252E%2Fadmin",
        link + "opds%2F..%5Cadmin", link + "cover%2F..%0A%2Fadmin",
        "/opds/12?q=..&u=" + root + "opds%2F%7BsearchTerms%7D%2Fadmin",
    ):
        request(path, status=404)
    request("/users/create", "POST", 404)
    request("/opds/12", "PUT", 404)
    request("/opds", status=404, host="other.example.invalid")


listener = Path(sys.argv[1]).read_text().replace("/run/crosspoint-reader/", f"{Path.cwd()}/")
Path("cluster.yaml").write_text(f"""
static_resources:
  clusters:
    - name: crosspoint-sync
      connect_timeout: 1s
      load_assignment:
        cluster_name: crosspoint-sync
        endpoints:
          - lb_endpoints:
              - endpoint:
                  address:
                    pipe: {{ path: "{Path.cwd()}/origin.sock" }}
""")
with socketserver.UnixStreamServer("origin.sock", Origin) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    with subprocess.Popen(["envoy", "-c", "cluster.yaml", "--config-yaml", listener,
                           "--concurrency", "1", "--disable-hot-restart", "-l", "error"]) as envoy:
        try:
            for _ in range(100):
                if Path("envoy.sock").exists() or envoy.poll() is not None:
                    break
                time.sleep(0.05)
            check()
        finally:
            envoy.terminate()
