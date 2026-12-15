#!/usr/bin/env python3
"""Stories 1947, 1952-1954, 1958-1963, 1978 (beads context-grabber-vlnk, -ctcr, -19i4, -r7pk): a no-mistakes run
as spans in its bead's trace.

Usage:
  pipeline-report.py [--wait] [--week] [branch]
                                             the branch's latest run in this repo (the current branch by default);
                                             --week then publishes the week page (the main checkout's pipeline-week.py)
  pipeline-report.py --run <run id>          one run, any repo (a backfill)
  pipeline-report.py --all [--days N]        every ended run the daemon holds, every repo (a backfill; N limits it)
  pipeline-report.py --sweep                 every ended run of the last SPAN_SWEEP_DAYS (2) days not yet sent

After the branch's run (with or without --wait), a report sweeps: every run that ended in the last two days, every
repo, not yet sent, oldest first (bead context-grabber-r7pk: after-merge reports were stopped with their pool slot, and a
report looked only at its own branch, so five merged PRs were never sent). With --wait it leaves the branch's
checkout and its process group first, so returning the pool slot can't stop it. Each run is claimed under a lock, so
two reports at once send it once. The bead's top span goes with the newest run of its branch, under the bead's lock,
so it ends where that run ends whatever order the runs are sent in. Every step goes to SPAN_REPORT_LOG (SPAN_STATE_DIR/report.log): the start (pid,
group, folder, branch), each status the wait sees, what each run's report did and why, a failed send's error, and a
stop by signal.

A run is sent once it has ended. Every span is in the service of its kind, so Jaeger colours work, waiting and sleep
apart (story 1958): `pipeline` the PR, run, steps and rounds; `codex` / `claude` an agent call and its model calls and
commands; `check` a step's command ("just test: 87 checks"); `wait` a gate and the wait for the merge; `idle` a stretch
with no agent output, the Mac asleep (from `pmset -g log`, PMSET_LOG for a file) or the agent silent. The run span's
name is its verdict: "#1779 say the card stack drill aloud · 3h34 = 31m work + 1h36 merge wait + 58m idle + 29m gates".
Inside an agent call, one `chat <model> #n` span per model call with its tokens, and one `execute_tool <tool>: <word>`
per command with its exit code (story 1959), from the agent's transcript (agent_turns.py). A call that failed and fell
back is not an error; a step or run that failed is. `active_ms` is the gate's figure, `idle_ms` the rest.

The trace is the bead's (span.py's bead rules, story 1948, in the run's own repo), else "<repo>:<branch>". Span ids
come from the run and the span's place in it (span.report_sid), and a run is reported once (SPAN_STATE_DIR keeps
reported3-<run>); a run the first, unversioned report sent (reported-<run>) is skipped. Tags: the short ones the
bookmarks use (kind, step, round, bead, pr, branch, repo) and the OTel cicd.* and gen_ai.* names beside them. Reads
NO_MISTAKES_STATE read only and PR titles through `gh pr list` (SPAN_GH). Sends names and numbers only: never the
intent, findings' text, prompts, diffs or command lines. Prints nothing (but --all's counts), always exits 0.
The log holds run ids, branches and errors, never more.
"""

import bisect
import datetime
import fcntl
import json
import os
import re
import signal
import socket
import subprocess
import sys
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import agent_turns  # noqa: E402
import span  # noqa: E402

ENDED = ("completed", "failed", "cancelled")
VERSION = span.REPORT_VERSION
RUN_COLS = "id, branch, status, created_at, parked_ms, intent, pr_url, pr_state, worktree_dir, repo_id"
WHO = {"interactive": "agent", "auto_yes": "auto-yes", "auto_fix": "auto-fix"}
PROVIDER = {"codex": "openai", "claude": "anthropic"}
TASK_TYPE = {"test": "test", "lint": "test", "push": "deploy"}
RESULT = {"completed": "success", "failed": "failure", "cancelled": "cancellation"}
SILENT = 60  # a stretch with no agent output this long or longer is idle, never a model call


def sid(*parts):
    return span.report_sid(*parts)


def state_dir():
    d = os.environ.get("SPAN_STATE_DIR") or os.path.expanduser("~/tmp/agent/spans")
    os.makedirs(d, exist_ok=True)
    return d


def log_path():
    return os.environ.get("SPAN_REPORT_LOG") or os.path.join(state_dir(), "report.log")


def log(msg):
    """One line in the report log; a log that can't be written never stops a report."""
    try:
        with open(log_path(), "a") as f:
            f.write(f"{datetime.datetime.now().astimezone().isoformat(timespec='seconds')} [{os.getpid()}] {msg}\n")
    except OSError:
        pass


def dur(seconds):
    """3h34, 46m, 12s."""
    seconds = max(0, int(round(seconds)))
    if seconds >= 3600:
        return f"{seconds // 3600}h{seconds % 3600 // 60:02d}"
    if seconds >= 60:
        return f"{seconds // 60}m"
    return f"{seconds}s"


_sleeps = None


def sleeps():
    """The Mac's sleeps from `pmset -g log` (or PMSET_LOG): [(start, end, lid closed)], sorted."""
    global _sleeps
    if _sleeps is not None:
        return _sleeps
    try:
        if os.environ.get("PMSET_LOG"):
            with open(os.environ["PMSET_LOG"], errors="ignore") as f:
                text = f.read()
        else:
            text = subprocess.run(["pmset", "-g", "log"], capture_output=True, text=True, timeout=60).stdout
    except (OSError, subprocess.SubprocessError):
        text = ""
    out, began, lid = [], None, False
    # The type column is exact ("Wake Requests" is not a wake); a DarkWake (a maintenance blink with the lid shut) is
    # still asleep: a sleep ends at the next full Wake.
    line_re = re.compile(r"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d [+-]\d{4}) (Sleep|Wake|DarkWake)\s*\t")
    for line in text.splitlines():
        m = line_re.match(line)
        if not m:
            continue
        t = datetime.datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S %z").timestamp()
        if m.group(2) == "Sleep" and "Entering Sleep" in line:
            if began is None:
                began, lid = t, "Clamshell" in line
        elif m.group(2) == "Wake" and began is not None:
            out.append((began, t, lid))
            began = None
    _sleeps = sorted(out)
    return _sleeps


def asleep(a, b):
    """The parts of [a, b] the Mac slept: [(start, end, lid closed)]."""
    sl = sleeps()
    i = max(0, bisect.bisect_left(sl, (a, a, False)) - 1)
    out = []
    for s0, s1, lid in sl[i:]:
        if s0 >= b:
            break
        if s1 > a:
            out.append((max(a, s0), min(b, s1), lid))
    return out


def short_title(title):
    t = re.sub(r"^\w+(\([^)]*\))?!?:\s*", "", title or "")
    return re.sub(r"\s*\((story|stories) [^)]*\)\s*$", "", t).strip() or (title or "")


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


def merge_sha(upstream, pr):
    """The PR's merge commit (40 hex) through gh, or None."""
    m = re.search(r"github\.com[:/]([^/]+/[^/.]+)", upstream or "")
    if not m or not pr:
        return None
    try:
        out = subprocess.run([os.environ.get("SPAN_GH", "gh"), "pr", "view", str(pr), "-R", m.group(1), "--json",
                              "mergeCommit", "--jq", ".mergeCommit.oid"], capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        return None
    sha = (out.stdout or "").strip()
    return sha if re.fullmatch(r"[0-9a-f]{40}", sha) else None


def installs_link(pr):
    """The trace viewer's search for a PR's installs (story 1981), a tag value Jaeger shows as a link."""
    tags = urllib.parse.quote(json.dumps({"pr": str(pr), "kind": "install"}, separators=(",", ":")))
    return f"{span.VIEWER}/search?service=device&lookback=7d&tags={tags}"


class Run:
    def __init__(self, row, repo):
        (self.id, self.branch, self.status, self.created, self.parked_ms, self.intent, self.pr_url, self.pr_state,
         self.worktree, self.repo_id) = row
        self.repo_path, upstream = repo
        self.upstream = upstream
        self.repo = os.path.basename(self.repo_path.rstrip("/"))
        m = re.search(r"/pull/(\d+)", self.pr_url or "")
        self.pr = int(m.group(1)) if m else None
        self.title = pr_titles(upstream, self.pr).get(self.pr) if self.pr else None
        self.key = span.bead_for(self.branch, self.intent, self.repo_path) or f"{self.repo}:{self.branch}"
        self.root = span.root_id(self.key)
        self.spans = {}
        self.passed = set()
        self.host = socket.gethostname().split(".")[0]

    def name(self):
        if self.pr:
            return f"#{self.pr} {short_title(self.title)}" if self.title else f"#{self.pr} {self.branch}"
        return f"{self.branch} (no PR)"

    def add(self, service, name, span_id, parent, start, end, tags, error=False, links=None, passed=False):
        tags = dict(tags, bead=self.key, branch=self.branch, pr=self.pr, run=self.id, attempt=1, repo=self.repo,
                    host=self.host, **{"cicd.worker.name": self.host, "vcs.ref.head.name": self.branch})
        end = max(end, start + 0.001)  # never ending before it starts; a moment lasts a millisecond
        s = {"traceId": span.trace_id(self.key), "spanId": span_id, "name": name, "kind": 1,
             "startTimeUnixNano": str(int(round(start * 1e9))), "endTimeUnixNano": str(int(round(end * 1e9))),
             "attributes": [{"key": k, "value": span.value(v)} for k, v in tags.items() if v is not None],
             "status": {"code": 2 if error else 0}}
        if error:
            s["status"]["message"] = str(tags.get("error.type") or "failed")
        if parent:
            s["parentSpanId"] = parent
        if links:
            s["links"] = links
        self.spans.setdefault(service, []).append(s)
        if passed:
            self.passed.add(span_id)
        return span_id

    def total(self, service, kinds=None, skip_step=None):
        """Seconds of this service's spans (of these kinds, not in skip_step), merged so overlaps count once."""
        iv = []
        for s in self.spans.get(service, []):
            a = {x["key"]: next(iter(x["value"].values())) for x in s["attributes"]}
            if (kinds and a.get("kind") not in kinds) or (skip_step and a.get("step") == skip_step):
                continue
            iv.append((int(s["startTimeUnixNano"]) / 1e9, int(s["endTimeUnixNano"]) / 1e9))
        tot, cur = 0.0, None
        for a, b in sorted(iv):
            if cur is None or a > cur[1]:
                if cur:
                    tot += cur[1] - cur[0]
                cur = [a, b]
            else:
                cur[1] = max(cur[1], b)
        return tot + (cur[1] - cur[0] if cur else 0)


def findings(raw):
    try:
        f = (json.loads(raw) or {}).get("findings") if raw else None
    except (ValueError, AttributeError):
        f = None
    return [x for x in f if isinstance(x, dict)] if isinstance(f, list) else []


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
    bad = len(re.findall(r"^── FAIL", log, re.M))
    n = len(re.findall(r"^── ok ", log, re.M)) + bad
    if not re.fullmatch(r"[\w .:/-]{1,40}", cmd):
        cmd = "just test" if n else "the test command"
    if not n:
        return cmd
    return f"{cmd}: {n} checks" + (f", {bad} failed" if bad else "")


def gate_name(fs, fix, source):
    if fix:
        return f"gate: fix {len(fix)} of {len(fs)}"
    if source == "user_declined" and fs:
        return f"gate: declined {len(fs)}, go on"
    return "gate: go on" + (f" ({len(fs)} findings)" if fs else "")


def idle_spans(run, parent, step, a, b, who, key):
    """[a, b] with no agent output: the Mac's sleeps in it (story 1961), and stretches of a minute or more around them as
    the agent silent (15 s or more between sleeps). Returns where the idle spans end, so the model call starts there."""
    cur = a
    for k, (s0, s1, lid) in enumerate(asleep(a, b)):
        if s0 - cur >= 15:  # inside a long silence, the awake stretches between sleeps are named too
            run.add("idle", f"{who} silent {dur(s0 - cur)}", sid(run.id, key, "silent", k), parent, cur, s0,
                    {"kind": "idle", "step": step, "idle.cause": "silent"})
        run.add("idle", f"Mac asleep {dur(s1 - s0)}" + (" (lid closed)" if lid else ""), sid(run.id, key, "sleep", k),
                parent, s0, s1, {"kind": "idle", "step": step, "idle.cause": "sleep", "lid_closed": lid})
        cur = s1
    if b - cur >= SILENT:
        run.add("idle", f"{who} silent {dur(b - cur)}", sid(run.id, key, "silent", "end"), parent, cur, b,
                {"kind": "idle", "step": step, "idle.cause": "silent"})
        cur = b
    return cur


def turn_children(run, parent, step, agent, t0, t1, n, model_hint=None, call_ok=False):
    """One model call, one span; one command, one span (story 1959). Long silences and sleeps are idle (story 1961)."""
    events = agent_turns.turn_events(agent, run.worktree, t0, t1)[:1500]
    if events:  # after the last output: the model writing its answer, or idle when a minute or more
        tail = max(e["end"] for e in events)
        if t1 - tail >= SILENT:
            idle_spans(run, parent, step, tail, t1, agent, f"turn:{n}:tail")
        elif t1 - tail >= 15:
            chats = [e for e in events if e["kind"] == "chat"]
            last = max([e["n"] for e in chats] or [0])
            model_hint = next((e["model"] for e in reversed(chats) if e.get("model")), model_hint)
            run.add(agent, f"chat {model_hint or agent} #{last + 1}", sid(run.id, f"turn:{n}:tail"), parent, tail, t1,
                    {"kind": "work", "step": step, "gen_ai.operation.name": "chat", "gen_ai.provider.name":
                     PROVIDER.get(agent), "gen_ai.request.model": model_hint, "turn": last + 1})
    for k, e in enumerate(events):
        key = f"turn:{n}:{k}"
        if e["kind"] == "chat":
            a, b = e["start"], e["end"]
            if b - a >= SILENT:  # the stretch before the reply is idle; the model gets what is left, at least a minute
                a = idle_spans(run, parent, step, a, b - SILENT, agent, key)
            model = e.get("model") or model_hint or agent  # story 1963: a model call always names its model
            run.add(agent, f"chat {model} #{e['n']}", sid(run.id, key), parent, a, b,
                    {"kind": "work", "step": step, "gen_ai.operation.name": "chat", "gen_ai.provider.name":
                     PROVIDER.get(agent), "gen_ai.request.model": e.get("model") or model_hint, "gen_ai.usage.input_tokens":
                     e.get("input"), "gen_ai.usage.output_tokens": e.get("output"),
                     "gen_ai.usage.cache_read.input_tokens": e.get("cache_read"),
                     "gen_ai.usage.reasoning.output_tokens": e.get("reasoning"), "turn": e["n"]}, passed=True)
        else:
            word = e.get("word")
            failed = e.get("exit") not in (None, 0)
            run.add(agent, f"execute_tool {e['tool']}" + (f": {word}" if word else "") +
                    (f" → exit {e['exit']}" if failed else ""), sid(run.id, key), parent, e["start"], e["end"],
                    {"kind": "work", "step": step, "gen_ai.operation.name": "execute_tool",
                     "gen_ai.tool.name": e["tool"], "gen_ai.tool.call.id": e.get("call_id"), "exit_code": e.get("exit"),
                     "programs": ", ".join(e.get("words") or []) or None, "error.type": "exit" if failed else None},
                    # Story 1966: a command with a result but no recorded exit (codex truncates long output) passed
                    # when its agent call succeeded; a call with no result at all stays visible.
                    error=failed,
                    passed=e.get("exit") == 0 or (e.get("exit") is None and e.get("result") and call_ok))


def fold_short(run, live_counts):
    by_id = {x["spanId"]: x for xs in run.spans.values() for x in xs}
    children = {}
    for svc, xs in run.spans.items():
        for x in xs:
            parent = x.get("parentSpanId")
            if parent in by_id:
                children.setdefault(parent, []).append((int(x["startTimeUnixNano"]), int(x["endTimeUnixNano"]), svc, x))
    drop, add, counts = set(), [], dict(live_counts)
    gap_limit = 15_000_000_000

    def flush(group, end, short_groups, retained):
        if not group:
            return
        start, _, svc, first = group[0]
        if (end - start) / 1e6 < span.SHORT_MS:
            short_groups.append((start, end, group))
            return
        words = list(dict.fromkeys("chat" if x["name"].startswith("chat ") else
                                   x["name"].split(": ")[-1].split(" → ")[0] for _, _, _, x in group))
        add.append((svc, {**first, "spanId": sid(run.id, "quick", first["spanId"]),
                          "name": f"{len(group)} quick steps: {', '.join(words[:4])}",
                          "startTimeUnixNano": str(start), "endTimeUnixNano": str(end),
                          "attributes": [a for a in first["attributes"]
                                         if a["key"] in ("bead", "branch", "pr", "run", "repo", "host",
                                                         "step", "attempt")]
                          + [{"key": "kind", "value": span.value("work")},
                             {"key": "folded", "value": span.value(len(group))}]}))
        retained.append((start, end))
        drop.update(x["spanId"] for _, _, _, x in group)

    if not os.environ.get("SPAN_KEEP_SHORT"):
        for parent, kids in children.items():
            group, short_groups, retained = [], [], []
            group_end = 0
            for start, end, svc, x in sorted(kids, key=lambda row: row[0]):
                span_id = x["spanId"]
                short = (span_id in run.passed and span_id not in children and span_id not in live_counts
                         and (end - start) / 1e6 < span.SHORT_MS)
                if group and (not short or start - group_end > gap_limit):
                    flush(group, group_end, short_groups, retained)
                    group = []
                if short:
                    group_end = max(group_end, end) if group else end
                    group.append((start, end, svc, x))
                else:
                    retained.append((start, end))
            flush(group, group_end, short_groups, retained)

            covered = int(by_id[parent]["startTimeUnixNano"])
            parent_end = int(by_id[parent]["endTimeUnixNano"])
            gaps = []
            for start, end in (*retained, (parent_end, parent_end)):
                start = min(start, parent_end)
                if start - covered > gap_limit:
                    gaps.append((covered, start))
                covered = max(covered, end)
            for start, end, rows in short_groups:
                if any(start < right and end > left for left, right in gaps):
                    continue
                counts[parent] = counts.get(parent, 0) + len(rows)
                drop.update(x["spanId"] for _, _, _, x in rows)
    for svc in run.spans:
        run.spans[svc] = [x for x in run.spans[svc] if x["spanId"] not in drop]
    for svc, x in add:
        run.spans[svc].append(x)
    for span_id, n in counts.items():
        if n:
            by_id[span_id]["attributes"].append({"key": "short_children", "value": span.value(n)})


def build(run):
    steps = span.query("select id, step_name, status, exit_code, duration_ms, started_at, completed_at, log_path"
                       " from step_results where run_id = ? order by step_order", (run.id,))
    run_sid = sid(run.id, "run")
    last, n_turn, merge_wait = run.created, 0, 0.0
    for step_id, step, st, code, dur_ms, s0, s1, log_path in steps:
        if not s0 or not s1:
            continue  # pending, skipped or never finished: nothing ran to time
        log = log_text(log_path)
        turns = span.query("select round, purpose, agent, model, started_at, completed_at, exit_status,"
                           " failure_category, fallback_reason, input_tokens, output_tokens, tool_calls,"
                           " finding_count, duration_ms, session_key from agent_invocations"
                           " where run_id = ? and step_name = ? order by started_at", (run.id, step))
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
        task = {"kind": "step", "step": step, "status": st, "exit_code": code, "active_ms": dur_ms,
                "cicd.pipeline.task.name": step, "cicd.pipeline.task.type": TASK_TYPE.get(step),
                "cicd.pipeline.task.run.result": "failure" if failed else "success"}
        if step == "ci":  # no CI here: the step is the wait for someone to merge
            gate_s = sum(max(0, s1 - r[3]) for r in rounds[-1:] if r[3])
            merge_wait = s1 - s0
            what = "merge wait" if run.pr_state == "merged" else "PR open, not merged"
            step_sid = run.add("wait", f"{what} {dur(s1 - s0)}" + (f" ({dur(gate_s)} at gate)" if gate_s >= 60 else ""),
                               sid(run.id, step), run_sid, s0, s1,
                               dict(task, kind="merge-wait", **{"wait.for": "merge", "wait.reason": "no CI; the PR"
                                                                " waits for someone to merge it"}))
        else:
            sname = f"{step}: {len(rounds)} rounds" if len(rounds) > 1 else step
            step_sid = run.add("pipeline", sname + (" → failed" if failed else ""), sid(run.id, step), run_sid, s0, s1,
                               task, error=failed, passed=st == "completed" and code == 0)
        first = {}
        for t in turns:
            first.setdefault(t[0], t[4])
        command_sid = sid(run.id, step, "command")
        checked = (bool(re.search(r"^(── (ok |FAIL)|running tests: )", log, re.M))
                   or span.short_count(command_sid) is not None)
        command_end = None
        if turns:
            if checked or turns[0][4] - s0 >= 5:
                command_end = turns[0][4]
        elif rounds:
            rend = rounds[0][3]
            if rend and (checked or (len(rounds) == 1 and rend - s0 >= 5)):
                command_end = rend
        elif step == "test" or checked:
            command_end = s1
        if command_end is not None:
            if step == "ci" and not turns:
                run.add("wait", "no CI, waiting for merge", command_sid, step_sid, s0, command_end,
                        {"kind": "merge-wait", "step": step, "wait.for": "merge"})
            else:
                run.add("check", command_name(step, log), command_sid, step_sid, s0, command_end,
                        {"kind": "check", "step": step, "round": turns[0][0] if turns else None,
                         "cicd.pipeline.task.type": TASK_TYPE.get(step)})
        detailed = len(rounds) > 1 or bool(turns)
        prev_end, prev_fix = s0, 0
        for i, (rn, trigger, rdur, rend, fj, sel, source, origin) in enumerate(rounds):
            fs, fix = findings(fj), selected(sel)
            rstart = first.get(rn) or (rend - rdur / 1000 if rdur and rend else prev_end)
            if detailed:
                label = f"round {rn}" + (f": fix {prev_fix}, {len(fs)} open" if prev_fix and trigger != "initial"
                                         else (f": {len(fs)} findings" if fs else ""))
                run.add("pipeline", label, sid(run.id, step, "round", rn), step_sid, rstart, rend,
                        {"kind": "round", "step": step, "round": rn, "trigger": trigger, "active_ms": rdur,
                         "findings_count": len(fs)})
            nxt = s1
            if i + 1 < len(rounds):
                nr = rounds[i + 1]
                nxt = None if nr[1] == "initial" else (first.get(nr[0]) or (nr[3] - nr[2] / 1000 if nr[2] else None))
            if nxt and rend and nxt - rend >= 1:
                who = WHO.get(origin)
                sev = {}
                for f in fs:
                    sev[f.get("severity") or "unrated"] = sev.get(f.get("severity") or "unrated", 0) + 1
                run.add("wait", gate_name(fs, fix, source) + (f" ({who})" if who else ""),
                        sid(run.id, step, "parked", rn), step_sid, rend, nxt,
                        {"kind": "gate", "step": step, "gate": step, "round": rn, "parked_ms": int((nxt - rend) * 1000),
                         "finding_ids": ",".join(str(f.get("id")) for f in fs)[:300] or None,
                         "severities": ", ".join(f"{n} {s}" for s, n in sorted(sev.items())) or None,
                         "wait.for": "decision", "wait.reason": f"{step} gate", "wait.answered_by": origin,
                         "selection": source})
            prev_end, prev_fix = rend or prev_end, len(fix)
        for j, (rn, purpose, agent, model, t0, t1, ex, cat, fb, tin, tout, tools, fcount, active_ms,
                session) in enumerate(turns):
            nxt = turns[j + 1] if j + 1 < len(turns) else None
            prev = turns[j - 1] if j else None
            fell = ex != "ok" and nxt is not None and nxt[0] == rn and nxt[1] == purpose and nxt[2] != agent
            fallback = (prev is not None and prev[6] != "ok" and prev[0] == rn and prev[1] == purpose
                        and prev[2] != agent)
            if fell:
                name = f"{agent} failed {dur(t1 - t0)} → {nxt[2]}"
            elif ex != "ok":
                name = f"{agent} {purpose} → {ex}" + (f" ({cat})" if cat else "")
            else:
                name = f"{agent} {purpose}" + (f": {fcount} findings" if fcount is not None else "")
            parent = sid(run.id, step, "round", rn) if detailed and any(r[0] == rn for r in rounds) else step_sid
            active = active_ms if active_ms is not None else int((t1 - t0) * 1000)
            turn_sid = run.add(agent, name, sid(run.id, step, "agent", j), parent, t0, t1,
                               {"kind": "agent", "step": step, "round": rn, "purpose": purpose, "agent": agent,
                                "model": model, "exit": ex, "fallback": "yes" if (fallback or fell or fb) else None,
                                "fallback_reason": "quota" if fb else (cat if fell else None),
                                "input_tokens": tin, "output_tokens": tout, "tool_calls": tools,
                                "findings_out": fcount, "active_ms": active,
                                "idle_ms": max(0, int((t1 - t0) * 1000) - active),
                                "gen_ai.operation.name": "invoke_agent", "gen_ai.agent.name": agent,
                                "gen_ai.provider.name": PROVIDER.get(agent), "gen_ai.request.model": model,
                                "gen_ai.usage.input_tokens": tin, "gen_ai.usage.output_tokens": tout,
                                "gen_ai.conversation.id": session, "error.type": None if ex == "ok" else (cat or ex)},
                               error=ex != "ok" and not fell, passed=ex == "ok")  # a call covered by its fallback is not an error
            turn_children(run, turn_sid, step, agent, t0, t1, n_turn, model, call_ok=ex == "ok")
            n_turn += 1
        if step == "ci" and run.pr_state == "merged":
            merged = merge_sha(run.upstream, run.pr)
            run.add("pipeline", f"merged #{run.pr}" if run.pr else "merged", sid(run.id, "merge"), run_sid, s1, s1,
                    {"kind": "merge", "step": "merge", "sha": merged, "sha_short": merged[:9] if merged else None,
                     "installs": installs_link(run.pr) if run.pr else None})
    total = last - run.created
    idle = run.total("idle")
    gates = run.total("wait", kinds=("gate",), skip_step="ci")  # CI's gate is inside the merge wait
    work = max(0.0, total - idle - gates - merge_wait)
    verdict = (f"{dur(total)} = {dur(work)} work" + (f" + {dur(merge_wait)} merge wait" if merge_wait >= 60 else "")
               + (f" + {dur(idle)} idle" if idle >= 60 else "") + (f" + {dur(gates)} gates" if gates >= 60 else ""))
    run.add("pipeline", f"{run.name()} · {verdict}" + ("" if run.status == "completed" else f" [{run.status}]"),
            run_sid, run.root, run.created, last,
            {"kind": "run", "step": "run", "status": run.status, "parked_ms": run.parked_ms,
             "work_ms": int(work * 1000), "idle_ms": int(idle * 1000), "gate_ms": int(gates * 1000),
             "merge_wait_ms": int(merge_wait * 1000), "cicd.pipeline.name": "no-mistakes",
             "cicd.pipeline.run.id": run.id, "cicd.pipeline.result": RESULT.get(run.status),
             "cicd.pipeline.run.url.full": run.pr_url},
            error=run.status == "failed")
    return last


def send(by_service):
    address = span.collector()
    if not address:
        return False
    body = {"resourceSpans": [{
        "resource": {"attributes": [{"key": "service.name", "value": span.value(service)}]},
        "scopeSpans": [{"scope": {"name": "pipeline-report", "version": VERSION}, "spans": spans}],
    } for service, spans in by_service.items() if spans]}
    try:
        req = urllib.request.Request(address, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json"}, method="POST")
        urllib.request.urlopen(req, timeout=float(os.environ.get("SPAN_REPORT_TIMEOUT", "30"))).read()
        return True
    except urllib.error.HTTPError as e:  # unsent, a later report's sweep tries again
        log(f"send failed: HTTP {e.code} for {len(body['resourceSpans'])} services")
        return False
    except Exception as e:  # noqa: BLE001 - unsent, a later report's sweep tries again
        log(f"send failed: {type(e).__name__}: {e}")
        return False


def sent_before(run_id):
    sd = state_dir()
    return os.path.exists(os.path.join(sd, f"reported{VERSION}-{run_id}")) or \
        os.path.exists(os.path.join(sd, f"reported-{run_id}"))


def report_run(row):
    """Sends one ended run unless it was sent before. True when sent. The run is claimed under its own lock first, so
    two reports at once (a branch's and another's sweep) send it once."""
    if row[2] not in ENDED:
        return False
    if sent_before(row[0]):
        return False  # sent already, by this version or the first (its spans wait for Larry's purge)
    claim = open(os.path.join(state_dir(), f"claim-{row[0]}.lock"), "w")
    try:
        try:
            fcntl.flock(claim, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            log(f"run {row[0]} ({row[1]}): another report is sending it")
            return False
        if sent_before(row[0]):
            return False  # the report that held the claim sent it
        return _report_run(row)
    finally:
        claim.close()


def _report_run(row):
    sd = state_dir()
    done = os.path.join(sd, f"reported{VERSION}-{row[0]}")
    repo = span.query("select working_path, upstream_url from repos where id = ?", (row[9],))
    if not repo:
        log(f"run {row[0]} ({row[1]}): its repo is not in the daemon's database, not sent")
        return False
    run = Run(row, repo[0])
    last = build(run)
    key = re.sub(r"[^A-Za-z0-9._-]", "_", run.key)
    root_done = os.path.join(sd, f"root{VERSION}-" + key)
    root_claim = open(os.path.join(sd, f"claim-root-{key}.lock"), "w")
    try:
        fcntl.flock(root_claim, fcntl.LOCK_EX)
        return _send_run(run, row, last, done, root_done)
    finally:
        root_claim.close()


def _send_run(run, row, last, done, root_done):
    newest = span.query("select id from runs where repo_id = ? and branch = ? order by created_at desc limit 1",
                        (run.repo_id, run.branch))
    # Bead context-grabber-iccs: a failed or cancelled run owns the top span only once its PR is merged or closed, so
    # one swept before its rerun starts never ends the bead's trace early; a completed run owns it whatever pr_state
    # the daemon last saw, since the merge often lands after the run ends.
    owns_root = (not os.path.exists(root_done) and bool(newest) and newest[0][0] == run.id
                 and (run.status == "completed" or run.pr_state in ("merged", "closed")))
    if owns_root:
        first = span.query("select min(created_at) from runs where repo_id = ? and branch = ?",
                           (run.repo_id, run.branch))
        start = first[0][0] if first and first[0][0] else run.created
        run.add("pipeline", run.name(), run.root, None, start, last, {"kind": "pr", "step": "pr-trace"})
    live_counts = {}
    for xs in run.spans.values():
        for x in xs:
            span_id = x["spanId"]
            n = span.short_count(span_id)
            if n is not None:
                live_counts[span_id] = n
    fold_short(run, live_counts)
    n = sum(len(xs) for xs in run.spans.values())
    if not send(run.spans):
        log(f"run {row[0]} ({row[1]}): {n} spans not sent; the next report's sweep tries again")
        return False
    log(f"run {row[0]} ({row[1]}, {row[2]}): sent {n} spans in trace {span.trace_id(run.key)}")
    for span_id in live_counts:
        span.short_count(span_id, consume=True)
    for path in (done, root_done) if owns_root else (done,):
        with open(path, "w") as f:
            f.write(run.id)
    return True


def detach(main):
    """Bead context-grabber-r7pk: a waiting report leaves the branch's checkout (a pool slot `treehouse return`
    empties, stopping every process whose folder is in it) and its caller's process group and session."""
    try:
        os.setsid()
    except OSError:
        pass  # already a session leader
    if main and os.path.isdir(main):
        os.chdir(main)


def report_branch(branch, wait):
    main = span.main_checkout(os.getcwd()) or span.main_checkout(HERE)
    rid = span.repo_id(main)[0] if main else None
    if not rid:
        log(f"{branch}: no repo for {os.getcwd()} in the daemon's database, nothing to report")
        return
    lock = open(os.path.join(state_dir(), "report-" + re.sub(r"[^A-Za-z0-9._-]", "_", branch) + ".lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        log(f"{branch}: a report for this branch is already waiting (folder {os.getcwd()})")
        return
    log(f"{branch}: report starts (wait={wait}, ppid {os.getppid()}, group {os.getpgrp()}, folder {os.getcwd()})")
    limit = float(os.environ.get("SPAN_REPORT_WAIT", "3600"))
    poll = float(os.environ.get("SPAN_REPORT_POLL", "30"))
    began = time.monotonic()
    seen = None
    while True:
        rows = span.query(f"select {RUN_COLS} from runs where repo_id = ? and branch = ?"
                          " order by created_at desc limit 1", (rid, branch))
        if not rows:
            log(f"{branch}: no pipeline run")
            return
        if rows[0][2] != seen:
            seen = rows[0][2]
            log(f"{branch}: run {rows[0][0]} is {seen}")
        if rows[0][2] in ENDED:
            report_run(rows[0])
            return
        if not wait or time.monotonic() - began >= limit:
            log(f"{branch}: run {rows[0][0]} still {rows[0][2]} when the wait ended; a later report's sweep sends it")
            return
        time.sleep(poll)


def sweep(days=None):
    """Every ended run of the last few days, every repo, not yet sent, oldest first. One sweep at a time."""
    days = float(os.environ.get("SPAN_SWEEP_DAYS", "2")) if days is None else days
    if days <= 0:
        return  # SPAN_SWEEP_DAYS=0: no sweep
    lock = open(os.path.join(state_dir(), "sweep.lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        log("sweep: another sweep is running")
        return
    since = time.time() - days * 86400
    going = {(r[0], r[1]): r[2] for r in span.query(
        "select repo_id, branch, max(created_at) from runs where status not in (?, ?, ?) group by repo_id, branch",
        ENDED)}
    rows = [r for r in span.query(f"select {RUN_COLS} from runs where status in (?, ?, ?) and updated_at >= ?"
                                  " order by created_at", (*ENDED, since))
            if not sent_before(r[0]) and going.get((r[9], r[1]), r[3]) <= r[3]]
    sent = 0
    for row in rows:
        try:
            sent += report_run(row)
        except Exception:  # noqa: BLE001 - one bad run never stops the sweep
            log(f"run {row[0]} ({row[1]}): report raised\n" + traceback.format_exc())
            if os.environ.get("SPAN_REPORT_DEBUG"):
                raise
    log(f"sweep: {len(rows)} ended runs of the last {days:g} days not yet sent; {sent} sent now")


def week_page():
    """The week page, by the main checkout's copy of the script (this one's when it has none), into the log."""
    main = span.main_checkout(os.getcwd()) or span.main_checkout(HERE)
    script = os.path.join(main, "scripts", "native", "pipeline-week.py") if main else ""
    if not os.path.isfile(script):
        script = os.path.join(HERE, "pipeline-week.py")
    log(f"week page: {script}")
    with open(log_path(), "a") as out:
        rc = subprocess.run([sys.executable, script, "--publish"], cwd=main or None, stdin=subprocess.DEVNULL,
                            stdout=out, stderr=out).returncode
    log(f"week page: exit {rc}")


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
    wait, week, run_id, branch, every, days, only_sweep = False, False, None, None, False, 0.0, False
    it = iter(argv)
    for a in it:
        if a == "--wait":
            wait = True
        elif a == "--week":
            week = True
        elif a == "--run":
            run_id = next(it, None)
        elif a == "--all":
            every = True
        elif a == "--sweep":
            only_sweep = True
        elif a == "--days":
            days = float(next(it, "0") or 0)
        else:
            branch = a
    def stopped(signum, _frame):
        log(f"stopped by signal {signum} (ppid {os.getppid()}, folder {os.getcwd()})")
        sys.exit(128 + signum)

    for s in (signal.SIGTERM, signal.SIGHUP, signal.SIGINT):
        signal.signal(s, stopped)
    try:
        if only_sweep:
            sweep()
        elif every:
            report_all(days)
        elif run_id:
            rows = span.query(f"select {RUN_COLS} from runs where id = ?", (run_id,))
            if rows:
                report_run(rows[0])
        else:
            branch = branch or span.git(os.getcwd(), "branch", "--show-current")
            if wait:  # before any lock or early return, so every path of a waiting report runs outside the slot
                detach(span.main_checkout(os.getcwd()) or span.main_checkout(HERE))
            if branch:
                report_branch(branch, wait)
            sweep()
            if week:
                week_page()
    except Exception:  # noqa: BLE001 - a report's trouble is never the merge's
        log("report raised\n" + traceback.format_exc())
        if os.environ.get("SPAN_REPORT_DEBUG"):
            raise


if __name__ == "__main__":
    main(sys.argv[1:])
