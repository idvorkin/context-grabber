#!/usr/bin/env python3
"""Stories 1927-1929 (bead context-grabber-30h7): span.py run against a tiny local collector.

The trace id comes from the bead, the parent from SPAN_PARENT (else the bead's top span), nested wraps nest, the
command's output and exit code pass through with the collector up, down or slow, and nothing is sent without a bead.
Stories 1947-1949 (bead context-grabber-vlnk): a fixture pipeline run reported as spans, once; the bead found from the
branch or the run's intent, by `span.py bead` and by a host slot; the collector found from a pipeline checkout.
Stories 1952-1955 (bead context-grabber-ctcr): the run's spans named for what they were, its agent turns broken into
tool calls from fixture transcripts, no gap over 15 s unexplained, every repo's runs backfilled once, and a host slot
named for its check after its wait.
"""

import hashlib
import http.server
import importlib.util
import json
import os
import re
import shutil
import socket
import sqlite3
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
    e.update(PIPELINE_TRACES=collector, SPAN_STATE_DIR=state, SPAN_SHORT_MS="0")
    e.update(env)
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
    check("a test step is in the check service (story 1958)",
          res == [{"key": "service.name", "value": {"stringValue": "check"}}], res)
    check("attributes: bead, step, lane, exit code, attempt, simulator",
          a.get("bead") == BEAD and a.get("step") == "test" and a.get("lane") == "build 3"
          and a.get("exit_code") == "3" and a.get("attempt") == "2" and a.get("simulator") == "iPhone 17", a)
    check("a failed step is an error", s[0]["status"]["code"] == 2, s[0]["status"])
    check("start before end", int(s[0]["startTimeUnixNano"]) <= int(s[0]["endTimeUnixNano"]), s[0])

p, _ = run([BEAD, "build", "--", "true"], SPAN_PARENT="00112233aabbccdd")
s = spans()
check("SPAN_PARENT names the parent", len(s) == 1 and s[0].get("parentSpanId") == "00112233aabbccdd", s)
check("a passed step is not marked an error, with exit 0", p.returncode == 0 and s and s[0]["status"]["code"] == 0, s)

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

# Stories 1947-1949: a fixture main checkout, a slot on a bead's branch, a pipeline checkout and its state database.
REPORT = os.path.join(os.path.dirname(SPAN), "pipeline-report.py")
HOST_LANE = os.path.join(os.path.dirname(SPAN), "host-lane.sh")
fx = os.path.realpath(tempfile.mkdtemp(prefix="span-fixture."))  # git names paths resolved (/private/var)
main = os.path.join(fx, "main", "context-grabber")
slot = os.path.join(fx, "slot")
nm_bare = os.path.join(fx, "nm", "repos", "0a1b2c3d4e5f.git")
nm_tree = os.path.join(fx, "nm", "worktrees", "RUN2")
db_path = os.path.join(fx, "state.sqlite")
fake_bd = os.path.join(fx, "bd")
with open(fake_bd, "w") as f:  # knows two beads; anything else is unknown (exit 1), as bd show is
    f.write('#!/bin/sh\ncase "$2" in context-grabber-ab12|context-grabber-cd34) exit 0;; *) exit 1;; esac\n')
os.chmod(fake_bd, 0o755)


def sh(*cmd, cwd=None):
    subprocess.run(cmd, cwd=cwd, check=True, capture_output=True)


os.makedirs(os.path.join(main, "scripts", "native"))
sh("git", "init", "-q", "-b", "main", main)
sh("git", "-c", "user.email=t@t", "-c", "user.name=t", "commit", "-q", "--allow-empty", "-m", "base", cwd=main)
sh("git", "worktree", "add", "-q", "-b", "native/thing-ab12", slot, cwd=main)
sh("git", "branch", "native/drill-0314", cwd=main)
sh("git", "clone", "-q", "--bare", main, nm_bare)
sh("git", "worktree", "add", "-q", "--detach", nm_tree, "native/drill-0314", cwd=nm_bare)
with open(os.path.join(main, "scripts", "native", "pipeline-spans.local"), "w") as f:
    f.write(UP + "\n")

SECRET = "the intent text never leaves"
ARG = "SECRETARG"  # an argument in a transcript's command: never sent
LEAK = "leakedarg"  # an argument that looks like a program name: inside quotes or a heredoc, still never sent
T = 1_800_000_000
iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(t)) + ".000Z"  # noqa: E731
run1_tree = os.path.join(fx, "nm", "worktrees", "RUN1")
logs = os.path.join(fx, "logs")
os.makedirs(logs)
for name, text in (("test.log", "running tests: just test\n── ok   a (1 s)\n── FAIL b (2 s)\n"),
                   ("ci.log", "repository declares no CI (no_ci: true) - still monitoring until merged\n")):
    with open(os.path.join(logs, name), "w") as f:
        f.write(text)
fake_gh = os.path.join(fx, "gh")
with open(fake_gh, "w") as f:  # gh pr list -R o/r ...: the repo's PR titles
    f.write('#!/bin/sh\n[ "$2" = view ] && [ "$3" = 42 ] && { echo 4242424242424242424242424242424242424242; exit 0; }\n'
            '[ "$4" = o/r ] && cat "$(dirname "$0")/titles.json" || echo []\n')
with open(os.path.join(fx, "titles.json"), "w") as f:
    f.write('[{"number":42,"title":"Thing title"}]\n')
os.chmod(fake_gh, 0o755)
# Story 1952: the agents' transcripts. Codex: a rollout whose cwd is RUN1's checkout. Claude: a project folder for it.
codex_dir = os.path.join(fx, "codex", "2027", "01", "15")
os.makedirs(codex_dir)
with open(os.path.join(codex_dir, "rollout-1.jsonl"), "w") as f:
    for line in (
        {"timestamp": iso(T + 5), "type": "session_meta", "payload": {"cwd": run1_tree}},
        {"timestamp": iso(T + 6), "type": "turn_context", "payload": {"model": "gpt-test"}},
        {"timestamp": iso(T + 20), "type": "response_item", "payload": {
            "type": "custom_tool_call", "name": "exec", "call_id": "c1",
            "input": 'await tools.exec_command({cmd:"git diff --stat ' + ARG + '"}); await tools.exec_command({cmd:"rg foo"})'}},
        {"timestamp": iso(T + 20), "type": "token_usage_record", "payload": {"usage": {
            "input_tokens": 1000, "cached_input_tokens": 400, "output_tokens": 50, "reasoning_output_tokens": 7}}},
        {"timestamp": iso(T + 30), "type": "response_item", "payload": {"type": "custom_tool_call_output", "call_id": "c1",
            "output": [{"type": "input_text", "text": '{"exit_code":0,"wall_time_seconds":4} {"exit_code":1,'
                                                      '"wall_time_seconds":2,"output":"' + ARG + '"}'}]}},
        {"timestamp": iso(T + 50), "type": "response_item", "payload": {
            "type": "function_call", "name": "exec_command", "call_id": "c2",
            "arguments": json.dumps({"cmd": "sed -n 1p " + ARG})}},
        {"timestamp": iso(T + 52), "type": "response_item", "payload": {"type": "function_call_output", "call_id": "c2"}},
        {"timestamp": iso(T + 108), "type": "response_item", "payload": {"type": "message", "role": "assistant"}},
        {"timestamp": iso(T + 395), "type": "response_item", "payload": {"type": "message", "role": "assistant"}},
    ):
        f.write(json.dumps(line) + "\n")
claude_dir = os.path.join(fx, "claude", re.sub(r"[^A-Za-z0-9]", "-", run1_tree))
os.makedirs(claude_dir)
with open(os.path.join(claude_dir, "s.jsonl"), "w") as f:
    for line in (
        {"type": "assistant", "timestamp": iso(T + 710), "message": {"id": "m1", "model": "claude-test", "usage": {
            "input_tokens": 9, "output_tokens": 3, "cache_read_input_tokens": 500}, "content": [
            {"type": "tool_use", "id": "u1", "name": "Bash", "input": {"command": "just test " + ARG}}]}},
        {"type": "user", "timestamp": iso(T + 800), "message": {"content": [
            {"type": "tool_result", "tool_use_id": "u1"}]}},
        {"type": "assistant", "timestamp": iso(T + 820), "message": {"id": "m2", "model": "claude-test", "content": [
            {"type": "tool_use", "id": "u2", "name": "Bash", "input": {"command":
             f'rg "x|{LEAK}" src && git commit -m "fix; {LEAK}" && python3 - <<EOF\n{LEAK} = 1\nEOF'}}]}},
        {"type": "user", "timestamp": iso(T + 830), "message": {"content": [
            {"type": "tool_result", "tool_use_id": "u2", "is_error": True, "content": "Exit code 2\n" + LEAK}]}},
    ):
        f.write(json.dumps(line) + "\n")

pmset_log = os.path.join(fx, "pmset.log")
loc = lambda t: time.strftime("%Y-%m-%d %H:%M:%S", time.gmtime(t + 20700)) + " +0545"  # noqa: E731
with open(pmset_log, "w") as f:
    f.write(f"{loc(T + 200)} Sleep               \tEntering Sleep state due to 'Clamshell Sleep':TCPKeepAlive\n"
            f"{loc(T + 210)} Wake Requests       \t[process=dasd request=SleepService]\n"
            f"{loc(T + 250)} DarkWake            \tDarkWake from Deep Idle [CDNP] : due to rtc/Maintenance\n"
            f"{loc(T + 260)} Sleep               \tEntering Sleep state due to 'Maintenance Sleep'\n"
            f"{loc(T + 300)} Wake                \tWake from Deep Idle [CDNVA] : due to lid\n")
db = sqlite3.connect(db_path)
db.executescript("""
create table repos (id text primary key, working_path text, upstream_url text, default_branch text);
create table runs (id text primary key, repo_id text, branch text, status text, worktree_dir text, parked_ms integer,
  intent text, pr_url text, created_at integer, updated_at integer, pr_state text);
create table step_results (id text primary key, run_id text, step_name text, step_order integer, status text,
  exit_code integer, duration_ms integer, started_at integer, completed_at integer, log_path text);
create table step_rounds (id text primary key, step_result_id text, round integer, trigger_type text,
  duration_ms integer, created_at integer, findings_json text, selected_finding_ids text, selection_source text,
  response_origin text);
create table agent_invocations (id text primary key, run_id text, step_name text, round integer, purpose text,
  agent text, model text, started_at integer, completed_at integer, exit_status text, failure_category text,
  fallback_reason text, input_tokens integer, output_tokens integer, tool_calls integer, finding_count integer,
  duration_ms integer, session_key text);
""")
db.execute("insert into repos values ('0a1b2c3d4e5f', ?, 'https://github.com/o/r.git', 'main')", (main,))
db.execute("insert into repos values ('bbbbbbbbbbbb', ?, 'https://github.com/o/kit.git', 'main')",
           (os.path.join(fx, "other", "bug-kit"),))


def fj(*fs):
    return json.dumps({"findings": [{"id": i, "severity": s, "description": SECRET} for i, s in fs]})


# RUN1, branch native/thing-ab12, PR 42: review two rounds (parked 20 s between, fixing one of two findings), a test
# step with a 60 s command and a codex turn that failed and fell back to claude, a CI step that waited for the merge.
db.execute("insert into runs values ('RUN1','0a1b2c3d4e5f','native/thing-ab12','completed',?,20000,?,"
           "'https://github.com/o/r/pull/42',?,?,'merged')", (run1_tree, SECRET + " context-grabber-cd34", T, T + 1000))
db.executemany("insert into step_results values (?,?,?,?,?,?,?,?,?,?)", [
    ("s1", "RUN1", "review", 1, "completed", 0, 400_000, T + 10, T + 500, None),
    ("s2", "RUN1", "test", 2, "completed", 0, 300_000, T + 500, T + 900, os.path.join(logs, "test.log")),
    ("s3", "RUN1", "ci", 3, "completed", 0, 50_000, T + 900, T + 1000, os.path.join(logs, "ci.log")),
    ("s4", "RUN1", "lint", 4, "skipped", None, None, None, None, None)])
db.executemany("insert into step_rounds values (?,?,?,?,?,?,?,?,?,?)", [
    ("r1", "s1", 1, "initial", 100_000, T + 110, fj(("f1", "error"), ("f2", "warning")), '["f1"]', "user",
     "interactive"),
    ("r2", "s1", 2, "auto_fix", 300_000, T + 490, fj(("f2", "warning")), "[]", "user_declined", "interactive"),
    ("r3", "s2", 1, "initial", 240_000, T + 880, '{"findings":null}', None, None, "unknown"),
    ("r4", "s3", 1, "initial", 50_000, T + 950, fj(("ci-1", "warning")), None, None, "unknown")])
db.executemany("insert into agent_invocations values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", [
    ("a1", "RUN1", "review", 1, "review", "codex", None, T + 10, T + 110, "ok", None, None, 10, 2, 5, 2, 60_000, "k1"),
    ("a2", "RUN1", "review", 2, "review-fix", "codex", None, T + 130, T + 400, "ok", None, None, 10, 2, 5, None, None,
     None),
    ("a3", "RUN1", "review", 2, "review", "codex", None, T + 400, T + 490, "ok", None, None, 10, 2, 5, 1, None, None),
    ("a4", "RUN1", "test", 1, "test", "codex", None, T + 560, T + 700, "error", "exit", None, None, None, None, None,
     None, None),
    ("a5", "RUN1", "test", 1, "test", "claude", "opus", T + 700, T + 880, "ok", None, None, 7, 3, 1, 0, None, None)])
# RUN2, branch native/drill-0314 (no bead in its name), in the pipeline checkout; its intent names one.
db.execute("insert into runs values ('RUN2','0a1b2c3d4e5f','native/drill-0314','running',?,0,"
           "'Bring the drill (context-grabber-cd34)',null,?,?,'open')", (nm_tree, T + 2000, T + 2000))
# RUN9, another repo's run with no bead anywhere: its trace is named for the repo and branch.
db.execute("insert into runs values ('RUN9','bbbbbbbbbbbb','fix-thing','completed',null,0,'',null,?,?,'none')",
           (T + 5000, T + 5100))
db.execute("insert into step_results values ('s90','RUN9','lint',1,'completed',0,5000,?,?,null)", (T + 5000, T + 5005))
db.commit()

fx_env = dict(NO_MISTAKES_STATE=db_path, SPAN_BD=fake_bd, SPAN_GH=fake_gh, CODEX_SESSIONS=os.path.join(fx, "codex"),
              CLAUDE_PROJECTS=os.path.join(fx, "claude"), PMSET_LOG=pmset_log)


def services():
    """{span id: the service it came under} for the last check's requests."""
    return {x["spanId"]: next(a["value"]["stringValue"] for a in rs["resource"]["attributes"] if a["key"] == "service.name")
            for _, b in Collector.bodies for rs in b["resourceSpans"] for ss in rs["scopeSpans"] for x in ss["spans"]}


def tool(args, cwd, collector=UP, *, stdin=None, **env):
    e = {k: v for k, v in os.environ.items() if k not in ("BEAD", "SPAN_PARENT", "PIPELINE_TRACES", "HOST_LANE",
                                                           "HOST_LANE_HELD", "BUILD_LANE", "LANE", "HOST_CHECKS_SPAN")}
    e.update(SPAN_STATE_DIR=state, SPAN_SHORT_MS="0", SPAN_SWEEP_DAYS="0", **fx_env)
    e.update(env)
    if collector is not None:
        e["PIPELINE_TRACES"] = collector
    fresh()
    return subprocess.run(args, cwd=cwd, env=e, input=stdin, capture_output=True, text=True, timeout=60)


p = tool([sys.executable, SPAN, "bead"], slot)
check("bead: the branch's tail, when bd knows it", p.stdout.strip() == "context-grabber-ab12", (p.stdout, p.stderr))
p = tool([sys.executable, SPAN, "bead"], nm_tree)
check("bead: a pipeline checkout's run's intent", p.stdout.strip() == "context-grabber-cd34", (p.stdout, p.stderr))
p = tool([sys.executable, SPAN, "bead"], main)
check("bead: nothing on main", p.stdout.strip() == "" and p.returncode == 0, p.stdout)
p = tool([sys.executable, SPAN, "bead"], slot, BEAD="context-grabber-zz99")
check("bead: BEAD wins", p.stdout.strip() == "context-grabber-zz99", p.stdout)

p = tool(["bash", HOST_LANE, "run", "true"], slot, HOST_LANES="1", BUILD_LOCK_DIR=os.path.join(fx, "locks"))
s = spans()
check("a host slot with no BEAD lands in its branch's bead's trace, named for its check, in the check service",
      p.returncode == 0 and len(s) == 1 and s[0]["name"] == "true" and attrs(s[0]).get("step") == "host-slot"
      and services().get(s[0]["spanId"]) == "check"
      and s[0]["traceId"] == hashlib.sha256(b"context-grabber-ab12").hexdigest()[:32], (p.returncode, p.stderr, s))
locks = os.path.join(fx, "locks")
# Bead context-grabber-q184: ordered by events, not sleeps. The holder takes the slot and says so; the job starts only
# then, so it can't take the slot first; the slot is let go only once the job has said it is waiting (its ask time is
# set before that line) and a further 5.3 s have passed, so its wait is over the 5 s queue threshold however slow a
# loaded Mac starts processes. Before, a 5.6 s holder and a 0.3 s head start left 0.3 s of slack, and the check failed
# under load.
acquired, release = os.path.join(fx, "slot-held"), os.path.join(fx, "slot-release")
holder = subprocess.Popen(["lockf", "-k", os.path.join(locks, "host-1.lock"), "sh", "-c",
                           f'touch "{acquired}"; while [ ! -e "{release}" ]; do sleep 0.05; done'])
deadline = time.monotonic() + 30
while not os.path.exists(acquired) and time.monotonic() < deadline:
    time.sleep(0.05)
env = {k: v for k, v in os.environ.items() if k not in ("BEAD", "SPAN_PARENT", "PIPELINE_TRACES", "HOST_LANE",
                                                         "HOST_LANE_HELD", "BUILD_LANE", "LANE", "HOST_CHECKS_SPAN")}
env.update(SPAN_STATE_DIR=state, SPAN_SHORT_MS="0", **fx_env, PIPELINE_TRACES=UP, HOST_LANES="1", BUILD_LOCK_DIR=locks,
           HOST_LANE_POLL="0.2")
fresh()
job = subprocess.Popen(["bash", HOST_LANE, "run", "true"], cwd=slot, env=env, stdout=subprocess.PIPE,
                       stderr=subprocess.PIPE, text=True)
said = ""
while "waiting for a host slot" not in said and job.poll() is None and time.monotonic() < deadline:
    said += job.stderr.readline()
time.sleep(5.3)
open(release, "w").close()
out, err = job.communicate(timeout=60)
p = subprocess.CompletedProcess(job.args, job.returncode, out, said + err)
holder.wait(timeout=30)
s = sorted(spans(), key=lambda x: int(x["startTimeUnixNano"]))
check("a job that waited for its host slot: a queue span in the wait service, then its own (story 1960)",
      p.returncode == 0 and [x["name"] for x in s] == ["queue: host slot", "true"]
      and services().get(s[0]["spanId"]) == "wait" and attrs(s[0]).get("wait.for") == "host-slot"
      and int(s[0]["endTimeUnixNano"]) - int(s[0]["startTimeUnixNano"]) >= 5_000_000_000, [x["name"] for x in s])

clock_bin = os.path.join(fx, "clock-bin")
os.mkdir(clock_bin)
for name, divisor in (("perl", 1), ("date", 1000)):
    clock = os.path.join(clock_bin, name)
    with open(clock, "w") as f:
        f.write(f'#!/bin/sh\nif [ -e "$CLOCK_TICK" ]; then t=$CLOCK_END; else touch "$CLOCK_TICK"; t=10900; fi\n'
                f'echo "$((t / {divisor}))"\n')
    os.chmod(clock, 0o755)
build_lane = os.path.join(os.path.dirname(SPAN), "build-lane.sh")
for lanes in ("1", "2"):
    for end_ms, wanted in (("15100", []), ("16100", [5_200_000_000])):
        p = tool(["bash", build_lane, "run", "true"], slot, BUILD_LANES=lanes, BUILD_LOCK_DIR=locks,
                 PATH=f'{clock_bin}:{os.environ["PATH"]}', CLOCK_TICK=os.path.join(fx, f"tick-{lanes}-{end_ms}"),
                 CLOCK_END=end_ms, CAFFEINATE="false")
        queued = [int(x["endTimeUnixNano"]) - int(x["startTimeUnixNano"])
                  for x in spans() if x["name"] == "queue: build lane"]
        check(f"build queue with {lanes} lanes and endpoints 10900–{end_ms} ms", p.returncode == 0 and queued == wanted,
              (queued, p.stderr))

# Story 1949: span.py inside the pipeline checkout, with no collector named, finds the main checkout's.
nm_span = os.path.join(nm_tree, "scripts", "native", "span.py")
os.makedirs(os.path.dirname(nm_span))
shutil.copy(SPAN, nm_span)
shutil.copy(os.path.join(os.path.dirname(SPAN), "agent_turns.py"), os.path.dirname(nm_span))
p = tool([sys.executable, nm_span, "mark", "context-grabber-cd34", "probe"], nm_tree, collector=None)
check("a pipeline checkout finds the main checkout's collector", len(spans()) == 1, (p.stderr, Collector.bodies))

# Story 1960: in the gate's checkout, a live step names the report's span for the step running now as its parent, and
# `just test`'s checks the report's "just test" span; the ids are the ones the report gives those spans.
spec = importlib.util.spec_from_file_location("span_mod", SPAN)
span_mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(span_mod)
w = sqlite3.connect(db_path)
w.execute("insert into step_results values ('s20','RUN2','test',3,'running',null,null,?,null,null)", (T + 2001,))
w.commit()
p1 = tool([sys.executable, SPAN, "parent"], nm_tree)
p2 = tool([sys.executable, SPAN, "parent", "command"], nm_tree)
p3 = tool([sys.executable, SPAN, "parent"], slot)
check("parent: the running step's report span in the gate's checkout, its command's for checks, none elsewhere",
      p1.stdout.strip() == span_mod.report_sid("RUN2", "test")
      and p2.stdout.strip() == span_mod.report_sid("RUN2", "test", "command") and p3.stdout.strip() == "",
      (p1.stdout, p2.stdout, p3.stdout))
w.execute("insert into step_rounds values ('r20','s20',1,'initial',1000,?,null,null,null,null)", (T + 2002,))
w.commit()
p4 = tool([sys.executable, SPAN, "parent", "command"], nm_tree)
check("parent: once a round of the step has finished, checks hang under the step, not its first command",
      p4.stdout.strip() == span_mod.report_sid("RUN2", "test"), p4.stdout)
w.execute("delete from step_rounds where id = 'r20'")
w.execute("delete from step_results where id = 's20'")
w.commit()

# Story 1959: parallel tool calls in one codex response are one model call, with that response's one usage record.
spec = importlib.util.spec_from_file_location("turns_mod", os.path.join(os.path.dirname(SPAN), "agent_turns.py"))
turns_mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(turns_mod)
par_dir = os.path.join(fx, "codex-par", "2027", "01", "16")
os.makedirs(par_dir)
with open(os.path.join(par_dir, "rollout-par.jsonl"), "w") as f:
    for line in (
        {"timestamp": iso(T + 1), "type": "session_meta", "payload": {"cwd": "/par"}},
        {"timestamp": iso(T + 1), "type": "turn_context", "payload": {"model": "gpt-par"}},
        {"timestamp": iso(T + 10), "type": "response_item", "payload": {
            "type": "function_call", "name": "exec_command", "call_id": "p1", "arguments": json.dumps({"cmd": "ls"})}},
        {"timestamp": iso(T + 10), "type": "response_item", "payload": {
            "type": "function_call", "name": "exec_command", "call_id": "p2", "arguments": json.dumps({"cmd": "pwd"})}},
        {"timestamp": iso(T + 10), "type": "token_usage_record", "payload": {"usage": {"input_tokens": 100}}},
        {"timestamp": iso(T + 12), "type": "response_item", "payload": {"type": "function_call_output", "call_id": "p1"}},
        {"timestamp": iso(T + 12), "type": "response_item", "payload": {"type": "function_call_output", "call_id": "p2"}},
        {"timestamp": iso(T + 20), "type": "response_item", "payload": {
            "type": "function_call", "name": "exec_command", "call_id": "p3", "arguments": json.dumps({"cmd": "id"})}},
        {"timestamp": iso(T + 20), "type": "token_usage_record", "payload": {"usage": {"input_tokens": 200}}},
        {"timestamp": iso(T + 21), "type": "response_item", "payload": {"type": "function_call_output", "call_id": "p3"}},
        {"timestamp": iso(T + 30), "type": "response_item", "payload": {"type": "message", "role": "assistant"}},
        {"timestamp": iso(T + 30), "type": "token_usage_record", "payload": {"usage": {"input_tokens": 300}}},
    ):
        f.write(json.dumps(line) + "\n")
os.environ["CODEX_SESSIONS"] = os.path.join(fx, "codex-par")
par = turns_mod.codex_turn("/par", T, T + 40)
del os.environ["CODEX_SESSIONS"]
chats = [(e["n"], e["start"] - T, e["end"] - T, e["input"]) for e in par if e["kind"] == "chat"]
tools = sorted((e["word"], e["start"] - T, e["end"] - T) for e in par if e["kind"] == "tool")
check("codex: two parallel calls are one chat span with one usage record; the next call gets the next",
      chats == [(1, 0, 10, 100), (2, 12, 20, 200), (3, 21, 30, 300)]
      and tools == [("id", 20, 21), ("ls", 10, 12), ("pwd", 10, 12)], (chats, tools))

# Stories 1947, 1952, 1953, 1958-1963: RUN1 reported: each span in the service of its kind and named for what it was,
# each agent call broken into model calls and commands, the sleep inside one named from the power log.
p = tool([sys.executable, REPORT, "native/thing-ab12"], slot)
s = spans()
svc = services()
K = "context-grabber-ab12"
by = {}
for x in s:
    by.setdefault(x["name"], []).append(x)
ids = {x["spanId"]: x for x in s}


def parent_name(x):
    return ids[x["parentSpanId"]]["name"] if x.get("parentSpanId") in ids else x.get("parentSpanId")


def secs(x):
    return (int(x["startTimeUnixNano"]) // 10**9 - T, int(x["endTimeUnixNano"]) // 10**9 - T)


def one(name):
    return by.get(name, [{}])[0]


def placed(name):
    return [(parent_name(x), secs(x), svc.get(x.get("spanId"))) for x in by.get(name, [])]


RUN = "#42 Thing title · 16m = 11m work + 1m merge wait + 2m idle"
check("report: every span in the bead's trace",
      s and all(x["traceId"] == hashlib.sha256(K.encode()).hexdigest()[:32] for x in s), [x["traceId"] for x in s])
check("report: the bead's top span named for its PR, from the run's start to the CI step's end",
      placed("#42 Thing title") == [(None, (0, 1000), "pipeline")]
      and one("#42 Thing title").get("spanId") == hashlib.sha256((K + ":root").encode()).hexdigest()[:16],
      sorted(by))
check("report: the run's name is its verdict, under the top span (story 1958)",
      placed(RUN) == [("#42 Thing title", (0, 1000), "pipeline")], [n for n in by if n.startswith("#42")])
check("report: the run tagged as the viewer and OTel search it",
      {k: attrs(one(RUN)).get(k) for k in ("pr", "parked_ms", "bead", "branch", "kind", "cicd.pipeline.name",
                                            "cicd.pipeline.result", "cicd.pipeline.run.id")}
      == {"pr": "42", "parked_ms": "20000", "bead": K, "branch": "native/thing-ab12", "kind": "run",
          "cicd.pipeline.name": "no-mistakes", "cicd.pipeline.result": "success", "cicd.pipeline.run.id": "RUN1"},
      attrs(one(RUN)))
check("report: each finished step under the run, in its service; CI is the merge wait; a skipped step not at all",
      placed("review: 2 rounds") == [(RUN, (10, 500), "pipeline")] and placed("test") == [(RUN, (500, 900), "pipeline")]
      and placed("merge wait 1m") == [(RUN, (900, 1000), "wait")] and not [n for n in by if n.startswith("lint")],
      sorted(by))
check("report: rounds named for their findings and fixes",
      placed("round 1: 2 findings") == [("review: 2 rounds", (10, 110), "pipeline")]
      and placed("round 2: fix 1, 1 open") == [("review: 2 rounds", (130, 490), "pipeline")], sorted(by))
check("report: gates in the wait service, named for the decision, with findings and who answered as tags (story 1961)",
      placed("gate: fix 1 of 2 (agent)") == [("review: 2 rounds", (110, 130), "wait")]
      and placed("gate: declined 1, go on (agent)") == [("review: 2 rounds", (490, 500), "wait")]
      and placed("gate: go on") == [("test", (880, 900), "wait")]
      and placed("gate: go on (1 findings)") == [("merge wait 1m", (950, 1000), "wait")]
      and {k: attrs(one("gate: fix 1 of 2 (agent)")).get(k) for k in ("finding_ids", "severities", "wait.answered_by",
                                                                      "kind", "step")}
      == {"finding_ids": "f1,f2", "severities": "1 error, 1 warning", "wait.answered_by": "interactive",
          "kind": "gate", "step": "review"}, sorted(by))
check("report: the test command in the check service with its checks; CI's watch in the wait service",
      placed("just test: 2 checks, 1 failed") == [("test", (500, 560), "check")]
      and placed("no CI, waiting for merge") == [("merge wait 1m", (900, 950), "wait")], sorted(by))
check("report: agent calls in their own services, named for the outcome; a fallen-back call is not an error",
      placed("codex review: 2 findings") == [("round 1: 2 findings", (10, 110), "codex")]
      and placed("codex review-fix") == [("round 2: fix 1, 1 open", (130, 400), "codex")]
      and placed("codex failed 2m → claude") == [("round 1", (560, 700), "codex")]
      and one("codex failed 2m → claude").get("status", {}).get("code") == 0
      and attrs(one("codex failed 2m → claude")).get("fallback") == "yes"
      and placed("claude test: 0 findings") == [("round 1", (700, 880), "claude")], sorted(by))
check("report: an agent call's active_ms is the gate's figure, idle_ms the rest (story 1963)",
      attrs(one("codex review: 2 findings")).get("active_ms") == "60000"
      and attrs(one("codex review: 2 findings")).get("idle_ms") == "40000"
      and attrs(one("codex review: 2 findings")).get("gen_ai.operation.name") == "invoke_agent", None)
review1 = sorted((x["name"], secs(x), svc.get(x["spanId"])) for x in s if parent_name(x) == "codex review: 2 findings")
check("report: a codex call: one chat span per model call, one execute_tool span per command (story 1959)",
      review1 == [("chat gpt-test #1", (10, 20), "codex"), ("chat gpt-test #2", (30, 50), "codex"),
                  ("chat gpt-test #3", (52, 108), "codex"), ("execute_tool exec: git diff", (20, 24), "codex"),
                  ("execute_tool exec: rg → exit 1", (20, 22), "codex"),
                  ("execute_tool exec_command: sed", (50, 52), "codex")], review1)
chat1 = attrs(one("chat gpt-test #1"))
check("report: a model call carries its model and tokens as gen_ai.*",
      {k: chat1.get(k) for k in ("gen_ai.request.model", "gen_ai.usage.input_tokens", "gen_ai.usage.output_tokens",
                                 "gen_ai.usage.cache_read.input_tokens", "gen_ai.usage.reasoning.output_tokens")}
      == {"gen_ai.request.model": "gpt-test", "gen_ai.usage.input_tokens": "1000", "gen_ai.usage.output_tokens": "50",
          "gen_ai.usage.cache_read.input_tokens": "400", "gen_ai.usage.reasoning.output_tokens": "7"}, chat1)
check("report: a command's exit code; red only when it failed",
      attrs(one("execute_tool exec: rg → exit 1")).get("exit_code") == "1"
      and one("execute_tool exec: rg → exit 1").get("status", {}).get("code") == 2
      and attrs(one("execute_tool exec: git diff")).get("exit_code") == "0"
      and one("execute_tool exec: git diff").get("status", {}).get("code") == 0, None)
fix_kids = sorted((x["name"], secs(x), svc.get(x["spanId"])) for x in s if parent_name(x) == "codex review-fix")
check("report: a silence with the Mac asleep is idle, named from the power log; the model gets what is left (story 1961)",
      fix_kids == [("Mac asleep 1m (lid closed)", (200, 300), "idle"), ("chat gpt-test #1", (300, 395), "codex"),
                   ("codex silent 1m", (130, 200), "idle")]
      and attrs(one("Mac asleep 1m (lid closed)")).get("idle.cause") == "sleep", fix_kids)
lid = [x["value"] for x in one("Mac asleep 1m (lid closed)")["attributes"] if x["key"] == "lid_closed"]
# Bead context-grabber-72ql: OTLP/JSON's intValue is an int64 in a string; "True" there made the collector refuse the POST.
check("report: a yes/no tag is a boolValue, never an intValue the collector refuses",
      lid == [{"boolValue": True}] and all(re.fullmatch(r"-?\d+", a["value"]["intValue"]) for x in spans()
                                           for a in x["attributes"] if "intValue" in a["value"]), lid)
claude_kids = sorted((x["name"], secs(x)) for x in s if parent_name(x) == "claude test: 0 findings")
check("report: a claude call: its model calls with tokens and its commands with exit codes",
      claude_kids == [("chat claude-test #1", (700, 710)), ("chat claude-test #2", (800, 820)),
                      ("chat claude-test #3", (830, 880)), ("execute_tool Bash: just test", (710, 800)),
                      ("execute_tool Bash: rg → exit 2", (820, 830))]
      and attrs(one("chat claude-test #1")).get("gen_ai.usage.cache_read.input_tokens") == "500", claude_kids)


def gaps(parent):
    kids = sorted((secs(x) for x in s if x.get("parentSpanId") == parent["spanId"]))
    cur, out = secs(parent)[0], []
    for a, b in kids:
        if a - cur > 15:
            out.append((cur, a))
        cur = max(cur, b)
    return out + ([(cur, secs(parent)[1])] if secs(parent)[1] - cur > 15 else [])


parents = {x.get("parentSpanId") for x in s}
check("report: no gap over 15 s unexplained inside a step, a round or a call that has parts",
      all(not gaps(x) for x in s if x["spanId"] in parents and x["name"] not in ("#42 Thing title", RUN)),
      [(x["name"], gaps(x)) for x in s if x["spanId"] in parents and gaps(x)])
check("report: every parent is in the trace, and nothing ends before it starts (story 1963)",
      all(x.get("parentSpanId") in ids for x in s if x.get("parentSpanId"))
      and all(int(x["endTimeUnixNano"]) > int(x["startTimeUnixNano"]) for x in s), None)
check("report: the merge, a moment at the CI step's end, under the run",
      placed("merged #42") == [(RUN, (1000, 1000), "pipeline")], sorted(by))
mg = [attrs(x) for x in s if x["name"] == "merged #42"]
check("report: the merge carries its commit, long and short, and a link to the PR's installs (story 1981)",
      mg and mg[0].get("sha") == "42" * 20 and mg[0].get("sha_short") == "424242424"
      and mg[0].get("installs", "").startswith("https://") and "service=device" in mg[0]["installs"]
      and "%22pr%22%3A%2242%22" in mg[0]["installs"], mg)
check("report: no intent, findings' text, command argument or output in any span",
      SECRET not in json.dumps(Collector.bodies) and ARG not in json.dumps(Collector.bodies)
      and LEAK not in json.dumps(Collector.bodies), None)
check("report: one POST, nothing printed", len(Collector.bodies) == 1 and p.stdout == "" and p.returncode == 0,
      (len(Collector.bodies), p.stdout, p.stderr))
p = tool([sys.executable, REPORT, "native/thing-ab12"], slot)
check("report: a second report of the same run sends nothing", not Collector.bodies, len(Collector.bodies))

# --wait: RUN2 is running; it ends while the report waits, then it is reported under the intent's bead.
done = {}


def finish_later():
    time.sleep(1.5)
    w = sqlite3.connect(db_path)
    w.execute("insert into step_results values ('s9','RUN2','review',1,'completed',0,5000,?,?,null)", (T + 2000, T + 2005))
    w.execute("update runs set status='completed', pr_state='merged' where id='RUN2'")
    w.commit()
    done["at"] = time.monotonic()


threading.Thread(target=finish_later, daemon=True).start()
p = tool([sys.executable, REPORT, "--wait", "native/drill-0314"], slot, SPAN_REPORT_POLL="0.2")
s = spans()
check("report --wait: sends once the run has ended, under the bead its intent names",
      "at" in done and {x["name"] for x in s} >= {"native/drill-0314 (no PR)", "review"}
      and all(x["traceId"] == hashlib.sha256(b"context-grabber-cd34").hexdigest()[:32] for x in s), [x["name"] for x in s])
p = tool([sys.executable, REPORT, "--wait", "native/drill-0314"], slot, collector=DOWN, SPAN_REPORT_WAIT="1")
check("report: collector down, exits 0 quietly", p.returncode == 0 and p.stderr == "" and p.stdout == "", p.stderr)
# RUN3: still running when the wait gives up, so nothing is sent; its test step was rerun from the start (the
# daemon moved started_at to T+3100), after a round 1 that ran from T+3000 to T+3050.
w = sqlite3.connect(db_path)
w.execute("insert into runs values ('RUN3','0a1b2c3d4e5f','native/rerun-ef56','running',null,0,'',null,?,?,'open')",
          (T + 3000, T + 3000))
w.execute("insert into step_results values ('s10','RUN3','test',1,'completed',0,100000,?,?,null)", (T + 3100, T + 3150))
w.executemany("insert into step_rounds values (?,?,?,?,?,?,null,null,null,'unknown')", [
    ("r10", "s10", 1, "initial", 50_000, T + 3050), ("r11", "s10", 2, "initial", 50_000, T + 3150)])
w.executemany("insert into agent_invocations values (?,?,?,?,?,?,?,?,?,?,null,null,?,?,?,null,null,null)", [
    ("a10", "RUN3", "test", 1, "test", "codex", "m", T + 3000, T + 3050, "ok", 1, 1, 1),
    ("a11", "RUN3", "test", 2, "test", "codex", "m", T + 3100, T + 3150, "ok", 1, 1, 1)])
w.commit()
p = tool([sys.executable, REPORT, "--wait", "native/rerun-ef56"], slot, SPAN_REPORT_WAIT="0.5", SPAN_REPORT_POLL="0.2")
check("report --wait: a run still running when the wait ends sends nothing", not Collector.bodies and p.returncode == 0,
      len(Collector.bodies))
w.execute("update runs set status='completed' where id='RUN3'")
w.commit()
p = tool([sys.executable, REPORT, "native/rerun-ef56"], slot)
s = spans()
names = [x["name"] for x in s]
ids = {x["spanId"]: x for x in s}
check("report: a run the wait gave up on is reported once it ends",
      any(n.startswith("native/rerun-ef56 (no PR) · ") for n in names), names)
check("report: a rerun step starts at its first round's turn, with no parked spell or command for the restart",
      [secs(x) for x in s if x["name"] == "test: 2 rounds"] == [(3000, 3150)]
      and not [n for n in names if n.startswith(("gate", "the test command", "just test"))]
      and sorted(secs(x) for x in s if x["name"].startswith("round ")) == [(3000, 3050), (3100, 3150)]
      and all(parent_name(x) == "test: 2 rounds" for x in s if x["name"].startswith("round ")),
      [(n, secs(x)) for n, x in zip(names, s)])

# Beads context-grabber-wj0u, -v9id: RUN4, PR 43, opened after the title cache was written; its turns ran a command
# continued over lines and a codex command given as an argv list. Neither puts an argument in a name.
with open(os.path.join(fx, "titles.json"), "w") as f:
    f.write('[{"number":42,"title":"Thing title"},{"number":43,"title":"Newer title"}]\n')
run4_tree = os.path.join(fx, "nm", "worktrees", "RUN4")
with open(os.path.join(codex_dir, "rollout-4.jsonl"), "w") as f:
    for line in (
        {"timestamp": iso(T + 4005), "type": "session_meta", "payload": {"cwd": run4_tree}},
        {"timestamp": iso(T + 4010), "type": "response_item", "payload": {
            "type": "function_call", "name": "exec_command", "call_id": "d1",
            "arguments": json.dumps({"cmd": ["rg", ARG, "src"]})}},
        {"timestamp": iso(T + 4012), "type": "response_item", "payload": {"type": "function_call_output", "call_id": "d1"}},
        {"timestamp": iso(T + 4020), "type": "response_item", "payload": {
            "type": "custom_tool_call", "name": "exec", "call_id": "d2",
            "input": 'await tools.exec_command({cmd:"python3 tool.py \\\\\\n  ' + ARG + ' \\\\\\n  --x"})'}},
        {"timestamp": iso(T + 4022), "type": "response_item", "payload": {"type": "custom_tool_call_output", "call_id": "d2"}},
    ):
        f.write(json.dumps(line) + "\n")
claude4 = os.path.join(fx, "claude", re.sub(r"[^A-Za-z0-9]", "-", run4_tree))
os.makedirs(claude4)
with open(os.path.join(claude4, "s.jsonl"), "w") as f:
    for line in (
        {"type": "assistant", "timestamp": iso(T + 4040), "message": {"content": [
            {"type": "tool_use", "id": "v1", "name": "Bash", "input": {"command": "gh pr create \\\n  --title t \\\n  " + ARG}}]}},
        {"type": "user", "timestamp": iso(T + 4045), "message": {"content": [{"type": "tool_result", "tool_use_id": "v1"}]}},
    ):
        f.write(json.dumps(line) + "\n")
w.execute("insert into runs values ('RUN4','0a1b2c3d4e5f','native/more-ab12','completed',?,0,'',"
          "'https://github.com/o/r/pull/43',?,?,'open')", (run4_tree, T + 4000, T + 4100))
w.execute("insert into step_results values ('s40','RUN4','review',1,'completed',0,90000,?,?,null)", (T + 4000, T + 4100))
w.executemany("insert into agent_invocations values (?,?,?,?,?,?,?,?,?,?,null,null,1,1,1,0,null,null)", [
    ("a40", "RUN4", "review", 1, "review", "codex", None, T + 4000, T + 4030, "ok"),
    ("a41", "RUN4", "review", 1, "review", "claude", None, T + 4030, T + 4100, "ok")])
w.commit()
p = tool([sys.executable, REPORT, "--run", "RUN4"], slot)
s = spans()
tools4 = sorted(x["name"] for x in s if attrs(x).get("gen_ai.operation.name") == "execute_tool")
check("report: a PR newer than the title cache is still named for its title",
      any(x["name"].startswith("#43 Newer title · ") for x in s), sorted(x["name"] for x in s))
check("report: a model call with no model in its transcript is named for its agent, never left blank (story 1963)",
      sorted(x["name"] for x in s if x["name"].startswith("chat ")) == ["chat claude #1", "chat claude #2", "chat codex #1", "chat codex #2"],
      sorted(x["name"] for x in s))
check("report: a continued command and an argv list name only their programs",
      tools4 == ["execute_tool Bash: gh pr", "execute_tool exec: python3", "execute_tool exec_command: rg"]
      and ARG not in json.dumps(Collector.bodies), tools4)
titles_state = os.path.join(fx, "titles-state")
os.makedirs(titles_state)
with open(os.path.join(titles_state, "pr-titles-o_r.json"), "w") as f:
    f.write('{"42": "Thing title"}')
p = subprocess.run([sys.executable, "-c", (
    "import importlib.util, sys; s = importlib.util.spec_from_file_location('r', sys.argv[1]); "
    "r = importlib.util.module_from_spec(s); s.loader.exec_module(r); u = 'https://github.com/o/r'; "
    "print(r.pr_titles(u, 43).get(42), r.pr_titles(u, 42).get(42))"), REPORT],
    env=dict(os.environ, SPAN_STATE_DIR=titles_state, SPAN_GH="false"), capture_output=True, text=True, timeout=60)
check("report: a failed refetch for a PR missing from a fresh cache keeps the cache's titles",
      p.stdout.split() == ["Thing", "title", "Thing", "title"], p.stdout + p.stderr)

# Story 1954: the backfill: every ended run, every repo, once; a run with no bead under "<repo>:<branch>". Story 1963:
# RUN8, which the first, unversioned report sent, is not sent again.
w.execute("insert into runs values ('RUN8','bbbbbbbbbbbb','old-thing','completed',null,0,'',null,?,?,'none')",
          (T + 4900, T + 4950))
w.execute("insert into step_results values ('s80','RUN8','lint',1,'completed',0,5000,?,?,null)", (T + 4900, T + 4905))
w.commit()
with open(os.path.join(state, "reported-RUN8"), "w") as f:
    f.write("RUN8")
p = tool([sys.executable, REPORT, "--all"], slot)
s = spans()
check("backfill: counts per repo, sending only what was not sent, and not a run the first report sent",
      "bug-kit\t2 runs\t1 sent now" in p.stdout and "context-grabber\t4 runs\t0 sent now" in p.stdout
      and not [x for x in s if attrs(x).get("run") == "RUN8"], p.stdout)
check("backfill: a run with no bead under a trace named for its repo and branch",
      s and all(x["traceId"] == hashlib.sha256(b"bug-kit:fix-thing").hexdigest()[:32] for x in s), [x["name"] for x in s])
p = tool([sys.executable, REPORT, "--all"], slot)
check("backfill: run again, it sends nothing twice", not Collector.bodies and "bug-kit\t2 runs\t0 sent now" in p.stdout,
      p.stdout)
# Story 1978 (bead context-grabber-r7pk): every report sweeps the last two days' ended runs not yet sent, every
# repo, oldest first, each once even when reports run together; a waiting report leaves the branch's checkout (a pool
# slot `treehouse return` empties) and logs every step, a stop by signal included.
report_log = os.path.join(state, "report.log")


def log_text():
    try:
        with open(report_log) as f:
            return f.read()
    except OSError:
        return ""


def runs_sent():
    """{run id: how many POSTs carried its run span} for the last check's requests."""
    out = {}
    for _, b in Collector.bodies:
        ids = {attrs(x).get("run") for rs in b["resourceSpans"] for ss in rs["scopeSpans"] for x in ss["spans"]}
        for r in ids - {None}:
            out[r] = out.get(r, 0) + 1
    return out


for rid, br, t in (("RUN10", "sweep-one", T + 6000), ("RUN11", "sweep-two", T + 6100)):
    w.execute("insert into runs values (?,'bbbbbbbbbbbb',?,'completed',null,0,'',null,?,?,'none')", (rid, br, t, t + 50))
    w.execute("insert into step_results values (?,?,'lint',1,'completed',0,5000,?,?,null)", ("s" + rid, rid, t, t + 5))
w.commit()
p = tool([sys.executable, REPORT, "native/thing-ab12"], slot, SPAN_SWEEP_DAYS="2")
sent = runs_sent()
check("sweep: a branch's report also sends other repos' ended runs not yet sent, oldest first, each once",
      sent == {"RUN10": 1, "RUN11": 1} and p.returncode == 0 and p.stdout == ""
      and [attrs(x).get("run") for x in spans() if attrs(x).get("kind") == "run"] == ["RUN10", "RUN11"]
      and "sweep: 2 ended runs of the last 2 days not yet sent; 2 sent now" in log_text(), (sent, log_text()[-800:]))
p = tool([sys.executable, REPORT, "native/thing-ab12"], slot, SPAN_SWEEP_DAYS="2")
check("sweep: run again, it sends nothing twice", not Collector.bodies
      and "sweep: 0 ended runs of the last 2 days not yet sent; 0 sent now" in log_text(), len(Collector.bodies))

for rid, br, t in (("RUN12", "race-one", T + 6200), ("RUN13", "race-two", T + 6300)):
    w.execute("insert into runs values (?,'bbbbbbbbbbbb',?,'completed',null,0,'',null,?,?,'none')", (rid, br, t, t + 50))
    w.execute("insert into step_results values (?,?,'lint',1,'completed',0,5000,?,?,null)", ("s" + rid, rid, t, t + 5))
w.commit()
e = {k: v for k, v in os.environ.items() if k not in ("BEAD", "SPAN_PARENT", "PIPELINE_TRACES")}
e.update(SPAN_STATE_DIR=state, SPAN_SHORT_MS="0", PIPELINE_TRACES=UP, SPAN_SWEEP_DAYS="2", **fx_env)
fresh()
procs = [subprocess.Popen([sys.executable, REPORT] + a, cwd=slot, env=e, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
         for a in (["--sweep"], ["--sweep"], ["--run", "RUN12"], ["--run", "RUN13"], ["native/thing-ab12"])]
for pr in procs:
    pr.wait(timeout=60)
sent = runs_sent()
check("sweep: reports and sweeps at once send each run once (no duplicate span ids)",
      sent == {"RUN12": 1, "RUN13": 1} and all(pr.returncode == 0 for pr in procs), sent)

# A waiting report: it leaves the slot for the main checkout and its caller's process group, and says so in the log.
w.execute("insert into runs values ('RUN14','0a1b2c3d4e5f','native/leave-ab12','running',null,0,'',null,?,?,'open')",
          (T + 6400, T + 6400))
w.execute("insert into step_results values ('s14','RUN14','lint',1,'completed',0,5000,?,?,null)", (T + 6400, T + 6405))
w.commit()
with open(os.path.join(main, "scripts", "native", "pipeline-week.py"), "w") as f:
    f.write("import os\nprint('fake week page in ' + os.getcwd())\n")
fresh()
launched = subprocess.run(["bash", "-c", '"$0" --wait --week "$1" </dev/null >>"$2" 2>&1 & echo $!', REPORT,
                           "native/leave-ab12", report_log], cwd=slot, capture_output=True, text=True,
                          env=dict(e, SPAN_REPORT_POLL="0.2", SPAN_SWEEP_DAYS="0"), timeout=30)
wpid = launched.stdout.strip()


def own_log():
    return "".join(x for x in log_text().splitlines(True) if f" [{wpid}] " in x)


deadline = time.monotonic() + 30
while "native/leave-ab12: run RUN14 is running" not in own_log() and time.monotonic() < deadline:
    time.sleep(0.1)
started = re.search(r"report starts \(wait=True, ppid \d+, group (\d+), folder (.*)\)", own_log())
check("report --wait --week, as pre-merge starts it: leaves the slot for the main checkout and the caller's group",
      wpid.isdigit() and started is not None and started.group(2) == main
      and int(started.group(1)) not in (os.getpgrp(), os.getpgid(0)), (wpid, own_log()[-600:]))
w.execute("update runs set status='completed' where id='RUN14'")
w.commit()
deadline = time.monotonic() + 30
while "week page: exit" not in own_log() and time.monotonic() < deadline:
    time.sleep(0.1)
check("report --week: once the run is sent, the main checkout's week page runs from there, into the log",
      f"fake week page in {main}\n" in log_text() and f"week page: exit 0" in own_log(), own_log()[-600:])
check("report --wait: logs the status it saw and the run it sent, with its trace",
      "native/leave-ab12: run RUN14 is completed" in log_text()
      and re.search(r"run RUN14 \(native/leave-ab12, completed\): sent \d+ spans in trace "
                    + hashlib.sha256(b"context-grabber-ab12").hexdigest()[:32], log_text())
      and runs_sent() == {"RUN14": 1}, log_text()[-600:])
w.execute("insert into runs values ('RUN15','0a1b2c3d4e5f','native/stop-ab12','running',null,0,'',null,?,?,'open')",
          (T + 6500, T + 6500))
w.commit()
waiting = subprocess.Popen([sys.executable, REPORT, "--wait", "native/stop-ab12"], cwd=slot,
                           env=dict(e, SPAN_REPORT_POLL="0.2", SPAN_SWEEP_DAYS="0"))
deadline = time.monotonic() + 30
while "native/stop-ab12: run RUN15 is running" not in log_text() and time.monotonic() < deadline:
    time.sleep(0.1)
second = subprocess.run([sys.executable, REPORT, "--wait", "native/stop-ab12"], cwd=slot, timeout=60,
                        env=dict(e, SPAN_REPORT_POLL="0.2", SPAN_SWEEP_DAYS="0"), capture_output=True)
check("report --wait: a second waiting report that finds the branch's lock taken has left the slot too",
      second.returncode == 0 and f"native/stop-ab12: a report for this branch is already waiting (folder {main})"
      in log_text(), log_text()[-400:])
waiting.terminate()
waiting.wait(timeout=30)
check("report --wait: a stop by signal is in the log", "stopped by signal 15" in log_text(), log_text()[-400:])
w.execute("insert into runs values ('RUN16','bbbbbbbbbbbb','down-one','completed',null,0,'',null,?,?,'none')",
          (T + 6600, T + 6650))
w.commit()
p = tool([sys.executable, REPORT, "--sweep"], slot, collector=DOWN, SPAN_SWEEP_DAYS="2")
check("report: a send that fails is in the log, quietly, and the run stays unsent",
      p.returncode == 0 and p.stdout == "" and p.stderr == "" and "send failed: URLError" in log_text()
      and "run RUN16 (down-one): " in log_text() and not os.path.exists(os.path.join(state, "reported3-RUN16")),
      log_text()[-600:])
w.execute("insert into runs values ('RUN17','bbbbbbbbbbbb','busy-one','failed',null,0,'',null,?,?,'none')",
          (T + 6700, T + 6750))
w.execute("insert into runs values ('RUN18','bbbbbbbbbbbb','busy-one','running',null,0,'',null,?,?,'none')",
          (T + 6800, T + 6800))
w.commit()
p = tool([sys.executable, REPORT, "--sweep"], slot, SPAN_SWEEP_DAYS="2")
sent = runs_sent()
check("sweep: a branch with a newer run still going is left to its own report, so its top span isn't cut short",
      "RUN17" not in sent and "RUN18" not in sent and sent.get("RUN16") == 1
      and not os.path.exists(os.path.join(state, "reported3-RUN17")), sent)
for rid, t in (("RUN19", T + 6900), ("RUN20", T + 7000)):
    w.execute("insert into runs values (?,'bbbbbbbbbbbb','bead-race','completed',null,0,'',null,?,?,'merged')",
              (rid, t, t + 50))
    w.execute("insert into step_results values (?,?,'lint',1,'completed',0,5000,?,?,null)", ("s" + rid, rid, t, t + 5))
w.commit()
fresh()
procs = [subprocess.Popen([sys.executable, REPORT, "--run", r], cwd=slot, env=dict(e, SPAN_SWEEP_DAYS="0"),
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE) for r in ("RUN19", "RUN20")]
for pr in procs:
    pr.wait(timeout=60)
tops = [x for x in spans() if attrs(x).get("kind") == "pr"]
check("report: two reports of one bead's runs at once send its top span once (no duplicate span ids)",
      len(tops) == 1 and {attrs(x).get("run") for x in spans() if attrs(x).get("kind") == "run"} == {"RUN19", "RUN20"},
      (len(tops), runs_sent()))
w.execute("insert into runs values ('RUN23','bbbbbbbbbbbb','root-owner','failed',null,0,'',null,?,?,'none')",
          (T + 7100, T + 7150))
w.execute("insert into runs values ('RUN24','bbbbbbbbbbbb','root-owner','completed',null,0,'',null,?,?,'merged')",
          (T + 7200, T + 7250))
for rid, t in (("RUN23", T + 7100), ("RUN24", T + 7200)):
    w.execute("insert into step_results values (?,?,'lint',1,'completed',0,5000,?,?,null)", ("s" + rid, rid, t, t + 5))
w.commit()
p = tool([sys.executable, REPORT, "--sweep"], slot, SPAN_SWEEP_DAYS="2")
tops = [x for x in spans() if attrs(x).get("kind") == "pr"]
runs_order = [attrs(x).get("run") for x in spans() if attrs(x).get("kind") == "run"]
check("sweep: an earlier failed run sent first leaves the top span to the newest run, ending where it ends",
      runs_order == ["RUN23", "RUN24"] and len(tops) == 1 and attrs(tops[0]).get("run") == "RUN24"
      and int(tops[0]["startTimeUnixNano"]) == (T + 7100) * 10**9
      and int(tops[0]["endTimeUnixNano"]) == (T + 7205) * 10**9, (runs_order, [attrs(x) for x in tops]))
now = int(time.time())
w.execute("insert into runs values ('RUN25','bbbbbbbbbbbb','late-merge','completed',null,0,'',null,?,?,'merged')",
          (now - 3 * 86400, now - 3600))
w.execute("insert into runs values ('RUN26','bbbbbbbbbbbb','long-gone','completed',null,0,'',null,?,?,'merged')",
          (now - 5 * 86400, now - 3 * 86400))
w.commit()
p = tool([sys.executable, REPORT, "--sweep"], slot, SPAN_SWEEP_DAYS="2")
sent = runs_sent()
check("sweep: the window is when a run ended: started three days ago and merged an hour ago is sent; ended three days"
      " ago is not", sent == {"RUN25": 1}, sent)
# Bead context-grabber-iccs: a run cancelled before its rerun, swept while no newer run exists yet, doesn't own the top
# span (it isn't completed and its PR isn't merged or closed); the rerun that merges does, from the first run's start to its own end.
w.execute("insert into runs values ('RUN27','bbbbbbbbbbbb','rerun-later','cancelled',null,0,'',"
          "'https://github.com/o/r/pull/77',?,?,'open')", (now - 7200, now - 7000))
w.execute("insert into step_results values ('s27','RUN27','lint',1,'completed',0,5000,?,?,null)", (now - 7200, now - 7195))
w.commit()
p = tool([sys.executable, REPORT, "--sweep"], slot, SPAN_SWEEP_DAYS="2")
check("top span: a cancelled run swept before its rerun is sent without the bead's top span",
      runs_sent() == {"RUN27": 1} and not [x for x in spans() if attrs(x).get("kind") == "pr"],
      [x["name"] for x in spans()])
w.execute("insert into runs values ('RUN28','bbbbbbbbbbbb','rerun-later','completed',null,0,'',"
          "'https://github.com/o/r/pull/77',?,?,'merged')", (now - 6000, now - 3000))
w.execute("insert into step_results values ('s28','RUN28','lint',1,'completed',0,5000,?,?,null)", (now - 6000, now - 5995))
w.commit()
p = tool([sys.executable, REPORT, "--sweep"], slot, SPAN_SWEEP_DAYS="2")
tops = [x for x in spans() if attrs(x).get("kind") == "pr"]
check("top span: the rerun that merged owns it, from the cancelled run's start to the rerun's end",
      runs_sent() == {"RUN28": 1} and len(tops) == 1 and attrs(tops[0]).get("run") == "RUN28"
      and int(tops[0]["startTimeUnixNano"]) == (now - 7200) * 10**9, [attrs(x) for x in tops])
# A completed run owns the top span even when the daemon still records its PR as open: the merge lands after it ends.
w.execute("insert into runs values ('RUN29','bbbbbbbbbbbb','merged-after-run','completed',null,0,'',"
          "'https://github.com/o/r/pull/78',?,?,'open')", (now - 5000, now - 4000))
w.execute("insert into step_results values ('s29','RUN29','lint',1,'completed',0,5000,?,?,null)", (now - 5000, now - 4995))
w.commit()
p = tool([sys.executable, REPORT, "--sweep"], slot, SPAN_SWEEP_DAYS="2")
tops = [x for x in spans() if attrs(x).get("kind") == "pr"]
check("top span: a completed run whose PR the daemon still records as open owns it",
      runs_sent() == {"RUN29": 1} and len(tops) == 1 and attrs(tops[0]).get("run") == "RUN29", [attrs(x) for x in tops])
# Story 1966: a passed step under 5 s isn't a row: live, it is a count on its parent; in a report, neighbours fold
# into one "N quick steps" span, the rest into a count, and no gap opens. A check's own fixtures send nothing.
p, _ = run([BEAD, "outer", "--", "sh", "-c", f"sleep 0.6; {sys.executable} {SPAN} {BEAD} inner -- true"],
           SPAN_SHORT_MS="300")
s = spans()
check("live: a short passed step is a count on its parent, not a row",
      [x["name"] for x in s] == ["outer"] and attrs(s[0]).get("short_children") == "1", [x["name"] for x in s])
p, _ = run([BEAD, "fails fast", "--", "sh", "-c", "exit 3"], SPAN_SHORT_MS="300")
check("live: a short step that failed is still a row", [x["name"] for x in spans()] == ["fails fast"], None)
p, _ = run([BEAD, "handles failure", "--", "sh", "-c", f"{sys.executable} {SPAN} {BEAD} failed-child -- false; true"],
           SPAN_SHORT_MS="60000")
s = {x["name"]: x for x in spans()}
check("live: a short successful parent remains when a failed child references it",
      p.returncode == 0 and set(s) == {"handles failure", "failed-child"}
      and s["failed-child"].get("parentSpanId") == s["handles failure"]["spanId"], list(s))
blocked_state = os.path.join(fx, "blocked-state")
os.mkdir(blocked_state)
with open(os.path.join(blocked_state, "short"), "w"):
    pass
p, _ = run([BEAD, "storage failure", "--", "printf", "ok"], SPAN_SHORT_MS="0", SPAN_STATE_DIR=blocked_state)
check("live: inaccessible count storage does not change the command",
      p.returncode == 0 and p.stdout == "ok" and [x["name"] for x in spans()] == ["storage failure"], p.stderr)
local_state = os.path.join(fx, "local-state")
for threshold in ("", "invalid", "inf", "nan"):
    p, _ = run([BEAD, "quick", "--", "printf", "ok"], SPAN_SHORT_MS=threshold, SPAN_STATE_DIR=local_state)
    check(f"live: threshold {threshold!r} uses the 5 s default",
          p.returncode == 0 and p.stdout == "ok" and not spans(), p.stderr)
# The send gives up after SPAN_TIMEOUT (2 s); with four host checks at once the root span missed the collector and
# this check saw nothing (gate run 01M9VA99, 2026-12-14). It counts children, not the timeout, so give it room.
p, _ = run(["finish", BEAD], SPAN_STATE_DIR=local_state, SPAN_TIMEOUT="20")
check("live: the bead root includes its four quick children",
      [(x["spanId"], attrs(x).get("short_children")) for x in spans()] == [(root, "4")], p.stderr)

fold_state = os.path.join(fx, "fold-state")
run5_tree = os.path.join(fx, "nm", "worktrees", "RUN5")
with open(os.path.join(codex_dir, "rollout-5.jsonl"), "w") as f:
    events = [(6099, "session_meta", {"cwd": run5_tree})]
    for start, end, word, wall in ((6103, 6106, "whoami", 3), (6130, 6148, "pwd", 4), (6158, None, "id", None)):
        events.append((start, "response_item", {"type": "function_call", "name": "exec_command", "call_id": word,
                                                "arguments": json.dumps({"cmd": word})}))
        if end:
            events.append((end, "response_item", {"type": "function_call_output", "call_id": word,
                                                 "output": json.dumps({"exit_code": 0, "wall_time_seconds": wall})}))
    for start, passed, failed_tool in ((6170, "uname", "stat"), (6220, "date", "ls")):
        for begin, result, word, wall, code in ((1, 19, passed, 3.5, 0), (2, 3, failed_tool, 1, 1)):
            events.append((start + begin, "response_item", {"type": "function_call", "name": "exec_command",
                           "call_id": word, "arguments": json.dumps({"cmd": word})}))
            events.append((start + result, "response_item", {"type": "function_call_output", "call_id": word,
                           "output": json.dumps({"exit_code": code, "wall_time_seconds": wall})}))
    events.append((6198, "response_item", {"type": "message", "role": "assistant"}))
    for offset, event_type, payload in events:
        f.write(json.dumps({"timestamp": iso(T + offset), "type": event_type, "payload": payload}) + "\n")
w.executemany("insert into runs values (?,'0a1b2c3d4e5f',?,'completed',?,0,'',null,?,?,'merged')", [
    ("RUN5", "native/fold-ab12", run5_tree, T + 6000, T + 6239),
    ("RUN6", "native/no-agent-cd34", nm_tree, T + 6200, T + 6204)])
test_log = os.path.join(logs, "test.log")
w.executemany("insert into step_results values (?,?,?,?,?,?,?,?,?,?)", [
    ("s50", "RUN5", "test", 1, "completed", 0, 8000, T + 6000, T + 6008, test_log),
    ("s51", "RUN5", "review", 2, "completed", 0, 109000, T + 6100, T + 6239, None),
    ("s60", "RUN6", "test", 1, "completed", 0, 4000, T + 6200, T + 6204, test_log)])
w.execute("insert into step_rounds values ('r60','s60',1,'initial',4000,?,null,null,null,'unknown')", (T + 6204,))
w.executemany("insert into agent_invocations values (?,?,?,?,?,?,?,?,?,?,null,null,1,1,1,0,null,null)", [
    ("a50", "RUN5", "test", 1, "test", "codex", None, T + 6004, T + 6006, "error"),
    ("a51", "RUN5", "test", 1, "test", "claude", None, T + 6006, T + 6008, "ok"),
    ("a52", "RUN5", "review", 1, "review", "codex", None, T + 6100, T + 6160, "ok"),
    ("a53", "RUN5", "review", 1, "review-overlap", "codex", "overlap", T + 6170, T + 6200, "ok"),
    ("a54", "RUN5", "review", 1, "review-tail", "codex", "tail", T + 6220, T + 6239, "ok")])
w.commit()
for run_id, key in (("RUN5", "context-grabber-ab12"), ("RUN6", "context-grabber-cd34")):
    command_sid = span_mod.report_sid(run_id, "test", "command")
    key_root = span_mod.root_id(key)
    for parent in (command_sid, key_root, span_mod.report_sid(run_id, "test")):
        run([key, "quick check", "--", "true"], SPAN_PARENT=parent, SPAN_STATE_DIR=fold_state, SPAN_SHORT_MS="5000")
        path = os.path.join(fold_state, "short", parent)
        past = time.time() - 172800
        os.utime(path, (past, past))
    run([key, "failed check", "--", "false"], SPAN_PARENT=command_sid, SPAN_STATE_DIR=fold_state, SPAN_SHORT_MS="5000")
    live = spans()
    report_args = [sys.executable, REPORT, "--run", run_id]
    tool(report_args, slot, collector=DOWN, SPAN_STATE_DIR=fold_state, SPAN_SHORT_MS="")
    p = tool(report_args, slot, SPAN_STATE_DIR=fold_state, SPAN_SHORT_MS="")
    s = spans()
    ids = {x["spanId"]: x for x in s}
    check(f"report {run_id}: a four-second test command keeps live children and counts after a retry",
          p.returncode == 0 and [(x["name"], x.get("parentSpanId")) for x in live] == [("failed check", command_sid)]
          and ids.get(command_sid, {}).get("name") == "just test: 2 checks, 1 failed"
          and attrs(ids[command_sid]).get("short_children") == "1"
          and attrs(ids[key_root]).get("short_children") == "1"
          and attrs(ids[span_mod.report_sid(run_id, "test")]).get("short_children") == ("2" if run_id == "RUN5" else "1"),
          [(x["name"], attrs(x).get("short_children")) for x in s])
    if run_id == "RUN5":
        by = {x["name"]: [x] for x in s}
        quick = [x for x in s if " quick steps: " in x["name"]]
        check("report: the adjacent three-second chat and command become exactly one six-second rollup",
              [(x["name"], secs(x), attrs(x).get("folded"), parent_name(x)) for x in quick]
              == [("2 quick steps: chat, whoami", (6100, 6106), "2", "codex review: 0 findings")]
              and attrs(one("codex review: 0 findings")).get("short_children") is None
              and "chat codex #1" not in by and "execute_tool exec_command: whoami" not in by, quick)
        check("report: a four-second command stays when removing it would open an 18-second gap",
              "execute_tool exec_command: pwd" in by and "codex review: 0 findings" in by
              and secs(one("execute_tool exec_command: pwd")) == (6130, 6134)
              and not gaps(one("codex review: 0 findings")), sorted(by))
        for word, purpose, start in (("uname", "review-overlap", 6170), ("date", "review-tail", 6220)):
            turn = one(f"codex {purpose}: 0 findings")
            success = one(f"execute_tool exec_command: {word}")
            check(f"report: overlapping tools preserve the 14.5 s gap in {purpose}",
                  bool(turn and success) and success.get("parentSpanId") == turn["spanId"]
                  and int(success["endTimeUnixNano"]) == (T + start + 4) * 10**9 + 500_000_000
                  and not gaps(turn), gaps(turn) if turn else sorted(by))
        check("report: a recovered failure stays neutral and a tool with no result stays visible",
              one("codex failed 2s → claude").get("status") == {"code": 0} and "execute_tool exec_command: id" in by,
              sorted(by))

# Story 1966: a short command whose output codex truncated (a result, no exit code) in a call that succeeded is folded.
run7_tree = os.path.join(fx, "nm", "worktrees", "RUN7")
with open(os.path.join(codex_dir, "rollout-7.jsonl"), "w") as f:
    for offset, event_type, payload in (
            (7000, "session_meta", {"cwd": run7_tree}),
            (7010, "response_item", {"type": "function_call", "name": "exec_command", "call_id": "h1",
                                     "arguments": json.dumps({"cmd": "hostname"})}),
            (7012, "response_item", {"type": "function_call_output", "call_id": "h1",
                                     "output": "Warning: truncated output"}),
            (7039, "response_item", {"type": "message", "role": "assistant"})):
        f.write(json.dumps({"timestamp": iso(T + offset), "type": event_type, "payload": payload}) + "\n")
w.execute("insert into runs values ('RUN7','0a1b2c3d4e5f','native/exit-ab12','completed',?,0,'',null,?,?,'none')",
          (run7_tree, T + 7000, T + 7040))
w.execute("insert into step_results values ('s70','RUN7','review',1,'completed',0,40000,?,?,null)", (T + 7000, T + 7040))
w.execute("insert into agent_invocations values ('a70','RUN7','review',1,'review','codex',null,?,?,'ok',null,null,"
          "1,1,1,0,null,null)", (T + 7000, T + 7040))
w.commit()
p = tool([sys.executable, REPORT, "--run", "RUN7"], slot, SPAN_STATE_DIR=fold_state, SPAN_SHORT_MS="")
names = [x["name"] for x in spans()]
check("report: a short command with a result but no exit code, in a call that succeeded, is folded",
      p.returncode == 0 and "codex review: 0 findings" in names
      and not [n for n in names if n.startswith("execute_tool exec_command: hostname")], names)

leaky = os.path.join(fx, "test-fake-leak.sh")
with open(leaky, "w") as f:
    f.write(f'#!/bin/sh\n[ -z "${{SPAN_CHILDREN_OFF+x}}" ] && [ "${{PIPELINE_TRACES-unset}}" = "" ] || exit 9\n'
            f'{sys.executable} {SPAN} {BEAD} fixture-inner -- true\n')
os.chmod(leaky, 0o755)
host_checks = os.path.join(os.path.dirname(SPAN), "host-checks.sh")
check_env = dict(BEAD=BEAD, HOST_LANES="1", BUILD_LOCK_DIR=locks, HOST_CHECK_TIMES="off", SPAN_KEEP_SHORT="")


def unqueued():
    """The spans, less a "queue: host slot" one: on a loaded Mac the fixture's check can wait 5 s for its slot, and the
    wait's span (story 1960) is not what these checks are about."""
    return [x for x in spans() if x["name"] != "queue: host slot"]


p = tool([host_checks], slot, stdin=f"{leaky}\n", **check_env)
s = unqueued()
by = {x["name"]: [x] for x in s}
wrapper = one("just test")
check("a check's own fixtures never reach the collector, and its named check nests under just test",
      p.returncode == 0 and set(by) == {"just test", "test-fake-leak.sh"}
      and one("test-fake-leak.sh").get("parentSpanId") == wrapper["spanId"], (p.returncode, sorted(by), p.stdout))
p = tool([host_checks], slot, stdin=f"{leaky}\n", **dict(check_env, SPAN_SHORT_MS="60000"))
check("a fast just test keeps its check total",
      p.returncode == 0 and [(x["name"], attrs(x).get("short_children")) for x in unqueued()] == [("just test", "1")],
      (p.returncode, p.stdout, spans()))
p = tool([host_checks], slot, collector="", stdin=f"{leaky}\n", **check_env)
check("a collector-off run consumes the check's suppression flag", p.returncode == 0 and not spans(), p.stdout)
p = tool(["lockf", "-k", os.path.join(locks, "host-1.lock"), "env", "HOST_LANE=1",
          f"HOST_LANE_HELD={os.path.join(locks, 'host-1.lock')}", host_checks],
         slot, stdin=f"{leaky}\n", **check_env)
check("a check reusing a held host slot still consumes the suppression flag",
      p.returncode == 0 and [x["name"] for x in spans()] == ["just test"], p.stdout)

# Story 1966 (bead context-grabber-n0rd): `just test` opens one "just test" span before the lint, so swift-format's and
# SwiftLint's spans and every host check nest under it, never on the bead's top span; host-checks.sh opens no second.
# A fake `just` stands in for the recipes: its test-full runs two lint stand-ins in host slots, then the host checks.
fake_bin = os.path.join(fx, "bin")
os.makedirs(fake_bin)
for lint in ("fake-swift-format.sh", "fake-swiftlint.sh"):
    with open(os.path.join(fx, lint), "w") as f:
        f.write("#!/bin/sh\nexit ${FAKE_LINT_EXIT:-0}\n" if lint == "fake-swiftlint.sh" else "#!/bin/sh\nexit 0\n")
    os.chmod(os.path.join(fx, lint), 0o755)
with open(os.path.join(fake_bin, "just"), "w") as f:
    f.write(f'#!/bin/sh\n[ "$*" = test-full ] || exit 7\n'
            f'bash {HOST_LANE} run {os.path.join(fx, "fake-swift-format.sh")} || exit 1\n'
            f'bash {HOST_LANE} run {os.path.join(fx, "fake-swiftlint.sh")} || exit 1\n'
            f'printf "%s\\n" {leaky} | {host_checks}\n')
os.chmod(os.path.join(fake_bin, "just"), 0o755)
test_select = os.path.join(os.path.dirname(SPAN), "test-select.py")
select_env = dict(check_env, PATH=fake_bin + os.pathsep + os.environ["PATH"])
p = tool([sys.executable, test_select, "--full"], slot, **select_env)
s = spans()
by = {}
for x in s:
    by.setdefault(x["name"], []).append(x)
lint_names = [n for n in by if "swift" in n]
wrapper = one("just test")
check("just test: one span over the lint and the host checks, each nested under it, none on the top span",
      p.returncode == 0 and len(by.get("just test", [])) == 1 and wrapper.get("parentSpanId") == root
      and len(lint_names) == 2
      and all(x.get("parentSpanId") == wrapper["spanId"] for n in [*lint_names, "test-fake-leak.sh"] for x in by[n])
      and not [x["name"] for x in s if x.get("parentSpanId") == root and x is not wrapper],
      (p.returncode, p.stderr[-600:], [(x["name"], x.get("parentSpanId")) for x in s]))
p = tool([sys.executable, test_select, "--full"], slot, **dict(select_env, FAKE_LINT_EXIT="3"))
s = spans()
wrappers = [x for x in s if x["name"] == "just test"]
failed_lint = [x for x in s if "swiftlint" in x["name"]]
check("just test: a lint failure reaches the just test span, red with its exit, and no host check runs",
      p.returncode == 1 and len(wrappers) == 1 and wrappers[0]["status"]["code"] == 2
      and attrs(wrappers[0]).get("exit_code") == "1" and len(failed_lint) == 1
      and failed_lint[0]["status"]["code"] == 2 and attrs(failed_lint[0]).get("exit_code") == "3"
      and failed_lint[0].get("parentSpanId") == wrappers[0]["spanId"]
      and not [x for x in s if x["name"] == "test-fake-leak.sh"],
      (p.returncode, [(x["name"], x.get("parentSpanId"), x["status"], attrs(x).get("exit_code")) for x in s]))
w = sqlite3.connect(db_path)
w.execute("insert into step_results values ('s21','RUN2','test',3,'running',null,null,?,null,null)", (T + 2001,))
w.commit()
p = tool([sys.executable, test_select, "--full"], nm_tree, **select_env)
s = spans()
gate_parent = span_mod.report_sid("RUN2", "test", "command")
check("just test in the gate: the lint and the checks under the report's just test span, no span of its own",
      p.returncode == 0 and "just test" not in [x["name"] for x in s]
      and sorted(x["name"] for x in s if x.get("parentSpanId") == gate_parent and "queue" not in x["name"])
      == sorted([*lint_names, "test-fake-leak.sh"]),
      (p.returncode, p.stderr[-600:], [(x["name"], x.get("parentSpanId")) for x in s]))
w.execute("delete from step_results where id = 's21'")
w.commit()

# Stories 1950, 1962: an install is its own trace, a span for each PR merged since the device's previous install.
sh("git", "-c", "user.email=t@t", "-c", "user.name=t", "commit", "-q", "--allow-empty", "-m", "work", cwd=slot)
tip = subprocess.run(["git", "-c", "user.email=t@t", "-c", "user.name=t", "commit-tree", "HEAD^{tree}", "-p",
                      "native/drill-0314", "-m", "drill"], cwd=main, capture_output=True, text=True).stdout.strip()
sh("git", "update-ref", "refs/heads/native/drill-0314", tip, cwd=main)
before = subprocess.run(["git", "rev-parse", "HEAD"], cwd=main, capture_output=True, text=True).stdout.strip()
for b, n in (("native/thing-ab12", 7), ("native/drill-0314", 8)):
    sh("git", "-c", "user.email=t@t", "-c", "user.name=t", "merge", "-q", "--no-ff", b, "-m",
       f"Merge pull request #{n} from o/{b}", cwd=main)
after = subprocess.run(["git", "rev-parse", "HEAD"], cwd=main, capture_output=True, text=True).stdout.strip()
ledger = os.path.join(fx, "deploys.jsonl")
with open(ledger, "w") as f:  # the phone's last install was `before`; an offer of `after` since is not an install
    f.write(json.dumps({"device": "phone", "sha": before[:9], "kind": "network"}) + "\n")
    f.write(json.dumps({"device": "phone", "sha": after, "kind": "ota_posted"}) + "\n")
    f.write(json.dumps({"device": "ipad", "sha": after, "kind": "ota_posted"}) + "\n")
count = subprocess.run(["git", "rev-list", "--count", after], cwd=main, capture_output=True, text=True).stdout.strip()
S = int(time.time() * 1000) // 1000 * 1000
install_args = ["phone", "network", after[:9], f"start={S}", f"build_start={S}", f"build_end={S + 58000}",
                f"install_end={S + 79000}", f"end={S + 92000}", "outcome=confirmed", f"reported_at={S + 85000}",
                f"reported={after[:8]}", "launch=launched"]
p = tool([sys.executable, SPAN, "installed"] + install_args, main, LEAD_TIMES_DEPLOYS=ledger)
s = spans()
svc = services()
tid = hashlib.sha256(f"install context-grabber phone {after} {S}".encode()).hexdigest()[:32]
top = [x for x in s if not x.get("parentSpanId")]
kids = {x["name"]: x for x in s if x.get("parentSpanId")}
check("install: one trace per attempt (app, device, commit, start), all in the device service (stories 1962, 1981)",
      p.returncode == 0 and s and all(x["traceId"] == tid for x in s) and len(top) == 1 and set(svc.values()) == {"device"},
      (p.stderr, [x["name"] for x in s]))
t = attrs(top[0]) if top else {}
check("install: named for device, app, commit, its PRs and how long the oldest waited (story 1981)",
      top and re.fullmatch(rf"phone Grabber {after[:8]} · 2 PRs #7–#8 · oldest waited \dm", top[0]["name"]),
      top and top[0]["name"])
def at_s(x):
    return (int(x["startTimeUnixNano"]) // 10**9 - S // 1000, int(x["endTimeUnixNano"]) // 10**9 - S // 1000)


NONE = {"startTimeUnixNano": "0", "endTimeUnixNano": "0"}
check("install: a real start-to-end duration, with build, install and app-reported rows to scale (story 1981)",
      top and at_s(top[0]) == (0, 92) and at_s(kids.get("build 58s", NONE)) == (0, 58)
      and at_s(kids.get("install 21s (network)", NONE)) == (58, 79)
      and at_s(kids.get(f"app reported {after[:8]} (MATCH)", NONE))[0] == 85, sorted(kids))
check("install: tags app, full and short sha, build, kind, outcome, launch, the longest wait; no bead, step or attempt",
      t.get("app") == "context-grabber" and t.get("sha") == after and t.get("sha_short") == after[:9]
      and str(t.get("build")) == count and t.get("kind") == "install" and t.get("install_kind") == "network"
      and t.get("outcome") == "confirmed" and t.get("launch") == "launched" and t.get("prs") == "7,8"
      and isinstance(t.get("max_merge_to_device_s"), str) and not {"bead", "step", "attempt"} & set(t)
      and not top[0].get("links"), t)
want_links = {"7": (hashlib.sha256(b"context-grabber-ab12").hexdigest()[:32],
                    hashlib.sha256(("3:RUN1:run").encode()).hexdigest()[:16]),
              "8": (hashlib.sha256(b"context-grabber-cd34").hexdigest()[:32],
                    hashlib.sha256(("3:RUN2:run").encode()).hexdigest()[:16])}
rows = {str(attrs(x).get("pr")): x for x in s if x["name"].startswith("#")}
check("install: a row per PR named for its wait, tagged with its merge, linked to that PR's run span (story 1981)",
      sorted(rows) == ["7", "8"] and all(re.fullmatch(rf"#{n} · merged \dm before", x["name"]) for n, x in rows.items())
      and all("merge_to_device_s" in attrs(x) and "merged_at" in attrs(x) for x in rows.values())
      and {n: [(lk["traceId"], lk["spanId"]) for lk in x.get("links", [])] for n, x in rows.items()}
      == {n: [v] for n, v in want_links.items()}, {n: (x["name"], x.get("links")) for n, x in rows.items()})
p = tool([sys.executable, SPAN, "installed"] + install_args[:3] + [f"start={S + 600000}"], main, LEAD_TIMES_DEPLOYS=ledger)
check("install: the same commit installed again is a new trace, never the first one's (story 1980)",
      spans() and all(x["traceId"] != tid for x in spans()), None)
p = tool([sys.executable, SPAN, "installed", "ipad", "ota_posted", after, f"start={S}"], main, LEAD_TIMES_DEPLOYS=ledger)
o = [x for x in spans() if not x.get("parentSpanId")]
check("offer: kind offer, its own name, no per-PR rows (story 1980)",
      len(spans()) == 1 and o and o[0]["name"] == f"offered ipad Grabber {after[:8]} · not installed"
      and attrs(o[0]).get("kind") == "offer" and attrs(o[0]).get("outcome") == "offered",
      [x["name"] for x in spans()])
p = tool([sys.executable, SPAN, "installed", "phone", "network", after, f"start={S}", "outcome=failed", "error=locked"],
         main, LEAD_TIMES_DEPLOYS=ledger)
f_ = [x for x in spans() if not x.get("parentSpanId")]
check("failed: a red trace named FAILED with its one-word error, and no PR rows (story 1980)",
      len(spans()) == 1 and f_ and f_[0]["name"] == f"FAILED phone Grabber {after[:8]} · device locked"
      and f_[0]["status"]["code"] == 2 and attrs(f_[0]).get("error.type") == "locked"
      and attrs(f_[0]).get("outcome") == "failed", [(x["name"], x["status"]) for x in spans()])
p = tool([sys.executable, SPAN, "installed", "phone", "network", after, f"start={S}", f"install_end={S}",
          f"end={S + 120000}", "outcome=unconfirmed"], main, LEAD_TIMES_DEPLOYS=ledger)
u = [x for x in spans() if not x.get("parentSpanId")]
check("unconfirmed: named UNCONFIRMED with how long the device has been silent, a 'no session yet' row",
      u and u[0]["name"].startswith(f"UNCONFIRMED phone Grabber {after[:8]} · 2 PRs")
      and u[0]["name"].endswith(" · no session 2m after install") and "no session yet" in [x["name"] for x in spans()], [x["name"] for x in spans()])
p = tool([sys.executable, SPAN, "installed", "phone", "cable", "bbbb2222"], main, LEAD_TIMES_DEPLOYS=ledger)
check("install: a commit the repo doesn't have (a test's fake one) is never sent", not Collector.bodies, len(Collector.bodies))
shutil.rmtree(fx, ignore_errors=True)

server.shutdown()
sys.exit(1 if failed else 0)
