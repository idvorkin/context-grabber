#!/usr/bin/env python3
"""Stories 1927-1929 (bead context-grabber-30h7): the pipeline's steps as spans, one trace per bead.

Usage:
  span.py <bead> <name> [key=value ...] -- <command ...>
      Runs the command with its output untouched and exits with its exit code (128+N when signal N ended it), then
      sends one span for it. With no bead (an empty argument) or no collector, it just runs the command (exec).
  span.py start <bead>                      remembers when the bead's work began (for finish)
  span.py finish <bead> [exit code]         sends the bead's top span, from start (or now) to now
  span.py mark <bead> <name> [--start <unix ms>] [--end <unix ms>] [--exit <code>] [key=value ...]
      sends a span after the fact: a review round the pipeline ran, say. Without --start it is a moment.

The contract (Larry's VM emits into the same traces):
  trace id      sha256(bead id's UTF-8 bytes, no newline) in hex, the first 32 characters
  top span id   sha256(bead id + ":root") in hex, the first 16 characters
  parent        SPAN_PARENT (16 hex), else the top span; a wrapped command runs with SPAN_PARENT set to its span
  service       "pipeline"; attributes bead, step, lane, host, exit_code, attempt (SPAN_ATTEMPT, default 1), and the
                key=value pairs given. Never command lines, prompts, diffs or file contents.
The collector: PIPELINE_TRACES (its base address; empty means off), else the first line of the gitignored
scripts/native/pipeline-spans.local here, else the main checkout's copy. Spans are OTLP/JSON POSTed to
<base>/v1/traces. Sending takes at most SPAN_TIMEOUT seconds (2), prints nothing and never changes the exit code.
SPAN_STATE_DIR (~/tmp/agent/spans) holds start's times.
"""

import hashlib
import json
import os
import re
import secrets
import signal
import socket
import subprocess
import sys
import threading
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
HEX16 = re.compile(r"^[0-9a-f]{16}$")
ADDRESS = re.compile(r"^https?://[A-Za-z0-9.:_/-]+$")


def trace_id(bead):
    return hashlib.sha256(bead.encode()).hexdigest()[:32]


def root_id(bead):
    return hashlib.sha256((bead + ":root").encode()).hexdigest()[:16]


def collector():
    if "PIPELINE_TRACES" in os.environ:
        candidates = [os.environ["PIPELINE_TRACES"]]
    else:
        candidates = []
        files = [os.path.join(HERE, "pipeline-spans.local")]
        try:
            common = subprocess.run(
                ["git", "-C", HERE, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                capture_output=True, text=True, timeout=2,
            ).stdout.strip()
            if common:
                files.append(os.path.join(os.path.dirname(common), "scripts", "native", "pipeline-spans.local"))
        except (OSError, subprocess.SubprocessError):
            pass
        for path in files:
            try:
                with open(path) as f:
                    candidates.append(f.readline())
                break
            except OSError:
                continue
    for address in candidates:
        address = address.strip().rstrip("/")
        if ADDRESS.match(address):
            return address if address.endswith("/v1/traces") else address + "/v1/traces"
    return None


def value(v):
    if isinstance(v, int):
        return {"intValue": str(v)}
    return {"stringValue": str(v)}


def lane():
    if os.environ.get("LANE"):
        return os.environ["LANE"]
    if os.environ.get("BUILD_LANE"):
        return "build " + os.environ["BUILD_LANE"]
    if os.environ.get("HOST_LANE"):
        return "host " + os.environ["HOST_LANE"]
    return None


def pairs(args):
    out = {}
    for arg in args:
        if "=" not in arg:
            raise SystemExit(f"span: {arg!r} is not key=value")
        k, v = arg.split("=", 1)
        numeric = k in ("round", "exit_code", "attempt") or k.endswith("_count")
        out[k] = int(v) if numeric and re.fullmatch(r"-?\d{1,15}", v) else v
    return out


def payload(bead, name, span_id, parent, start_ns, end_ns, code, extra):
    attempt = os.environ.get("SPAN_ATTEMPT", "1")
    attrs = {"bead": bead, "step": name, "host": socket.gethostname().split(".")[0],
             "attempt": int(attempt) if attempt.isdigit() else attempt}
    if lane():
        attrs["lane"] = lane()
    if code is not None:
        attrs["exit_code"] = code
    attrs.update(extra)
    span = {
        "traceId": trace_id(bead), "spanId": span_id, "name": name, "kind": 1,
        "startTimeUnixNano": str(start_ns), "endTimeUnixNano": str(max(end_ns, start_ns)),
        "attributes": [{"key": k, "value": value(v)} for k, v in attrs.items()],
        "status": {"code": 2 if code else 1},
    }
    if parent:
        span["parentSpanId"] = parent
    return {"resourceSpans": [{
        "resource": {"attributes": [{"key": "service.name", "value": value("pipeline")}]},
        "scopeSpans": [{"scope": {"name": "pipeline-spans"}, "spans": [span]}],
    }]}


def send(address, body):
    """POSTs, giving up after SPAN_TIMEOUT seconds in all (a socket timeout alone is per read). Silent."""
    try:
        limit = float(os.environ.get("SPAN_TIMEOUT", "2"))
    except ValueError:
        limit = 2.0

    def post():
        try:
            req = urllib.request.Request(address, data=json.dumps(body).encode(),
                                         headers={"Content-Type": "application/json"}, method="POST")
            urllib.request.urlopen(req, timeout=limit).read()
        except Exception:  # noqa: BLE001 - a collector's trouble is never the step's
            pass

    t = threading.Thread(target=post, daemon=True)
    t.start()
    t.join(limit)


def parent_span(bead):
    p = os.environ.get("SPAN_PARENT", "").strip().lower()
    return p if HEX16.match(p) and p != "0" * 16 else root_id(bead)


def run(bead, name, rest):
    if "--" not in rest:
        raise SystemExit("span: usage: span.py <bead> <name> [key=value ...] -- <command ...>")
    i = rest.index("--")
    extra, cmd = pairs(rest[:i]), rest[i + 1:]
    if not cmd:
        raise SystemExit("span: no command after --")
    address = collector() if bead else None
    if not address:
        try:
            os.execvp(cmd[0], cmd)
        except OSError as e:
            print(f"span: {cmd[0]}: {e.strerror}", file=sys.stderr)
            sys.exit(127 if isinstance(e, FileNotFoundError) else 126)
    span_id = secrets.token_hex(8)
    start = time.time_ns()
    env = dict(os.environ, SPAN_PARENT=span_id)
    # Bead context-grabber-qzxq: the handlers go in before the command starts. Installed after, a stop in between
    # ended the wrapper by the signal's default (-15, no span) and left the command running. A signal that comes
    # before the command exists is passed on as soon as it does.
    child, early = None, []

    def forward(signum, _frame):
        if child is None:
            early.append(signum)
            return
        try:
            child.send_signal(signum)
        except OSError:
            pass

    for s in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(s, forward)
    try:
        child = subprocess.Popen(cmd, env=env)
    except OSError as e:
        print(f"span: {cmd[0]}: {e.strerror}", file=sys.stderr)
        code = 127 if isinstance(e, FileNotFoundError) else 126
        send(address, payload(bead, name, span_id, parent_span(bead), start, time.time_ns(), code, extra))
        sys.exit(code)
    for signum in early:
        forward(signum, None)
    rc = child.wait()
    code = 128 - rc if rc < 0 else rc
    send(address, payload(bead, name, span_id, parent_span(bead), start, time.time_ns(), code, extra))
    sys.exit(code)


def state_file(bead):
    d = os.environ.get("SPAN_STATE_DIR") or os.path.expanduser("~/tmp/agent/spans")
    return os.path.join(d, re.sub(r"[^A-Za-z0-9._-]", "_", bead) + ".start")


def start(bead):
    path = state_file(bead)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(str(time.time_ns()))


def finish(bead, rest):
    address = collector()
    path = state_file(bead)
    now = time.time_ns()
    try:
        with open(path) as f:
            began = int(f.read().strip())
    except (OSError, ValueError):
        began = now
    code = int(rest[0]) if rest and rest[0].lstrip("-").isdigit() else 0
    if address:
        send(address, payload(bead, bead, root_id(bead), None, began, now, code, {}))
    try:
        os.remove(path)
    except OSError:
        pass


def mark(bead, name, rest):
    now = time.time_ns()
    began, ended, code, kv = None, None, None, []
    it = iter(rest)
    for arg in it:
        if arg in ("--start", "--end", "--exit"):
            v = next(it, "")
            if not v.lstrip("-").isdigit():
                raise SystemExit(f"span: {arg} needs a number")
            if arg == "--start":
                began = int(v) * 1_000_000
            elif arg == "--end":
                ended = int(v) * 1_000_000
            else:
                code = int(v)
        else:
            kv.append(arg)
    extra = pairs(kv)
    address = collector()
    if address:
        ended = ended or now
        send(address, payload(bead, name, secrets.token_hex(8), parent_span(bead), began or ended, ended, code, extra))


def main(argv):
    if len(argv) >= 2 and argv[0] in ("start", "finish"):
        bead = argv[1]
        if bead:
            (start(bead) if argv[0] == "start" else finish(bead, argv[2:]))
        return
    if len(argv) >= 3 and argv[0] == "mark":
        if argv[1]:
            mark(argv[1], argv[2], argv[3:])
        return
    if len(argv) < 2:
        raise SystemExit(__doc__)
    run(argv[0], argv[1], argv[2:])


if __name__ == "__main__":
    main(sys.argv[1:])
