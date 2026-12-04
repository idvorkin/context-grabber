import hashlib
import json
import time
from http.server import BaseHTTPRequestHandler, HTTPServer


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


with HTTPServer(("127.0.0.1", 0), Cockpit) as server:
    print(server.server_port, flush=True)
    server.serve_forever()
