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
  span.py installed <device> <kind> <sha>   an install as a moment (story 1950): in BEAD's trace when set; else in the
      trace of each PR merged since the device's previous install in the deploys ledger (LEAD_TIMES_DEPLOYS), its bead's
      or, with none, its branch's, so a bead's trace runs from its first step to the device. At most 40 PRs.
  span.py bead                              prints the bead this checkout's work is for, or nothing (story 1948):
      BEAD if set; else the bead the branch name ends with, when `bd show` knows it (SPAN_BD names bd); else the first
      bead the branch's latest pipeline run's intent names. A pipeline checkout (detached) is matched to its run. On
      main, or with none of these, it prints nothing. Lanes call it when BEAD is unset.

The contract (Larry's VM emits into the same traces):
  trace id      sha256(bead id's UTF-8 bytes, no newline) in hex, the first 32 characters
  top span id   sha256(bead id + ":root") in hex, the first 16 characters
  parent        SPAN_PARENT (16 hex), else the top span; a wrapped command runs with SPAN_PARENT set to its span
  service       "pipeline"; attributes bead, step, lane, host, exit_code, attempt (SPAN_ATTEMPT, default 1), and the
                key=value pairs given. Never command lines, prompts, diffs or file contents.
The collector: PIPELINE_TRACES (its base address; empty means off), else the first line of the gitignored
scripts/native/pipeline-spans.local here, else the main checkout's copy. A no-mistakes checkout's main checkout is the
working path its repo has in NO_MISTAKES_STATE (~/.no-mistakes/state.sqlite, read only; story 1949). Spans are OTLP/JSON POSTed to
<base>/v1/traces. Sending takes at most SPAN_TIMEOUT seconds (2), prints nothing and never changes the exit code.
SPAN_STATE_DIR (~/tmp/agent/spans) holds start's times.
"""

import hashlib
import json
import os
import re
import secrets
import shlex
import signal
import socket
import sqlite3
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
        main = main_checkout(HERE)
        if main:
            files.append(os.path.join(main, "scripts", "native", "pipeline-spans.local"))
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


def git(cwd, *args):
    try:
        return subprocess.run(["git", "-C", cwd] + list(args), capture_output=True, text=True, timeout=5).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def state_db():
    """The no-mistakes daemon's database, read only (the daemon owns it), or None."""
    path = os.environ.get("NO_MISTAKES_STATE") or os.path.expanduser("~/.no-mistakes/state.sqlite")
    if not os.path.exists(path):
        return None
    try:
        return sqlite3.connect(f"file:{path}?mode=ro", uri=True, timeout=5)
    except sqlite3.Error:
        return None


def query(sql, args=()):
    db = state_db()
    if db is None:
        return []
    try:
        return db.execute(sql, args).fetchall()
    except sqlite3.Error:
        return []
    finally:
        db.close()


def main_checkout(cwd):
    """The repo's main checkout: the common git dir's parent, or for a no-mistakes checkout (whose common dir is the
    daemon's bare repos/<id>.git) the working path the daemon has for that repo (story 1949)."""
    common = git(cwd, "rev-parse", "--path-format=absolute", "--git-common-dir")
    if not common:
        return None
    if os.path.basename(common) == ".git":
        return os.path.dirname(common)
    m = re.fullmatch(r"([0-9a-f]+)\.git", os.path.basename(common))
    if m and os.path.basename(os.path.dirname(common)) == "repos":
        rows = query("select working_path from repos where id = ?", (m.group(1),))
        if rows:
            return rows[0][0]
    return None


def known_bead(bead, main):
    """Whether the bead tracker knows the bead. A yes is remembered; a no for ten minutes (bd takes ~0.6 s)."""
    d = os.environ.get("SPAN_STATE_DIR") or os.path.expanduser("~/tmp/agent/spans")
    memo = os.path.join(d, "beads", re.sub(r"[^A-Za-z0-9._-]", "_", bead))
    try:
        st = os.stat(memo)
        with open(memo) as f:
            if f.read().strip() == "yes":
                return True
        if time.time() - st.st_mtime < 600:
            return False
    except OSError:
        pass
    try:
        ok = subprocess.run([os.environ.get("SPAN_BD", "bd"), "show", bead, "--json"], cwd=main,
                            capture_output=True, timeout=20).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False
    try:
        os.makedirs(os.path.dirname(memo), exist_ok=True)
        with open(memo, "w") as f:
            f.write("yes" if ok else "no")
    except OSError:
        pass
    return ok


def bead_for(branch, intent, main):
    """Story 1948: the bead the branch name ends with when the tracker knows it, else the first one the intent names."""
    if not branch or not main:
        return None
    prefix = os.path.basename(main.rstrip("/"))
    tail = branch.rsplit("/", 1)[-1].rsplit("-", 1)[-1]
    if "-" in branch.rsplit("/", 1)[-1] and re.fullmatch(r"[0-9a-z]{2,8}(\.\d+)*", tail):
        if known_bead(f"{prefix}-{tail}", main):
            return f"{prefix}-{tail}"
    m = re.search(r"(?<![\w-])" + re.escape(prefix) + r"-[0-9a-z]{2,8}(?:\.\d+)*(?![\w-])", intent or "")
    return m.group(0) if m else None


def repo_id(main):
    rows = query("select id, default_branch from repos where working_path = ?", (main,))
    return rows[0] if rows else (None, "main")


def checkout_bead(cwd):
    """Story 1948: BEAD, else the bead found from this checkout's branch or its pipeline run, else None."""
    if os.environ.get("BEAD"):
        return os.environ["BEAD"]
    main = main_checkout(cwd)
    if not main:
        return None
    rid, default = repo_id(main)
    branch, intent = git(cwd, "branch", "--show-current"), None
    if not branch:
        top = git(cwd, "rev-parse", "--show-toplevel")
        rows = query("select branch, intent from runs where worktree_dir = ? order by created_at desc limit 1", (top,))
        if not rows:
            return None
        branch, intent = rows[0]
    elif rid:
        rows = query("select intent from runs where repo_id = ? and branch = ? order by created_at desc limit 1",
                     (rid, branch))
        intent = rows[0][0] if rows else None
    if branch in (default, "main", "master"):
        return None
    return bead_for(branch, intent, main)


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


def label(cmd):
    """What a wrapped command runs, by program and script name only (never its arguments): story 1955."""
    sys.path.insert(0, HERE)
    import agent_turns  # noqa: PLC0415 - only a labelled span needs it

    if len(cmd) >= 3 and os.path.basename(cmd[0]) in ("bash", "sh", "zsh") and cmd[1] == "-c":
        progs = agent_turns.programs(cmd[2])
    else:
        progs = agent_turns.programs(shlex.join(cmd[:2]))
    return ", ".join(progs) or os.path.basename(cmd[0])


def run(bead, name, rest):
    if "--" not in rest:
        raise SystemExit("span: usage: span.py <bead> <name> [key=value ...] -- <command ...>")
    i = rest.index("--")
    extra, cmd = pairs(rest[:i]), rest[i + 1:]
    if not cmd:
        raise SystemExit("span: no command after --")
    if name.endswith(":"):  # story 1955: "host slot:" becomes "host slot: swift test", named for what it runs
        name = f"{name} {label(cmd)}"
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


def run_intent(main, branch):
    rid, _ = repo_id(main)
    rows = query("select intent from runs where repo_id = ? and branch = ? order by created_at desc limit 1",
                 (rid, branch)) if rid else []
    return rows[0][0] if rows else None


def installed(device, kind, sha):
    """Story 1950: an install as a moment in the trace of every PR it brought to the device."""
    address = collector()
    if not address:
        return
    extra = {"device": device, "kind": kind, "sha": sha}
    if os.environ.get("BEAD"):
        mark(os.environ["BEAD"], "install", [f"{k}={v}" for k, v in extra.items()])
        return
    ledger = os.environ.get("LEAD_TIMES_DEPLOYS") or os.path.expanduser("~/tmp/agent/notes/lead-times/deploys.jsonl")
    prev = None
    try:
        with open(ledger) as f:
            rows = [json.loads(line) for line in f if line.strip()]
    except (OSError, ValueError):
        return
    for row in reversed(rows):
        if row.get("device") == device and row.get("sha") and not sha.startswith(row["sha"][:7]) \
                and not row["sha"].startswith(sha[:7]):
            prev = row["sha"]
            break
    main = main_checkout(os.getcwd()) or main_checkout(HERE)
    if not prev or not main:
        return
    log = git(main, "log", "--merges", "--first-parent", "--format=%s", f"{prev}..{sha}")
    now = time.time_ns()
    spans = []
    for subject in log.splitlines()[:40]:
        m = re.match(r"Merge pull request #(\d+) from [^/\s]+/(\S+)", subject)
        if not m:
            continue
        branch = m.group(2)
        key = bead_for(branch, run_intent(main, branch), main) or branch
        body = payload(key, "install", secrets.token_hex(8), root_id(key), now, now, None,
                       dict(extra, pr=int(m.group(1))))
        spans += body["resourceSpans"][0]["scopeSpans"][0]["spans"]
    if spans:
        body["resourceSpans"][0]["scopeSpans"][0]["spans"] = spans
        send(address, body)


def main(argv):
    if len(argv) >= 2 and argv[0] in ("start", "finish"):
        bead = argv[1]
        if bead:
            (start(bead) if argv[0] == "start" else finish(bead, argv[2:]))
        return
    if len(argv) == 4 and argv[0] == "installed":
        installed(*argv[1:])
        return
    if argv == ["bead"]:
        print(checkout_bead(os.getcwd()) or "")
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
