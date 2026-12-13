#!/usr/bin/env python3
"""Stories 1964, 1965 (bead context-grabber-t2ea): pipeline-week.py on a fixture of the gate's records.

Seven merged runs in the week across two repos (one with a stall, a gate and a long merge wait), one merged eight days
ago, one not merged and one still running. The page and its JSON must say what the runs say.
"""

import hashlib
import json
import os
import re
import sqlite3
import subprocess
import sys
import tempfile

WEEK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pipeline-week.py")
failed = 0


def check(name, ok, detail=""):
    global failed
    print(("ok   " if ok else "FAIL ") + "pipeline-week: " + name + ("" if ok else f" ({detail})"))
    failed |= not ok


fx = tempfile.mkdtemp(prefix="pipeline-week-test.")
db_path = os.path.join(fx, "state.sqlite")
NOW = 1_800_000_000
DAY = 86400
db = sqlite3.connect(db_path)
db.executescript("""
create table repos (id text primary key, working_path text, upstream_url text);
create table runs (id text primary key, repo_id text, branch text, status text, created_at integer, pr_url text,
  intent text, pr_state text, parked_ms integer);
create table step_results (id text primary key, run_id text, step_name text, started_at integer, completed_at integer);
create table step_rounds (id text primary key, step_result_id text, round integer, trigger_type text,
  duration_ms integer, created_at integer);
create table agent_invocations (id text primary key, run_id text, step_name text, round integer, agent text,
  started_at integer, completed_at integer, duration_ms integer, exit_status text);
""")
db.execute("insert into repos values ('A', ?, 'https://github.com/o/app.git')", (os.path.join(fx, "app"),))
db.execute("insert into repos values ('B', ?, 'https://github.com/o/kit.git')", (os.path.join(fx, "kit"),))
n = 0


def run(rid, repo, start, review_agent, review_active, gate, test_cmd, merge_wait, status="completed",
        pr_state="merged", codex_fail=False):
    """A run: a review agent call (wall, gate's active), a gate after it, a test command, then CI until the merge."""
    global n
    t = start
    db.execute("insert into runs values (?,?,?,?,?,?,?,?,null)", (rid, repo, f"native/{rid.lower()}", status, start,
                                                                   f"https://github.com/o/x/pull/{rid[1:]}", "", pr_state))
    db.execute("insert into step_results values (?,?,?,?,?)", (rid + "r", rid, "review", t, t + review_agent + gate))
    db.execute("insert into agent_invocations values (?,?,?,?,?,?,?,?,?)",
               (rid + "a", rid, "review", 1, "codex", t, t + review_agent, review_active * 1000,
                "error" if codex_fail else "ok"))
    db.execute("insert into step_rounds values (?,?,?,?,?,?)", (rid + "k", rid + "r", 1, "initial", review_active * 1000,
                                                                t + review_agent))
    t += review_agent + gate
    db.execute("insert into step_results values (?,?,?,?,?)", (rid + "t", rid, "test", t, t + test_cmd))
    t += test_cmd
    db.execute("insert into step_results values (?,?,?,?,?)", (rid + "c", rid, "ci", t, t + merge_wait))


# In the week (ends NOW): five in app, two in kit. P1 is the slowest: a 1 h stall inside its review call.
run("P1", "A", NOW - 2 * DAY, 4200, 600, 300, 120, 3000)   # total 7620: agents 600, stalled 3600, gate 300, checks 120
run("P2", "A", NOW - 2 * DAY + 100, 600, 600, 0, 300, 300)  # 1200
run("P3", "A", NOW - 3 * DAY, 600, 600, 60, 240, 100)       # 1000
run("P4", "A", NOW - 3 * DAY + 50, 300, 300, 0, 300, 600, codex_fail=True)  # 1200
run("P5", "A", NOW - 4 * DAY, 900, 900, 0, 300, 600)        # 1800
run("P6", "B", NOW - 4 * DAY + 10, 300, 300, 0, 60, 240)    # 600
run("P7", "B", NOW - 5 * DAY, 400, 400, 0, 100, 100)        # 600
# Not in the week: merged eight days ago, not merged, still running.
run("P8", "A", NOW - 8 * DAY, 300, 300, 0, 60, 60)
run("P9", "A", NOW - 2 * DAY, 300, 300, 0, 60, 60, pr_state="closed")
run("P0", "A", NOW - DAY, 300, 300, 0, 60, 60, status="running", pr_state="open")
db.commit()

out = os.path.join(fx, "out")
env = dict(os.environ, NO_MISTAKES_STATE=db_path, SPAN_STATE_DIR=os.path.join(fx, "state"),
           SPAN_BD=os.path.join(fx, "no-bd"), PIPELINE_TRACES="")
p = subprocess.run([sys.executable, WEEK, "--out", out, "--now", str(NOW)], env=env, capture_output=True, text=True,
                   timeout=120)
check("it runs and says where it wrote", p.returncode == 0 and "7 PRs" in p.stdout, (p.returncode, p.stdout, p.stderr))
head = json.load(open(os.path.join(out, "pipeline-week.json")))
page = open(os.path.join(out, "pipeline-week.html")).read()
check("only the week's merged runs count", head["merged"] == 7 and head["repos"] == 2, head)
check("median start to merge and median work", head["median_start_to_merge_min"] == 20.0
      and head["median_work_min"] == 12.0, head)  # works: 360 500 600 720 840 900 1200
check("the slowest tenth", head["slowest_tenth_hours"] == round(1800 / 3600, 2), head)
check("codex failures of codex calls", (head["codex_failed"], head["codex_calls"]) == (1, 9), head)
h = head["hours"]
check("where the hours went: P1's stall is stalled, its gate parked, CI the merge wait",
      h["stalled"] == round(3600 / 3600, 1) and h["gates"] == round(360 / 3600, 1)
      and h["merge"] == round((3000 + 300 + 100 + 600 + 600 + 240 + 100) / 3600, 1), h)
rows = re.findall(r'<a href="([^"]+)">(\w+) #(\d+)</a>', page)
want_trace = "https://c-5004.squeaker-teeth.ts.net:8686/trace/" + hashlib.sha256(b"app:native/p1").hexdigest()[:32]
check("the slowest PR first, linked to its trace", rows and rows[0] == (want_trace, "app", "1"), rows[:2])
check("P1's biggest part is named", "Stalled (asleep or hung): 60 min" in page, None)
check("the page and the JSON agree on the headline", "20 min" in page and "12 min" in page
      and "1 of 9" in page, None)
check("the page works on a phone", 'name="viewport"' in page and "prefers-color-scheme: dark" in page, None)
sys.exit(1 if failed else 0)
