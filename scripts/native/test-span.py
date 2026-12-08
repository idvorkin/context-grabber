#!/usr/bin/env python3
"""Stories 1927-1929 (bead context-grabber-30h7): span.py run against a tiny local collector.

The trace id comes from the bead, the parent from SPAN_PARENT (else the bead's top span), nested wraps nest, the
command's output and exit code pass through with the collector up, down or slow, and nothing is sent without a bead.
"""

import hashlib
import http.server
import json
import os
import socket
import subprocess
import sys
import tempfile
import threading
import time

SPAN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "span.py")
BEAD = "context-grabber-30h7"
failed = 0


def check(name, ok, detail=""):
    global failed
    print(("ok   " if ok else "FAIL ") + "span: " + name + ("" if ok else f" ({detail})"))
    failed |= not ok


class Collector(http.server.BaseHTTPRequestHandler):
    bodies = []
    delay = 0.0
    # Bead context-grabber-qzxq: the slow-collector check's request is still asleep in its handler when the wrapper has
    # given up on it (~2 s of its delay). Its body used to land in whichever later check was running when it woke, a
    # second span where one was wanted (load stretched the checks into that window), and its reply went to a closed
    # socket (BrokenPipeError). Each check is a round: a request keeps only to the round its connection was accepted in.
    round = 0

    def do_POST(self):  # noqa: N802
        mine = self.server.rounds.pop(self.request)
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if Collector.delay:
            time.sleep(Collector.delay)
        if mine == Collector.round:
            Collector.bodies.append((self.path, json.loads(body)))
        try:
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"{}")
        except (BrokenPipeError, ConnectionResetError):
            pass  # the slow check's client stopped waiting, as it should

    def log_message(self, *args):
        pass


class Server(http.server.ThreadingHTTPServer):
    """Notes each connection's round as it is accepted, on the serving thread, before its handler thread starts."""

    def __init__(self, *args):
        super().__init__(*args)
        self.rounds = {}

    def process_request(self, request, client_address):
        self.rounds[request] = Collector.round
        super().process_request(request, client_address)


def fresh():
    """A new check: earlier rounds' late requests no longer count."""
    Collector.round += 1
    Collector.bodies.clear()


server = Server(("127.0.0.1", 0), Collector)
threading.Thread(target=server.serve_forever, daemon=True).start()
UP = f"http://127.0.0.1:{server.server_address[1]}"
sock = socket.socket()
sock.bind(("127.0.0.1", 0))
DOWN = f"http://127.0.0.1:{sock.getsockname()[1]}"  # bound, never listening: refused
sock.close()
state = tempfile.mkdtemp(prefix="span-test.")


def run(args, collector=UP, **env):
    e = {k: v for k, v in os.environ.items() if k not in ("BEAD", "SPAN_PARENT", "SPAN_ATTEMPT", "BUILD_LANE",
                                                           "HOST_LANE", "LANE")}
    e.update(PIPELINE_TRACES=collector, SPAN_STATE_DIR=state, **env)
    fresh()
    t = time.monotonic()
    p = subprocess.run([sys.executable, SPAN] + args, env=e, capture_output=True, text=True, timeout=30)
    return p, time.monotonic() - t


def spans():
    return [s for _, b in Collector.bodies for rs in b["resourceSpans"] for ss in rs["scopeSpans"] for s in ss["spans"]]


def attrs(span):
    return {a["key"]: next(iter(a["value"].values())) for a in span["attributes"]}


trace = hashlib.sha256(BEAD.encode()).hexdigest()[:32]
root = hashlib.sha256((BEAD + ":root").encode()).hexdigest()[:16]
check("the test vector holds", trace == "a4500aecfa81f62baf9954bba792d4e5" and root == "cb884b59e4d97587")

p, _ = run([BEAD, "test", "simulator=iPhone 17", "--", "sh", "-c", "echo out; echo err >&2; exit 3"],
           SPAN_ATTEMPT="2", BUILD_LANE="3")
s = spans()
check("output and exit code pass through", p.stdout == "out\n" and p.stderr == "err\n" and p.returncode == 3,
      f"{p.returncode} {p.stdout!r} {p.stderr!r}")
check("one span to /v1/traces", len(s) == 1 and Collector.bodies[0][0] == "/v1/traces", Collector.bodies)
if s:
    a = attrs(s[0])
    res = Collector.bodies[0][1]["resourceSpans"][0]["resource"]["attributes"]
    check("the trace id is the bead's", s[0]["traceId"] == trace, s[0]["traceId"])
    check("with no SPAN_PARENT the parent is the bead's top span", s[0].get("parentSpanId") == root, s[0])
    check("service is pipeline", res == [{"key": "service.name", "value": {"stringValue": "pipeline"}}], res)
    check("attributes: bead, step, lane, exit code, attempt, simulator",
          a.get("bead") == BEAD and a.get("step") == "test" and a.get("lane") == "build 3"
          and a.get("exit_code") == "3" and a.get("attempt") == "2" and a.get("simulator") == "iPhone 17", a)
    check("a failed step is an error", s[0]["status"]["code"] == 2, s[0]["status"])
    check("start before end", int(s[0]["startTimeUnixNano"]) <= int(s[0]["endTimeUnixNano"]), s[0])

p, _ = run([BEAD, "build", "--", "true"], SPAN_PARENT="00112233aabbccdd")
s = spans()
check("SPAN_PARENT names the parent", len(s) == 1 and s[0].get("parentSpanId") == "00112233aabbccdd", s)
check("a passed step is ok with exit 0", p.returncode == 0 and s and s[0]["status"]["code"] == 1, s)

p, _ = run([BEAD, "outer", "--", sys.executable, SPAN, BEAD, "inner", "--", "sh", "-c", "exit 0"])
s = {x["name"]: x for x in spans()}
check("a nested wrap is its parent's child",
      set(s) == {"outer", "inner"} and s["inner"]["parentSpanId"] == s["outer"]["spanId"]
      and s["outer"]["parentSpanId"] == root, s)

p, _ = run(["", "test", "--", "sh", "-c", "echo hi; exit 4"])
check("no bead: nothing sent, the command runs", not Collector.bodies and p.returncode == 4 and p.stdout == "hi\n",
      (Collector.bodies, p.returncode))
p, _ = run([BEAD, "test", "--", "sh", "-c", "exit 5"], collector="")
check("no collector: nothing sent, the command runs", not Collector.bodies and p.returncode == 5)
p, _ = run(["mark", "", "review-round"])
check("no bead: mark sends nothing", not Collector.bodies and p.returncode == 0)

p, took = run([BEAD, "test", "--", "sh", "-c", "echo x; exit 6"], collector=DOWN)
check("collector down: exit code and output pass, nothing printed",
      p.returncode == 6 and p.stdout == "x\n" and p.stderr == "" and took < 3, (p.returncode, p.stderr, took))

Collector.delay = 30
p, took = run([BEAD, "test", "--", "sh", "-c", "sleep 1; exit 7"])
Collector.delay = 0
# The bound is deliberately loose: it tells "didn't wait for the slow collector" (about 1 + 2 s) from "waited" (over
# 31 s), not how close to 2 s the wrapper gave up; a tight bound failed under load at 4.5-4.7 s.
check("collector slow: returns about 2 s after the command, not when the collector answers",
      p.returncode == 7 and took < 13, took)

p, _ = run([BEAD, "test", "--", "no-such-command-xyz"])
check("a missing command exits 127 and still sends", p.returncode == 127 and len(spans()) == 1, p.returncode)

p, _ = run(["start", BEAD])
time.sleep(0.05)
p, _ = run(["finish", BEAD, "0"])
s = spans()
check("finish sends the bead's top span, from start",
      len(s) == 1 and s[0]["spanId"] == root and "parentSpanId" not in s[0] and s[0]["traceId"] == trace
      and int(s[0]["endTimeUnixNano"]) - int(s[0]["startTimeUnixNano"]) >= 40_000_000, s)

p, _ = run(["mark", BEAD, "review-round", "--start", str(int(time.time() * 1000) - 60_000), "--exit", "0", "round=1"])
s = spans()
check("mark sends a span from --start, under the top span",
      len(s) == 1 and s[0]["name"] == "review-round" and s[0]["parentSpanId"] == root
      and attrs(s[0]).get("round") == "1"
      and int(s[0]["endTimeUnixNano"]) - int(s[0]["startTimeUnixNano"]) >= 59_000_000_000, s)

p, _ = run(["mark", BEAD, "install", "sha=01234567", "round=2"])
s = spans()
vals = {a["key"]: a["value"] for a in s[0]["attributes"]} if len(s) == 1 else {}
check("an all-digit sha stays a string, a numeric key is an int",
      vals.get("sha") == {"stringValue": "01234567"} and vals.get("round") == {"intValue": "2"}, vals)

# A stopped command: SIGTERM to the wrapper reaches the command, and the wrapper exits as it did.
e = dict(os.environ, PIPELINE_TRACES=UP, SPAN_STATE_DIR=state)
fresh()
# Bead context-grabber-qzxq: stopped once the command is running, not a fixed 0.5 s in: under load the wrapper's own
# start took longer, and the stop then came before it had set up (exit -15).
ready = os.path.join(state, "stopped.ready")
proc = subprocess.Popen(
    [sys.executable, SPAN, BEAD, "stopped", "--", "sh", "-c", 'touch "$1"; exec sleep 30', "_", ready], env=e)
waited = 0.0
while not os.path.exists(ready) and waited < 60:
    time.sleep(0.05)
    waited += 0.05
proc.terminate()
rc = proc.wait(timeout=10)
check("a stopped command: the wrapper exits 143 and sends", rc == 143 and len(spans()) == 1, rc)

server.shutdown()
sys.exit(1 if failed else 0)
