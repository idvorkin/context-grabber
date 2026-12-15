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
  span.py installed <device> <kind> <sha> [key=value ...]
      one install attempt, or an offer over the air, as its own trace in the `device` service (stories 1962,
      1980-1982): named "phone Grabber a85d6ae3 · #1799 · 10m after merge" (FAILED, UNCONFIRMED, MISMATCH, offered or
      OFFER FAILED first when it wasn't a plain install), with a row per PR merged since the device's previous install
      in the deploys ledger (LEAD_TIMES_DEPLOYS; an offer is never one) linked to that PR's run, and the attempt's
      build, install and "app reported" rows. Tags app, device, sha (40) and sha_short (9), version, build, kind
      (install or offer), install_kind, outcome, error.type, merge_to_device_s. Times are the args' unix ms (start,
      end, build_start, build_end, install_end, reported_at); see installed(). At most 40 PRs.
  span.py parent [part]                     in the gate's checkout of a run, the report's span id for the step running
      now (or its part, "command", until a round or turn of it has finished), so live steps nest under the report's
      (story 1960); else nothing
  span.py bead                              prints the bead this checkout's work is for, or nothing (story 1948):
      BEAD if set; else the bead the branch name ends with, when `bd show` knows it (SPAN_BD names bd); else the first
      bead the branch's latest pipeline run's intent names. A pipeline checkout (detached) is matched to its run. On
      main, or with none of these, it prints nothing. Lanes call it when BEAD is unset.

The contract (Larry's VM emits into the same traces):
  trace id      sha256(bead id's UTF-8 bytes, no newline) in hex, the first 32 characters
  top span id   sha256(bead id + ":root") in hex, the first 16 characters
  parent        SPAN_PARENT (16 hex), else the top span; a wrapped command runs with SPAN_PARENT set to its span
  service       by kind (story 1958): "check" for host slots, lanes, xcodebuilds and the tests, "wait" for a queue,
                "device" for installs, deploys and OTA, else "pipeline"; attributes bead, step, lane, host, exit_code, attempt (SPAN_ATTEMPT, default 1), and the
                key=value pairs given. Never command lines, prompts, diffs or file contents.
The collector: PIPELINE_TRACES (its base address; empty means off), else the first line of the gitignored
scripts/native/pipeline-spans.local here, else the main checkout's copy. A no-mistakes checkout's main checkout is the
working path its repo has in NO_MISTAKES_STATE (~/.no-mistakes/state.sqlite, read only; story 1949). Spans are OTLP/JSON POSTed to
<base>/v1/traces. Sending takes at most SPAN_TIMEOUT seconds (2), prints nothing and never changes the exit code.
SPAN_STATE_DIR (~/tmp/agent/spans) holds start's times.
"""

import hashlib
import json
import math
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


REPORT_VERSION = "3"


def report_sid(*parts):
    """The span id pipeline-report.py gives a part of a run, so a step run live in the gate's checkout can name it as
    its parent (story 1960)."""
    return hashlib.sha256((REPORT_VERSION + ":" + ":".join(str(p) for p in parts)).encode()).hexdigest()[:16]


def pipeline_parent(cwd, part=None):
    """In the gate's checkout of a run: the report's span for the step running now (or that step's `part`, such as its
    command, while no round or agent turn of the step has finished), else None. A check `just test` runs in the test
    step hangs under "just test: N checks"."""
    top = git(cwd, "rev-parse", "--show-toplevel")
    if not top:
        return None
    rows = query("select r.id, s.step_name from runs r join step_results s on s.run_id = r.id"
                 " where r.worktree_dir = ? and s.status = 'running' order by s.step_order limit 1", (top,))
    if not rows:
        return None
    run_id, step = rows[0]
    if part and not query("select 1 from agent_invocations where run_id = ? and step_name = ? union all select 1"
                          " from step_rounds r join step_results s on s.id = r.step_result_id"
                          " where s.run_id = ? and s.step_name = ? limit 1", (run_id, step, run_id, step)):
        return report_sid(run_id, step, part)
    return report_sid(run_id, step)

def value(v):
    if isinstance(v, bool):  # bead context-grabber-72ql: a bool is an int in Python; as intValue "True" the collector
        return {"boolValue": v}  # rejected the whole POST (HTTP 400), so a run with a lid-closed sleep was never sent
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


# Story 1958: Jaeger colours by service, so a span is in the service of its kind: work, waiting, the device.
SERVICE = {"host-slot": "check", "build-lane": "check", "xcodebuild": "check", "sim-test": "check", "test": "check",
           "pre-merge": "check", "queue": "wait", "install": "device", "deploy": "device", "ota": "device"}


def service_for(name, attrs):
    step = str(attrs.get("step") or name)
    return attrs.pop("service", None) or SERVICE.get(step) or SERVICE.get(step.split(" ")[0]) or "pipeline"


def payload(bead, name, span_id, parent, start_ns, end_ns, code, extra, links=None):
    attempt = os.environ.get("SPAN_ATTEMPT", "1")
    attrs = {"bead": bead, "step": name, "host": socket.gethostname().split(".")[0],
             "attempt": int(attempt) if attempt.isdigit() else attempt}
    if lane():
        attrs["lane"] = lane()
    if code is not None:
        attrs["exit_code"] = code
    attrs.update(extra)
    attrs.setdefault("cicd.worker.name", attrs["host"])
    service = service_for(name, attrs)
    span = {
        "traceId": trace_id(bead), "spanId": span_id, "name": name, "kind": 1,
        # Bead context-grabber-19i4: a moment lasts a millisecond, never ending before it starts.
        "startTimeUnixNano": str(start_ns), "endTimeUnixNano": str(max(end_ns, start_ns + 1_000_000)),
        "attributes": [{"key": k, "value": value(v)} for k, v in attrs.items()],
        "status": {"code": 2 if code else 0},
    }
    if parent:
        span["parentSpanId"] = parent
    if links:
        span["links"] = links
    return {"resourceSpans": [{
        "resource": {"attributes": [{"key": "service.name", "value": value(service)}]},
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


def short_threshold():
    try:
        ms = float(os.environ.get("SPAN_SHORT_MS", "5000"))
    except ValueError:
        return 5000
    return ms if math.isfinite(ms) and ms >= 0 else 5000


SHORT_MS = short_threshold()


def short_dir():
    return os.path.join(os.environ.get("SPAN_STATE_DIR") or os.path.expanduser("~/tmp/agent/spans"), "short")


def short(parent, n):
    """Story 1966: a passed step under 5 s isn't sent; its parent counts it (short_children) when it ends."""
    try:
        d = short_dir()
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, parent), "a") as f:
            if n:
                f.write(f"{n}\n")
    except OSError:
        pass


def short_count(span_id, *, consume=False):
    path = os.path.join(short_dir(), span_id)
    try:
        with open(path) as f:
            n = sum(int(x) for x in f.read().split())
    except (OSError, ValueError):
        return None
    if consume:
        try:
            os.remove(path)
        except OSError:
            pass
    return n


def run(bead, name, rest):
    if "--" not in rest:
        raise SystemExit("span: usage: span.py <bead> <name> [key=value ...] -- <command ...>")
    i = rest.index("--")
    extra, cmd = pairs(rest[:i]), rest[i + 1:]
    if not cmd:
        raise SystemExit("span: no command after --")
    if name.endswith(":"):  # stories 1955, 1960: "build lane:" becomes "build lane: xcodebuild"; ":" alone the label
        name = label(cmd) if name == ":" else f"{name} {label(cmd)}"
    address = collector() if bead else None
    env = dict(os.environ)
    if env.pop("SPAN_CHILDREN_OFF", None):
        env["PIPELINE_TRACES"] = ""
    if not address:
        try:
            os.execvpe(cmd[0], cmd, env)
        except OSError as e:
            print(f"span: {cmd[0]}: {e.strerror}", file=sys.stderr)
            sys.exit(127 if isinstance(e, FileNotFoundError) else 126)
    span_id = secrets.token_hex(8)
    start = time.time_ns()
    env["SPAN_PARENT"] = span_id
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
    else:
        for signum in early:
            forward(signum, None)
        rc = child.wait()
        code = 128 - rc if rc < 0 else rc
    end = time.time_ns()
    parent = parent_span(bead)
    n = short_count(span_id, consume=True)
    if n is None and code == 0 and (end - start) / 1e6 < SHORT_MS and not os.environ.get("SPAN_KEEP_SHORT"):
        short(parent, 1)
    else:
        short(parent, 0)
        if n:
            extra["short_children"] = n
        send(address, payload(bead, name, span_id, parent, start, end, code, extra))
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
        span_id = root_id(bead)
        n = short_count(span_id, consume=True)
        send(address, payload(bead, bead, span_id, None, began, now, code, {"short_children": n} if n else {}))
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
        parent = parent_span(bead)
        short(parent, 0)
        send(address, payload(bead, name, secrets.token_hex(8), parent, began or ended, ended, code, extra))


def run_intent(main, branch):
    rid, _ = repo_id(main)
    rows = query("select intent from runs where repo_id = ? and branch = ? order by created_at desc limit 1",
                 (rid, branch)) if rid else []
    return rows[0][0] if rows else None


VIEWER = "https://c-5004.squeaker-teeth.ts.net:8686"
APP_NAMES = {"context-grabber": "Grabber"}
OFFERS = ("ota_posted", "testflight_upload", "testflight_available")
INSTALLS = ("cable", "network")
# Bead context-grabber-bt1g's review (D3): a failure is one fixed word, so a search can count each kind.
ERROR_TYPES = ("build", "locked", "mac-locked", "no-account", "unreachable", "profile", "install", "timeout", "other")


def ago(seconds):
    """3m, 2h05, 1d04: how long, in the fewest characters that still say it."""
    m = max(0, int(seconds // 60))
    if m < 60:
        return f"{m}m"
    if m < 1440:
        return f"{m // 60}h{m % 60:02d}"
    return f"{m // 1440}d{(m % 1440) // 60:02d}"


def version_build(main, sha):
    """The app's version (MARKETING_VERSION at that commit) and build number (its commit count, as
    stamp-build-number.sh stamps CFBundleVersion), or None for either it can't read."""
    yml = git(main, "show", f"{sha}:native/project.yml") if main else ""
    m = re.search(r"MARKETING_VERSION:\s*\"?([^\"\s]+)", yml or "")
    count = git(main, "rev-list", "--count", sha) if main else ""
    return (m.group(1) if m else None), (int(count) if count and count.isdigit() else None)


def pr_titles(main):
    """The run reporter's cached PR titles for this repo ({number: title}), or {}."""
    url = git(main, "remote", "get-url", "origin") if main else ""
    m = re.search(r"github\.com[:/]([^/]+)/([^/.\s]+)", url or "")
    if not m:
        return {}
    path = os.path.join(os.environ.get("SPAN_STATE_DIR") or os.path.expanduser("~/tmp/agent/spans"),
                        f"pr-titles-{m.group(1)}_{m.group(2)}.json")
    try:
        with open(path) as f:
            return {int(k): v for k, v in json.load(f).items()}
    except (OSError, ValueError, AttributeError):
        return {}


def run_link(main, branch, key):
    """The link to a PR's run span (pipeline-report.py's id for it), so #1794 opens #1794's run even when its bead's
    trace is named for an earlier PR; the bead's top span when the run isn't known."""
    rid, _ = repo_id(main)
    rows = query("select id from runs where repo_id = ? and branch = ? order by created_at desc limit 1",
                 (rid, branch)) if rid else []
    return {"traceId": trace_id(key), "spanId": report_sid(rows[0][0], "run") if rows else root_id(key)}


def installed(device, kind, sha, args=()):
    """Stories 1950, 1962, 1980-1982: one attempt to put a commit on a device (or to offer it over the air) as its own
    trace in the `device` service. Its id comes from the app, device, commit and start, so a re-install is a new trace.
    The name says what, where and how fresh, outcome first when it isn't plain success; children: one per PR it
    brought since the device's previous install (an offer doesn't count as one), named for that PR's wait and linked
    to its run, and the attempt's own parts (build, install, the app reporting the build) drawn to scale.
    key=value args: start, end, build_start, build_end, install_end, reported_at (unix ms); outcome (installed,
    confirmed, unconfirmed, mismatch, failed, offered, offer-failed); error (one of ERROR_TYPES); launch; reported
    (the commit the app's session names); app (context-grabber)."""
    address = collector()
    if not address:
        return
    opts = pairs(args)
    app = str(opts.get("app") or "context-grabber")
    offer = kind in OFFERS
    outcome = str(opts.get("outcome") or ("offered" if offer else "installed"))
    error = opts.get("error")
    if error is not None and str(error) not in ERROR_TYPES:
        error = "other"
    failed = outcome in ("failed", "offer-failed")
    now_ms = time.time_ns() // 1_000_000

    def ms(k, default=None):
        v = opts.get(k)
        return int(v) if v is not None and str(v).isdigit() else default

    end_ms = ms("end", now_ms)
    start_ms = min(ms("start", end_ms), end_ms)
    done_ms = ms("install_end", end_ms)  # when the device had it: lead time runs to here
    main = main_checkout(os.getcwd()) or main_checkout(HERE)
    full = git(main, "rev-parse", "--verify", "--quiet", f"{sha}^{{commit}}") if main and sha else ""
    if not full:
        return  # a commit this repo doesn't have (a test's fake one, bead context-grabber-bt1g's D10) is never sent
    short = full[:9]
    ledger = os.environ.get("LEAD_TIMES_DEPLOYS") or os.path.expanduser("~/tmp/agent/notes/lead-times/deploys.jsonl")
    prev = None
    try:
        with open(ledger) as f:
            rows = [json.loads(line) for line in f if line.strip()]
    except (OSError, ValueError):
        rows = []
    for row in reversed(rows):  # the device's previous install of this app: never an offer, never this commit
        if row.get("device") == device and row.get("sha") and row.get("app", app) == app \
                and row.get("kind", "cable") in INSTALLS and row.get("outcome", "installed") != "failed" \
                and not full.startswith(row["sha"][:7]) and not row["sha"].startswith(full[:7]):
            prev = row["sha"]
            break
    prs = []  # (pr, bead or repo:branch, branch, merged at unix s)
    if prev and main and not failed:
        log = git(main, "log", "--merges", "--first-parent", "--format=%ct %s", f"{prev}..{full}")
        for line in log.splitlines()[:40]:
            m = re.match(r"(\d+) Merge pull request #(\d+) from [^/\s]+/(\S+)", line)
            if m:
                branch = m.group(3)
                repo = os.path.basename(main.rstrip("/"))
                prs.append((int(m.group(2)), bead_for(branch, run_intent(main, branch), main) or f"{repo}:{branch}",
                            branch, int(m.group(1))))
    prs.sort()
    titles = pr_titles(main) if prs else {}
    waits = [max(0, done_ms // 1000 - merged) for *_, merged in prs]
    name_app = APP_NAMES.get(app, app)
    what = f"{device} {name_app} {short[:8]}"
    if prs and not offer:
        if len(prs) == 1:
            fresh = f" · #{prs[0][0]} · {ago(waits[0])} after merge"
        else:
            fresh = f" · {len(prs)} PRs #{prs[0][0]}–#{prs[-1][0]} · oldest waited {ago(max(waits))}"
    elif prs:
        fresh = f" · {len(prs)} PR{'s' if len(prs) > 1 else ''}"
    else:
        fresh = ""
    reason = {"locked": "device locked", "mac-locked": "Mac locked", "no-account": "no Apple account in Xcode",
              "build": "build failed", "unreachable": "device not reachable", "profile": "not in the profile",
              "install": "install failed", "timeout": "timed out"}.get(str(error), str(error or "failed"))
    reported_at = ms("reported_at")
    if outcome == "offer-failed":
        name = f"OFFER FAILED {what} · {reason}"
    elif offer:
        name = f"offered {what}{fresh} · not installed"
    elif outcome == "failed":
        name = f"FAILED {what} · {reason}"
    elif outcome == "unconfirmed":
        name = f"UNCONFIRMED {what}{fresh} · no session {ago((end_ms - done_ms) / 1000)} after install"
    elif outcome == "mismatch":
        name = f"MISMATCH {what}{fresh} · the app runs {str(opts.get('reported') or '?')[:8]}"
    else:
        name = what + fresh
    version, build = version_build(main, full)
    key = f"install {app} {device} {full} {start_ms}"
    top = hashlib.sha256((key + ":root").encode()).hexdigest()[:16]
    tid = trace_id(key)
    host = socket.gethostname().split(".")[0]
    base = {"app": app, "device": device, "kind": "offer" if offer else "install", "install_kind": kind,
            "outcome": outcome, "error.type": error, "sha": full, "sha_short": short, "vcs.ref.head.revision": full,
            "version": version, "build": build, "launch": opts.get("launch"), "host": host,
            "cicd.worker.name": host, "cicd.pipeline.task.type": "deploy"}

    def one(name, span_id, parent, a_ms, b_ms, tags, error=False, links=None):
        attrs = {k: v for k, v in dict(base, **tags).items() if v is not None}
        s = {"traceId": tid, "spanId": span_id, "name": name, "kind": 1,
             "startTimeUnixNano": str(a_ms * 1_000_000), "endTimeUnixNano": str(max(b_ms, a_ms + 1) * 1_000_000),
             "attributes": [{"key": k, "value": value(v)} for k, v in attrs.items()],
             "status": {"code": 2, "message": str(base["error.type"] or "failed")} if error else {"code": 0}}
        if parent:
            s["parentSpanId"] = parent
        if links:
            s["links"] = links
        return s

    sub = lambda *parts: hashlib.sha256(":".join([key, *map(str, parts)]).encode()).hexdigest()[:16]  # noqa: E731
    spans = [one(name, top, None, start_ms, end_ms,
                 {"prs": ",".join(str(p) for p, *_ in prs) or None,
                  "pr": prs[0][0] if len(prs) == 1 else None,
                  "merge_to_device_s": waits[0] if len(prs) == 1 and not offer else None,
                  "max_merge_to_device_s": max(waits) if waits and not offer else None}, error=failed)]
    if not offer:  # an offer brought nothing to the device: no per-PR rows
        for (pr, b, branch, merged), wait in zip(prs, waits):
            spans.append(one(f"#{pr} · merged {ago(wait)} before", sub("pr", pr), top, done_ms, done_ms,
                             {"pr": pr, "bead": b, "pr_title": titles.get(pr), "merged_at": merged,
                              "merge_to_device_s": wait}, links=[run_link(main, branch, b)]))
    b0, b1, i1 = ms("build_start"), ms("build_end"), ms("install_end")
    if b0 is not None and b1 is not None and b1 >= b0:
        spans.append(one(f"build {ago_s(b1 - b0)}", sub("build"), top, b0, b1, {"step": "build"},
                         error=failed and error == "build"))
    if b1 is not None and i1 is not None and i1 >= b1:
        spans.append(one(f"install {ago_s(i1 - b1)} ({kind})", sub("install"), top, b1, i1, {"step": "install"}))
    if outcome in ("confirmed", "mismatch") and reported_at:
        verdict = "MATCH" if outcome == "confirmed" else "MISMATCH"
        at = min(max(reported_at, start_ms), end_ms)
        spans.append(one(f"app reported {str(opts.get('reported') or short)[:8]} ({verdict})", sub("reported"), top,
                         at, at, {"step": "reported", "reported": opts.get("reported")}, error=outcome == "mismatch"))
    elif outcome == "unconfirmed":
        spans.append(one("no session yet", sub("reported"), top, end_ms, end_ms, {"step": "reported"}))
    send(address, {"resourceSpans": [{
        "resource": {"attributes": [{"key": "service.name", "value": value("device")}]},
        "scopeSpans": [{"scope": {"name": "pipeline-spans"}, "spans": spans}]}]})


def ago_s(ms_):
    s = ms_ / 1000
    return f"{s:.0f}s" if s < 120 else ago(s)


def main(argv):
    if len(argv) >= 2 and argv[0] in ("start", "finish"):
        bead = argv[1]
        if bead:
            (start(bead) if argv[0] == "start" else finish(bead, argv[2:]))
        return
    if len(argv) >= 4 and argv[0] == "installed":
        installed(*argv[1:4], argv[4:])
        return
    if argv == ["bead"]:
        print(checkout_bead(os.getcwd()) or "")
        return
    if argv and argv[0] == "parent" and len(argv) <= 2:  # story 1960
        print(pipeline_parent(os.getcwd(), argv[1] if len(argv) == 2 else None) or "")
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
