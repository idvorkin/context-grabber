#!/usr/bin/env python3
"""Stories 1983, 1984 (bead context-grabber-sgu4): the "On my devices" page and its tile JSON on a fixture: a repo with
merged PRs, a deploys ledger (installs, an offer, a test's fake commit), an attempts log with a failure, an upload log
with a failed offer, and the phone's pulled session; then the week page's median merge-to-phone tile and link."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PAGE = os.path.join(HERE, "devices-page.py")
failed = False


def check(name, ok, detail=""):
    global failed
    print(("ok   " if ok else "FAIL ") + "devices page: " + name + ("" if ok else f" ({detail})"))
    failed |= not ok


fx = os.path.realpath(tempfile.mkdtemp(prefix="devices-page."))
repo = os.path.join(fx, "context-grabber")
NOW = 1_800_000_000  # all times relative to this; the merges an hour and more before the installs


def git(*args, at=None):
    env = dict(os.environ, GIT_AUTHOR_DATE=f"@{at} +0000", GIT_COMMITTER_DATE=f"@{at} +0000") if at else None
    return subprocess.run(["git", "-c", "user.email=t@t", "-c", "user.name=t", "-C", repo, *args], env=env,
                          capture_output=True, text=True, check=True).stdout.strip()


os.makedirs(repo)
git("init", "-q", "-b", "main")
git("commit", "-q", "--allow-empty", "-m", "base", at=NOW - 20000)
base = git("rev-parse", "HEAD")


def merge(n, at):
    git("checkout", "-q", "-b", f"b{n}", "main")
    git("commit", "-q", "--allow-empty", "-m", f"work {n}", at=at - 10)
    git("checkout", "-q", "main")
    git("merge", "-q", "--no-ff", f"b{n}", "-m", f"Merge pull request #{n} from o/b{n}", at=at)
    return git("rev-parse", "HEAD")


m1 = merge(1, NOW - 10800)   # 3 h before the phone's install
m2 = merge(2, NOW - 3600)    # 1 h before
m3 = merge(3, NOW - 600)     # after the phone's install: the phone is 1 PR behind
git("update-ref", "refs/remotes/origin/main", m3)
iso = lambda t: time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(t))  # noqa: E731
notes = os.path.join(fx, "notes")
os.makedirs(notes)
ledger = os.path.join(notes, "deploys.jsonl")
rows = [
    {"at": iso(NOW - 20000), "app": "context-grabber", "device": "phone", "sha": base[:9], "kind": "network"},
    {"at": iso(NOW - 2000), "app": "context-grabber", "device": "phone", "sha": m2, "kind": "ota_posted"},
    {"at": iso(NOW - 1800), "app": "context-grabber", "device": "phone", "sha": m2[:9], "kind": "network"},
    {"at": iso(NOW - 1700), "app": "context-grabber", "device": "phone", "sha": "bbbb2222", "kind": "cable"},
    {"at": iso(NOW - 9000), "app": "context-grabber", "device": "ipad", "sha": m1, "kind": "network"},
    {"at": iso(NOW - 300), "app": "context-grabber", "device": "ipad", "sha": m3, "kind": "ota_posted"},
    {"at": iso(NOW - 900000), "app": "other-app", "device": "phone", "sha": "deadbeef", "kind": "network"},
]
with open(ledger, "w") as f:
    f.writelines(json.dumps(r) + "\n" for r in rows)
with open(os.path.join(notes, "deploy-attempts.jsonl"), "w") as f:
    f.write(json.dumps({"at": iso(NOW - 5000), "app": "context-grabber", "device": "phone", "sha": m1,
                        "outcome": "failed", "error": "locked"}) + "\n")
with open(os.path.join(notes, "ota-uploads.log"), "w") as f:
    f.write(time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(NOW - 4000))
            + " ea: the upload of ea-1.ipa to developer@host didn't finish within 120s; publication unconfirmed\n")
logs = os.path.join(fx, "logs")
os.makedirs(os.path.join(logs, "phone", "logs"))
with open(os.path.join(logs, "phone", "logs", "grabber-1.jsonl"), "w") as f:
    f.write(json.dumps({"type": "session_start", "sha": m2[:8], "started": iso(NOW - 1700)}) + "\n")
cfg = os.path.join(fx, "apps.json")
with open(cfg, "w") as f:
    json.dump({"apps": [{"name": "context-grabber", "repo": repo, "ota_name": "grabber"},
                        {"name": "exercise-analyzer", "repo": os.path.join(fx, "none"), "ota_name": "ea"},
                        {"name": "other-app", "repo": os.path.join(fx, "none")}]}, f)
out = os.path.join(fx, "out")
env = dict(os.environ, LEAD_TIMES_DEPLOYS=ledger, GRABBER_LOGS=logs, BUG_KIT_CONFIG=cfg,
           OTA_UPLOAD_LOG=os.path.join(notes, "ota-uploads.log"), TZ="UTC")
p = subprocess.run([sys.executable, PAGE, "--out", out, "--now", str(NOW)], env=env, capture_output=True, text=True,
                   timeout=120)
check("it runs and says what it found", p.returncode == 0 and "iPhone: Grabber" in p.stdout, (p.stdout, p.stderr))
d = json.load(open(os.path.join(out, "devices.json")))
page = open(os.path.join(out, "devices.html")).read()
dev = {x["device"]: {a["app"]: a for a in x["apps"]} for x in d["devices"]}
ph, ip = dev["phone"]["context-grabber"], dev["ipad"]["context-grabber"]
check("the phone's newest real install, not a test's fake commit or an offer",
      ph["sha"] == m2 and ph["how"] == "network" and d["left_out_unknown_commits"] == 2, (ph, d["left_out_unknown_commits"]))
check("confirmed when the phone's newest session names the build, checked against real installs only",
      ph["confirmed"] is True and ": MATCH " in ph["check"] and "bbbb2222" not in ph["check"]
      and "bbbb2222" not in page, ph)
check("PRs behind main", ph["behind"] == [3] and ip["behind"] == [2, 3], (ph["behind"], ip["behind"]))
check("an offer after the last install is pending, and doesn't count as installed",
      ip["sha"] == m1 and ip["offer"] and ip["offer"]["sha"] == m3 and ip["confirmed"] is False, ip)
check("an app with no real install says so, not a row of guesses",
      dev["phone"]["other-app"]["recorded"] is False and dev["phone"]["exercise-analyzer"]["recorded"] is False, dev["phone"])
lead = d["lead"]
check("merge to device per install: the PRs it brought and how long each waited",
      [(x["device"], x["prs"], sorted(int(w) for w in x["waits_s"])) for x in lead] == [("phone", [1, 2], [1800, 9000])],
      lead)
check("the median merge to phone, in minutes", d["median_merge_to_phone_min"] == 90.0, d["median_merge_to_phone_min"])
whats = sorted((x["app"], x["what"], x["why"][:14]) for x in d["problems"])
check("failed attempts and failed offers of the last week, named per app",
      whats == [("context-grabber", "failed", "locked"), ("exercise-analyzer", "offer failed", "the upload of ")]
      and "developer@" not in json.dumps(d)
      and [x["why"] for x in d["problems"] if x["what"] == "offer failed"]
      == ["the upload of ea-1.ipa to the Cockpit didn't finish within 120s; publication unconfirmed"], d["problems"])
check("the page: verdict, devices, phone-width, dark mode, link to the week page",
      "On my devices" in page and "iPhone" in page and "iPad" in page and 'name="viewport"' in page
      and "prefers-color-scheme: dark" in page and 'href="pipeline-week.html"' in page
      and "1 PRs behind" not in page and "tap to install" in d["verdict"], d["verdict"])

# The phone runs another build than its last install (MISMATCH), and the iPad tapped the offer posted after its install.
logs2, out2 = os.path.join(fx, "logs2"), os.path.join(fx, "out2")
for device, sha, at in (("phone", m1, NOW - 1000), ("ipad", m3, NOW - 200)):
    os.makedirs(os.path.join(logs2, device, "logs"))
    with open(os.path.join(logs2, device, "logs", "grabber-1.jsonl"), "w") as f:
        f.write(json.dumps({"type": "session_start", "sha": sha[:8], "started": iso(at)}) + "\n")
uploads2 = os.path.join(notes, "ota-uploads-2.log")
with open(uploads2, "w") as f:
    f.write(time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(NOW - 4000))
            + " grabber: upload failed: ssh: connect to host c-5004 port 22: Operation timed out\n")
p = subprocess.run([sys.executable, PAGE, "--out", out2, "--now", str(NOW)],
                   env=dict(env, GRABBER_LOGS=logs2, OTA_UPLOAD_LOG=uploads2), capture_output=True, text=True, timeout=120)
d2 = json.load(open(os.path.join(out2, "devices.json")))
page2 = open(os.path.join(out2, "devices.html")).read()
dev2 = {x["device"]: {a["app"]: a for a in x["apps"]} for x in d2["devices"]}
ph2, ip2 = dev2["phone"]["context-grabber"], dev2["ipad"]["context-grabber"]
check("a session running another build than the last install is not confirmed",
      ph2["confirmed"] is False and ph2["sha"] == m2 and ": MISMATCH:" in ph2["check"]
      and f"iPhone runs {m1[:8]}, not this install" in d2["verdict"] and "no session" not in d2["verdict"].split("iPad")[0]
      and "confirmed running" not in page2.split("iPad")[0].split("What is installed where")[-1], (ph2, d2["verdict"]))
check("a tapped offer is what the iPad runs: confirmed, current, no longer pending",
      ip2["sha"] == m3 and ip2["how"] == "ota_tapped" and ip2["confirmed"] is True and ip2["behind"] == []
      and ip2["offer"] is None and "tap to install" not in d2["verdict"], (ip2, d2["verdict"]))
check("an upload failure naming the host another way has it scrubbed",
      [x["why"] for x in d2["problems"] if x["what"] == "offer failed"]
      == ["upload failed: ssh: connect to host the Cockpit port 22: Operation timed out"], d2["problems"])

# Story 1984: the week page shows the median merge to phone and links to this page.
WEEK = os.path.join(HERE, "pipeline-week.py")
db = os.path.join(fx, "empty.sqlite")
import sqlite3  # noqa: E402
c = sqlite3.connect(db)
c.executescript("create table runs (id, repo_id, branch, status, created_at, pr_url, intent, parked_ms, pr_state);"
                "create table repos (id, working_path, upstream_url);"
                "create table step_results (id, run_id, step_name, step_order, status, exit_code, duration_ms,"
                " started_at, completed_at, error);")
c.commit()
p = subprocess.run([sys.executable, WEEK, "--out", out, "--now", str(NOW)], env=dict(env, NO_MISTAKES_STATE=db),
                   capture_output=True, text=True, timeout=120)
wk = open(os.path.join(out, "pipeline-week.html")).read() if os.path.exists(os.path.join(out, "pipeline-week.html")) else ""
wj = json.load(open(os.path.join(out, "pipeline-week.json"))) if os.path.exists(os.path.join(out, "pipeline-week.json")) else {}
check("the week page: median merge to phone as a tile, a link to On my devices, the number in its JSON",
      p.returncode == 0 and "Median merge to phone" in wk and "1.5 h" in wk and 'href="devices.html"' in wk
      and wj.get("median_merge_to_phone_min") == 90.0, (p.stdout, p.stderr[-600:]))
shutil.rmtree(fx, ignore_errors=True)
sys.exit(1 if failed else 0)
