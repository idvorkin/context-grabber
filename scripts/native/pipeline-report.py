#!/usr/bin/env python3
"""Story 1947 (bead context-grabber-vlnk): a branch's no-mistakes run as spans in its bead's trace.

Usage:
  pipeline-report.py [--wait] [--run <run id>] [branch]
      Finds the branch's latest pipeline run in this repo (the current branch when none is given), and sends it as
      spans: the run, each step, each round of a step, each agent turn, the part of a step before its first agent turn
      ("<step> command"), the merge as a moment when the PR merged, and each parked spell (a round's end to the next round's start, or to the step's end; a step rerun from its start is not parked). A run
      not yet ended is not reported. With
      --wait it first waits, at most SPAN_REPORT_WAIT seconds (3600), polling every SPAN_REPORT_POLL (30), for the run
      to end; `just pre-merge` starts it so, in the background, so every merge reports once the CI step closes.

The trace is the bead's (span.py's bead rules, story 1948), else one named for the branch. Spans hang under the bead's
top span, which is sent once per bead: from its first run's start to the end of the run reported. Span ids come from
the run, step and round, and a run is reported once (SPAN_STATE_DIR keeps reported-<run>), so a second pre-merge sends
nothing twice (a send that fails is tried again by the next report); one waiting report per branch at a time. Reads NO_MISTAKES_STATE (~/.no-mistakes/state.sqlite) read
only. Sends names and numbers only: never the intent, findings, prompts or diffs. Prints nothing, always exits 0.
"""

import fcntl
import hashlib
import json
import os
import re
import socket
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import span  # noqa: E402

ENDED = ("completed", "failed", "cancelled")


def sid(*parts):
    return hashlib.sha256(":".join(str(p) for p in parts).encode()).hexdigest()[:16]


def ns(seconds):
    return int(seconds) * 1_000_000_000


def mk(key, name, span_id, parent, start, end, attrs, error=False):
    attrs = dict(attrs, bead=key, step=name, host=socket.gethostname().split(".")[0], attempt=1)
    return {
        "traceId": span.trace_id(key), "spanId": span_id, "parentSpanId": parent, "name": name, "kind": 1,
        "startTimeUnixNano": str(ns(start)), "endTimeUnixNano": str(ns(max(end, start))),
        "attributes": [{"key": k, "value": span.value(v)} for k, v in attrs.items() if v is not None],
        "status": {"code": 2 if error else 1},
    }


def latest_run(rid, branch, run_id=None):
    cols = "id, branch, status, created_at, updated_at, parked_ms, intent, pr_url, pr_state"
    if run_id:
        rows = span.query(f"select {cols} from runs where id = ?", (run_id,))
    else:
        rows = span.query(f"select {cols} from runs where repo_id = ? and branch = ? order by created_at desc limit 1",
                          (rid, branch))
    return rows[0] if rows else None


def spans_for(key, run, root):
    run_id, branch, status, created, updated, parked_ms, _intent, pr_url, pr_state = run
    steps = span.query("select id, step_name, status, exit_code, duration_ms, started_at, completed_at"
                       " from step_results where run_id = ? order by step_order", (run_id,))
    run_sid = sid(run_id, "run")
    out, last = [], created
    for step_id, name, st, code, dur, s0, s1 in steps:
        if not s0 or not s1:
            continue  # pending, skipped or never finished: nothing ran to time
        last = max(last, s1)
        turns = span.query("select round, purpose, agent, model, started_at, completed_at, exit_status,"
                           " input_tokens, output_tokens, tool_calls from agent_invocations"
                           " where run_id = ? and step_name = ? order by started_at", (run_id, name))
        if turns:
            s0 = min(s0, turns[0][4])
        step_sid = sid(run_id, name)
        out.append(mk(key, name, step_sid, run_sid, s0, s1,
                      {"status": st, "exit_code": code, "active_ms": dur, "run": run_id},
                      error=st == "failed" or bool(code)))
        rounds = span.query("select round, trigger_type, duration_ms, created_at from step_rounds"
                            " where step_result_id = ? order by round", (step_id,))
        first = {}
        for t in turns:
            first.setdefault(t[0], t[4])
        if turns and turns[0][4] - s0 >= 5:
            out.append(mk(key, f"{name} command", sid(run_id, name, "command"), step_sid, s0, turns[0][4],
                          {"run": run_id}))
        detailed = len(rounds) > 1 or bool(turns)
        prev_end = s0
        for i, (rn, trigger, rdur, rend) in enumerate(rounds):
            rstart = first.get(rn, prev_end)
            if detailed:
                out.append(mk(key, f"{name} round", sid(run_id, name, "round", rn), step_sid, rstart, rend,
                              {"round": rn, "trigger": trigger, "active_ms": rdur, "run": run_id}))
            if i + 1 < len(rounds):
                nxt = first.get(rounds[i + 1][0]) if rounds[i + 1][1] != "initial" else None
            else:
                nxt = s1
            if nxt and rend and nxt - rend >= 1:
                out.append(mk(key, "parked", sid(run_id, name, "parked", rn), step_sid, rend, nxt,
                              {"round": rn, "run": run_id}))
            prev_end = rend or prev_end
        for n, (rn, purpose, agent, model, t0, t1, exit_status, tin, tout, tools) in enumerate(turns):
            parent = sid(run_id, name, "round", rn) if detailed and any(r[0] == rn for r in rounds) else step_sid
            out.append(mk(key, f"agent {purpose}", sid(run_id, name, "agent", n), parent, t0, t1,
                          {"round": rn, "agent": agent, "model": model, "exit": exit_status,
                           "input_tokens": tin, "output_tokens": tout, "tool_calls": tools, "run": run_id},
                          error=exit_status != "ok"))
    pr = re.search(r"/pull/(\d+)", pr_url or "")
    ci = [x for x in steps if x[1] == "ci" and x[6]]
    if pr_state == "merged" and ci:  # the CI step closes when the daemon sees the PR merged
        out.append(mk(key, "merge", sid(run_id, "merge"), run_sid, ci[0][6], ci[0][6],
                      {"run": run_id, "pr": int(pr.group(1)) if pr else None}))
    out.insert(0, mk(key, "pipeline run", run_sid, root, created, last,
                     {"run": run_id, "branch": branch, "status": status, "parked_ms": parked_ms,
                      "pr": int(pr.group(1)) if pr else None},
                     error=status != "completed"))
    return out, last


def report(branch, run_id, wait):
    main = span.main_checkout(os.getcwd()) or span.main_checkout(HERE)
    if not main:
        return
    rid, _default = span.repo_id(main)
    if not rid and not run_id:
        return
    state = os.environ.get("SPAN_STATE_DIR") or os.path.expanduser("~/tmp/agent/spans")
    os.makedirs(state, exist_ok=True)
    safe = re.sub(r"[^A-Za-z0-9._-]", "_", branch or run_id)
    lock = open(os.path.join(state, f"report-{safe}.lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return  # a report for this branch is already waiting
    limit = float(os.environ.get("SPAN_REPORT_WAIT", "3600"))
    poll = float(os.environ.get("SPAN_REPORT_POLL", "30"))
    began = time.monotonic()
    while True:
        run = latest_run(rid, branch, run_id)
        if run is None:
            return
        if run[2] in ENDED:
            break
        if not wait or time.monotonic() - began >= limit:
            return
        time.sleep(poll)
    run_id, branch = run[0], run[1]
    done = os.path.join(state, f"reported-{run_id}")
    if os.path.exists(done):
        return
    address = span.collector()
    if not address:
        return
    key = span.bead_for(branch, run[6], main) or branch
    root = span.root_id(key)
    out, last = spans_for(key, run, root)
    root_done = os.path.join(state, "root-" + re.sub(r"[^A-Za-z0-9._-]", "_", key))
    if not os.path.exists(root_done):
        first = span.query("select min(created_at) from runs where repo_id = ? and branch = ?", (rid, branch))
        start = (first[0][0] if first and first[0][0] else run[3])
        top = mk(key, key, root, None, start, last, {"branch": branch})
        del top["parentSpanId"]
        out.insert(0, top)
    body = {"resourceSpans": [{
        "resource": {"attributes": [{"key": "service.name", "value": span.value("pipeline")}]},
        "scopeSpans": [{"scope": {"name": "pipeline-report"}, "spans": out}],
    }]}
    try:  # in the background, so it may wait longer than a wrapped step's 2 s; unsent, a later report tries again
        req = urllib.request.Request(address, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json"}, method="POST")
        urllib.request.urlopen(req, timeout=float(os.environ.get("SPAN_REPORT_TIMEOUT", "20"))).read()
    except Exception:  # noqa: BLE001
        return
    for path in (done, root_done):
        with open(path, "w") as f:
            f.write(run_id)


def main(argv):
    wait, run_id, branch = False, None, None
    it = iter(argv)
    for a in it:
        if a == "--wait":
            wait = True
        elif a == "--run":
            run_id = next(it, None)
        else:
            branch = a
    if not branch and not run_id:
        branch = span.git(os.getcwd(), "branch", "--show-current")
    if not branch and not run_id:
        return
    try:
        report(branch, run_id, wait)
    except Exception:  # noqa: BLE001 - a report's trouble is never the merge's
        pass


if __name__ == "__main__":
    main(sys.argv[1:])
