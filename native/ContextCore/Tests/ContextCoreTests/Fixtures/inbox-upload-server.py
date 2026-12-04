import hashlib
import json
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Cockpit(BaseHTTPRequestHandler):
    posts = []

    def reply(self, body, status=200, location=None):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        if location:
            self.send_header("Location", location)
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/observed":
            self.reply(self.posts)
        else:
            self.reply({}, 404)

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        if length >= 100 * (1 << 20):
            time.sleep(0.05)
        digest = hashlib.sha256()
        remaining = length
        attachments = None
        while remaining:
            chunk = self.rfile.read(min(1 << 20, remaining))
            if not chunk:
                break
            remaining -= len(chunk)
            digest.update(chunk)
            if self.path == "/chat":
                attachments = json.loads(chunk).get("attachments")
        self.posts.append({
            "path": self.path,
            "bytes": length - remaining,
            "contentLength": length,
            "name": self.headers.get("X-Attachment-Name"),
            "sha256": digest.hexdigest(),
            "attachments": attachments,
        })
        if self.path == "/redirect/attachments":
            self.reply({}, 307, f"http://127.0.0.1:{self.server.server_port}/landed")
        elif self.path == "/chat":
            self.reply({"ok": True, "thread": "igor2-88g.9"})
        else:
            self.reply({"ok": True, "ref": "2026-12-03/0123456789abcdef.bin"})

    def log_message(self, *_):
        pass


def exit_with_the_tests(parent):
    # Ends with the test run that started it, or after five minutes, whichever is first, so it never outlives a test.
    deadline = time.monotonic() + 300
    while os.getppid() == parent and time.monotonic() < deadline:
        time.sleep(0.5)
    os._exit(0)


threading.Thread(target=exit_with_the_tests, args=(os.getppid(),), daemon=True).start()
with ThreadingHTTPServer(("127.0.0.1", 0), Cockpit) as server:
    server.daemon_threads = True
    print(server.server_port, flush=True)
    server.serve_forever()
