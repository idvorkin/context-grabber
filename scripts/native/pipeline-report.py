#!/usr/bin/env python3
"""Stories 1947, 1952-1954 (beads context-grabber-vlnk, -ctcr): a no-mistakes run as spans in its bead's trace.

Usage:
  pipeline-report.py [--wait] [branch]       the branch's latest run in this repo (the current branch by default)
  pipeline-report.py --run <run id>          one run, any repo (a backfill)
  pipeline-report.py --all [--days N]        every ended run the daemon holds, every repo (a backfill; N limits it)

A run is sent once it has ended: the run (named for its PR, "#1779 <title>"), each step, each round ("review round 2
(fix 3 findings, then 5 open)"), each agent turn ("codex test → failed (exit), fell back to claude"), inside a turn each
tool call ("exec: git diff, rg") and the model's time between them, from the agent's transcript (agent_turns.py), the
part of a step before its first turn ("test: just test (52 checks)"), each parked spell ("parked: review gate, 4
findings (1 error, 3 warning) → fix 2, by agent"), the CI step ("ci: waiting for the merge (no CI)") and the merge. With
--wait it first waits, at most SPAN_REPORT_WAIT seconds (3600), polling every SPAN_REPORT_POLL (30), for the run to end;
`just pre-merge` starts it so, in the background, so every merge reports.

The trace is the bead's (span.py's bead rules, story 1948, in the run's own repo), else "<repo>:<branch>". Spans hang
under the bead's top span, sent once per bead. Span ids come from the run and the span's place in it, and a run is
reported once (SPAN_STATE_DIR keeps reported2-<run>): a second report sends nothing twice, and a failed send is tried
again by the next. Tags as Larry's viewer searches them: bead, pr, branch, step, round, attempt, active_ms, parked_ms,
model, input_tokens, output_tokens. Reads NO_MISTAKES_STATE read only and PR titles through `gh pr list` (SPAN_GH).
Sends names and numbers only: never the intent, findings' text, prompts, diffs or command lines. Prints nothing (but
--all's counts), always exits 0.
"""

import fcntl
import hashlib
import json
import os
import re
import socket
import subprocess
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import agent_turns  # noqa: E402
import span  # noqa: E402

ENDED = ("completed", "failed", "cancelled")
VERSION = "2"
RUN_COLS = "id, branch, status, created_at, parked_ms, intent, pr_url, pr_state, worktree_dir, repo_id"
WHO = {"interactive": "agent", "auto_yes": "auto-yes", "auto_fix": "auto-fix"}


def sid(*parts):
    return hashlib.sha256((VERSION + ":" + ":".join(str(p) for p in parts)).encode()).hexdigest()[:16]


def ns(seconds):
    return int(round(seconds * 1_000_000_000))


def state_dir():
    d = os.environ.get("SPAN_STATE_DIR") or os.path.expanduser("~/tmp/agent/spans")
    os.makedirs(d, exist_ok=True)
    return d


_titles = {}


def pr_titles(upstream, pr=None):
    """{number: title} for the repo's PRs, through gh, kept an hour in SPAN_STATE_DIR. Bead context-grabber-v9id: a PR
    missing from a cache it is newer than refetches it, once per process, and a failed gh is not asked again."""
    m = re.search(r"github\.com[:/]([^/]+/[^/.]+)", upstream or "")
    if not m:
        return {}
    repo = m.group(1)
    if repo in _titles and (pr is None or pr in _titles[repo][0] or _titles[repo][1]):
        return _titles[repo][0]
    path = os.path.join(state_dir(), "pr-titles-" + repo.replace("/", "_") + ".json")
    known = _titles.get(repo, ({}, True))[0]
    if repo not in _titles:
        try:
            if time.time() - os.stat(path).st_mtime < 3600:
                with open(path) as f:
                    known = {int(k): v for k, v in json.load(f).items()}
                if pr is None or pr in known:
                    _titles[repo] = (known, False)
                    return known
        except (OSError, ValueError):
            pass
    try:
        out = subprocess.run([os.environ.get("SPAN_GH", "gh"), "pr", "list", "-R", repo, "--state", "all",
                              "--limit", "3000", "--json", "number,title"], capture_output=True, text=True, timeout=60)
        titles = {int(p["number"]): p["title"] for p in json.loads(out.stdout or "[]")}
    except (OSError, ValueError, subprocess.SubprocessError, KeyError, TypeError):
        titles = None
    if not titles:
        _titles[repo] = (known, True)  # failed or empty: not asked again this process
        return _titles[repo][0]
    _titles[repo] = (titles, True)  # fresh this process: a PR still missing is not refetched
    try:
        with open(path, "w") as f:
            json.dump(titles, f)
    except OSError:
        pass
    return titles


class Run:
    def __init__(self, row, repo):
        (self.id, self.branch, self.status, self.created, self.parked_ms, self.intent, pr_url, self.pr_state,
         self.worktree, self.repo_id) = row
        self.repo_path, upstream = repo
        self.repo = os.path.basename(self.repo_path.rstrip("/"))
        m = re.search(r"/pull/(\d+)", pr_url or "")
        self.pr = int(m.group(1)) if m else None
        self.title = pr_titles(upstream, self.pr).get(self.pr) if self.pr else None
        self.key = span.bead_for(self.branch, self.intent, self.repo_path) or f"{self.repo}:{self.branch}"
        self.root = span.root_id(self.key)
        self.spans = []

    def name(self):
        if self.pr:
            return f"#{self.pr} {self.title}" if self.title else f"#{self.pr} {self.branch}"
        return f"{self.branch} (no PR)"

    def add(self, name, span_id, parent, start, end, tags, error=False):
        tags = dict(tags, bead=self.key, branch=self.branch, pr=self.pr, run=self.id, attempt=1, repo=self.repo,
                    host=socket.gethostname().split(".")[0])
        s = {"traceId": span.trace_id(self.key), "spanId": span_id, "name": name, "kind": 1,
             "startTimeUnixNano": str(ns(start)), "endTimeUnixNano": str(ns(max(end, start))),
             "attributes": [{"key": k, "value": span.value(v)} for k, v in tags.items() if v is not None],
             "status": {"code": 2 if error else 1}}
        if parent:
            s["parentSpanId"] = parent
        self.spans.append(s)
        return span_id


def findings(raw):
    try:
        f = (json.loads(raw) or {}).get("findings") if raw else None
    except (ValueError, AttributeError):
        f = None
    return [x for x in f if isinstance(x, dict)] if isinstance(f, list) else []


def severities(fs):
    counts = {}
    for f in fs:
        sev = f.get("severity") or "unrated"
        counts[sev] = counts.get(sev, 0) + 1
    return ", ".join(f"{n} {s}" for s, n in sorted(counts.items()))


def selected(raw):
    try:
        v = json.loads(raw) if raw else []
    except ValueError:
        v = []
    return v if isinstance(v, list) else []


def log_text(log_path):
    try:
        with open(log_path, errors="ignore") as f:
            return f.read()
    except (OSError, TypeError):
        return ""


def command_name(step, log):
    if step != "test":
        return f"{step}: command"
    m = re.search(r"^running tests: (.+)$", log, re.M)
    cmd = m.group(1).strip() if m else ""
    cmd = cmd if re.fullmatch(r"[\w .:/-]{1,40}", cmd) else "the test command"
    bad = len(re.findall(r"^── FAIL", log, re.M))
    n = len(re.findall(r"^── ok ", log, re.M)) + bad
    if not n:
        return f"test: {cmd}"
    return f"test: {cmd} ({n} checks" + (f", {bad} failed)" if bad else ")")


def ci_name(log, merged):
    if "no_ci: true" in log or "declares no CI" in log:
        what = "the merge (no CI)" if merged else "the merge (no CI), not merged"
    else:
        what = "checks and the merge"
    errors = len(re.findall(r"could not check", log))
    return f"ci: waiting for {what}" + (f", {errors} gh read errors" if errors else "")


def turn_children(run, parent, agent, t0, t1, n):
    """A turn's tool calls and the model's time between them, from its transcript (story 1952)."""
    cursor, k = t0, 0
    for a, b, lab in agent_turns.turn_events(agent, run.worktree, t0, t1)[:400]:
        if a - cursor >= 1:
            run.add("model" if a - cursor < 300 else "model, no activity", sid(run.id, "turn", n, k), parent,
                    cursor, a, {"step": "model"})
            k += 1
        run.add(lab, sid(run.id, "turn", n, k), parent, a, b, {"step": "tool"})
        k += 1
        cursor = max(cursor, b)
    if k and t1 - cursor >= 1:
        run.add("model" if t1 - cursor < 300 else "model, no activity", sid(run.id, "turn", n, k), parent,
                cursor, t1, {"step": "model"})


def round_label(step, rn, trigger, fs, prev_fix):
    label = f"{step} round {rn}"
    if trigger in ("auto_fix", "fix_review") and prev_fix:
        return label + f" (fix {prev_fix} findings, then {len(fs)} open)"
    if trigger == "retry":
        return label + f" (retry, {len(fs)} findings)"
    return label + (f" ({len(fs)} findings)" if fs else "")


def build(run):
    steps = span.query("select id, step_name, status, exit_code, duration_ms, started_at, completed_at, log_path"
                       " from step_results where run_id = ? order by step_order", (run.id,))
    run_sid = sid(run.id, "run")
    last, n_turn = run.created, 0
    for step_id, step, st, code, dur, s0, s1, log_path in steps:
        if not s0 or not s1:
            continue  # pending, skipped or never finished: nothing ran to time
        log = log_text(log_path)
        turns = span.query("select round, purpose, agent, model, started_at, completed_at, exit_status,"
                           " failure_category, fallback_reason, input_tokens, output_tokens, tool_calls,"
                           " finding_count from agent_invocations where run_id = ? and step_name = ?"
                           " order by started_at", (run.id, step))
        rounds = span.query("select round, trigger_type, duration_ms, created_at, findings_json,"
                            " selected_finding_ids, selection_source, response_origin from step_rounds"
                            " where step_result_id = ? order by round", (step_id,))
        # A step rerun from its start (after a rebase, say) has its start reset; its earlier rounds and turns keep theirs.
        if turns:
            s0 = min(s0, turns[0][4])
        if rounds and rounds[0][2] and rounds[0][3]:
            s0 = min(s0, rounds[0][3] - rounds[0][2] / 1000)
        last = max(last, s1)
        failed = st == "failed" or bool(code)
        if step == "ci":
            sname = ci_name(log, run.pr_state == "merged")
        else:
            sname = f"{step}: {len(rounds)} rounds" if len(rounds) > 1 else step
        step_sid = run.add(sname + (" → failed" if failed else ""), sid(run.id, step), run_sid, s0, s1,
                           {"step": step, "status": st, "exit_code": code, "active_ms": dur}, error=failed)
        first = {}
        for t in turns:
            first.setdefault(t[0], t[4])
        if turns and turns[0][4] - s0 >= 5:
            run.add(command_name(step, log), sid(run.id, step, "command"), step_sid, s0, turns[0][4],
                    {"step": step, "round": turns[0][0]})
        detailed = len(rounds) > 1 or bool(turns)
        if not turns and rounds and rounds[0][3] and rounds[0][3] - s0 >= 5 and len(rounds) == 1:
            what = "watching the PR: checks, then the merge" if step == "ci" else "command"
            run.add(f"{step}: {what}", sid(run.id, step, "command"), step_sid, s0, rounds[0][3], {"step": step})
        prev_end, prev_fix = s0, 0
        for i, (rn, trigger, rdur, rend, fj, sel, source, origin) in enumerate(rounds):
            fs, fix = findings(fj), selected(sel)
            rstart = first.get(rn) or (rend - rdur / 1000 if rdur and rend else prev_end)
            if detailed:
                run.add(round_label(step, rn, trigger, fs, prev_fix), sid(run.id, step, "round", rn), step_sid,
                        rstart, rend, {"step": step, "round": rn, "trigger": trigger, "active_ms": rdur,
                                       "findings_count": len(fs)})
            nxt = s1
            if i + 1 < len(rounds):
                nr = rounds[i + 1]
                nxt = None if nr[1] == "initial" else (first.get(nr[0]) or (nr[3] - nr[2] / 1000 if nr[2] else None))
            if nxt and rend and nxt - rend >= 1:
                answer = f"fix {len(fix)}" if fix else ("declined, went on" if source == "user_declined" else "went on")
                who = WHO.get(origin)
                head = f"parked: {step} gate" + (f", {len(fs)} findings ({severities(fs)})" if fs else "")
                ids = ",".join(str(f.get("id")) for f in fs)[:300]
                run.add(f"{head} → {answer}" + (f", by {who}" if who else ""), sid(run.id, step, "parked", rn),
                        step_sid, rend, nxt,
                        {"step": "parked", "gate": step, "round": rn, "parked_ms": int((nxt - rend) * 1000),
                         "finding_ids": ids or None, "answered_by": origin, "selection": source})
            prev_end, prev_fix = rend or prev_end, len(fix)
        for j, (rn, purpose, agent, model, t0, t1, ex, cat, fb, tin, tout, tools, fcount) in enumerate(turns):
            nxt = turns[j + 1] if j + 1 < len(turns) else None
            prev = turns[j - 1] if j else None
            fell = ex != "ok" and nxt is not None and nxt[0] == rn and nxt[1] == purpose and nxt[2] != agent
            fallback = (prev is not None and prev[6] != "ok" and prev[0] == rn and prev[1] == purpose
                        and prev[2] != agent)
            name = f"{agent} {purpose}"
            if fell:
                name += f" → failed ({cat or ex}), fell back to {nxt[2]}"
            elif ex != "ok":
                name += f" → {ex}" + (f" ({cat})" if cat else "")
            elif fcount is not None:
                name += f" → {fcount} findings"
            if fallback:
                name += f" (fallback from {prev[2]})"
            parent = sid(run.id, step, "round", rn) if detailed and any(r[0] == rn for r in rounds) else step_sid
            turn_sid = run.add(name, sid(run.id, step, "agent", j), parent, t0, t1,
                               {"step": step, "round": rn, "purpose": purpose, "agent": agent, "model": model,
                                "exit": ex, "fallback": "yes" if (fallback or fb) else None,
                                "input_tokens": tin, "output_tokens": tout,
                                "tool_calls": tools, "findings_out": fcount, "active_ms": int((t1 - t0) * 1000)},
                               error=ex != "ok")
            turn_children(run, turn_sid, agent, t0, t1, n_turn)
            n_turn += 1
        if step == "ci" and run.pr_state == "merged":
            run.add(f"merged #{run.pr}" if run.pr else "merged", sid(run.id, "merge"), run_sid, s1, s1,
                    {"step": "merge"})
    run.add(run.name() + ("" if run.status == "completed" else f" [{run.status}]"), run_sid, run.root,
            run.created, last, {"step": "pipeline run", "status": run.status, "parked_ms": run.parked_ms},
            error=run.status != "completed")
    run.spans.insert(0, run.spans.pop())
    return last


def send(spans):
    address = span.collector()
    if not address:
        return False
    body = {"resourceSpans": [{
        "resource": {"attributes": [{"key": "service.name", "value": span.value("pipeline")}]},
        "scopeSpans": [{"scope": {"name": "pipeline-report", "version": VERSION}, "spans": spans}],
    }]}
    try:
        req = urllib.request.Request(address, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json"}, method="POST")
        urllib.request.urlopen(req, timeout=float(os.environ.get("SPAN_REPORT_TIMEOUT", "20"))).read()
        return True
    except Exception:  # noqa: BLE001 - unsent, a later report tries again
        return False


def report_run(row):
    """Sends one ended run unless it was sent before. True when sent."""
    if row[2] not in ENDED:
        return False
    done = os.path.join(state_dir(), f"reported{VERSION}-{row[0]}")
    if os.path.exists(done):
        return False
    repo = span.query("select working_path, upstream_url from repos where id = ?", (row[9],))
    if not repo:
        return False
    run = Run(row, repo[0])
    last = build(run)
    root_done = os.path.join(state_dir(), f"root{VERSION}-" + re.sub(r"[^A-Za-z0-9._-]", "_", run.key))
    if not os.path.exists(root_done):
        first = span.query("select min(created_at) from runs where repo_id = ? and branch = ?",
                           (run.repo_id, run.branch))
        start = first[0][0] if first and first[0][0] else run.created
        run.add(f"{run.key}: {run.name()}", run.root, None, start, last, {"step": "bead"})
    if not send(run.spans):
        return False
    for path in (done, root_done):
        with open(path, "w") as f:
            f.write(run.id)
    return True


def report_branch(branch, wait):
    main = span.main_checkout(os.getcwd()) or span.main_checkout(HERE)
    rid = span.repo_id(main)[0] if main else None
    if not rid:
        return
    lock = open(os.path.join(state_dir(), "report-" + re.sub(r"[^A-Za-z0-9._-]", "_", branch) + ".lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return  # a report for this branch is already waiting
    limit = float(os.environ.get("SPAN_REPORT_WAIT", "3600"))
    poll = float(os.environ.get("SPAN_REPORT_POLL", "30"))
    began = time.monotonic()
    while True:
        rows = span.query(f"select {RUN_COLS} from runs where repo_id = ? and branch = ?"
                          " order by created_at desc limit 1", (rid, branch))
        if not rows:
            return
        if rows[0][2] in ENDED:
            report_run(rows[0])
            return
        if not wait or time.monotonic() - began >= limit:
            return  # a run not yet ended is not reported: a later report sends it once it ends
        time.sleep(poll)


def report_all(days):
    since = time.time() - days * 86400 if days else 0
    counts = {}
    for row in span.query(f"select {RUN_COLS} from runs where created_at >= ? order by created_at", (since,)):
        repo = span.query("select working_path from repos where id = ?", (row[9],))
        name = os.path.basename(repo[0][0]) if repo else "?"
        try:
            sent = report_run(row)
        except Exception:  # noqa: BLE001 - one bad run never stops the backfill
            if os.environ.get("SPAN_REPORT_DEBUG"):
                raise
            sent = False
        c = counts.setdefault(name, [0, 0])
        c[0] += 1
        c[1] += sent
    for name, (n, sent) in sorted(counts.items()):
        print(f"{name}\t{n} runs\t{sent} sent now")


def main(argv):
    wait, run_id, branch, every, days = False, None, None, False, 0.0
    it = iter(argv)
    for a in it:
        if a == "--wait":
            wait = True
        elif a == "--run":
            run_id = next(it, None)
        elif a == "--all":
            every = True
        elif a == "--days":
            days = float(next(it, "0") or 0)
        else:
            branch = a
    try:
        if every:
            report_all(days)
        elif run_id:
            rows = span.query(f"select {RUN_COLS} from runs where id = ?", (run_id,))
            if rows:
                report_run(rows[0])
        else:
            branch = branch or span.git(os.getcwd(), "branch", "--show-current")
            if branch:
                report_branch(branch, wait)
    except Exception:  # noqa: BLE001 - a report's trouble is never the merge's
        if os.environ.get("SPAN_REPORT_DEBUG"):
            raise


if __name__ == "__main__":
    main(sys.argv[1:])
