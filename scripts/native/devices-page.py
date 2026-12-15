#!/usr/bin/env python3
"""Stories 1983, 1984 (bead context-grabber-sgu4): "On my devices", what is installed on each device per app, and how long
after its merge, as a page and a Cockpit tile's JSON.

Usage:
  devices-page.py [--out DIR] [--now UNIX]
      Writes DIR/devices.html and DIR/devices.json (DIR: ~/tmp/agent/pipeline-week). pipeline-week.py --publish builds
      and copies both beside the week page.

Reads, never writes: the deploys ledger (LEAD_TIMES_DEPLOYS, ~/tmp/agent/notes/lead-times/deploys.jsonl), every
install and over-the-air offer per app and device; the attempts log beside it (DEPLOY_ATTEMPTS,
deploy-attempts.jsonl), each `just deploy` attempt with its outcome; the over-the-air upload log (OTA_UPLOAD_LOG,
~/tmp/agent/notes/ota-uploads.log) for failed offers; each device's newest pulled session (GRABBER_LOGS, through
device-build-check.py) for Grabber's confirmation; BugKit's app list (BUG_KIT_CONFIG, ~/.config/bug-kit/apps.json) for
the apps and their checkouts; and each checkout's git (origin/main as last fetched) for merges and PR numbers. A ledger
row whose commit its app's checkout doesn't have (a test's fake commit) is left out. Other apps join once BugKit's
deploy-all writes ledger rows for them (bug-kit bead bug-16j); until then the page says when each was last recorded.
"""

import datetime as dt
import html
import importlib.util
import json
import os
import re
import statistics
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
INSTALLS = ("cable", "network")
OFFERS = ("ota_posted",)
NAMES = {"context-grabber": "Grabber", "exercise-analyzer": "Exercise Analyzer", "magic-monitor": "Magic Monitor",
         "thinkacard": "Think a Card", "audio-debugger": "Audio Debugger"}
DEVICES = (("phone", "iPhone"), ("ipad", "iPad"))
VIEWER = "https://c-5004.squeaker-teeth.ts.net:8686"


def load_check():
    spec = importlib.util.spec_from_file_location("device_build_check", os.path.join(HERE, "device-build-check.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def git(repo, *args):
    try:
        p = subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True, timeout=30)
        return p.stdout.strip() if p.returncode == 0 else ""
    except (OSError, subprocess.SubprocessError):
        return ""


def jsonl(path):
    out = []
    try:
        with open(path) as f:
            for line in f:
                try:
                    out.append(json.loads(line))
                except ValueError:
                    continue
    except OSError:
        pass
    return out


def utc(s):
    try:
        return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc).timestamp()
    except (TypeError, ValueError):
        return None


def ago(seconds):
    m = max(0, int(seconds // 60))
    if m < 60:
        return f"{m} min"
    if m < 1440:
        return f"{m // 60} h {m % 60:02d}"
    return f"{m // 1440} d {(m % 1440) // 60} h"


def local(t, now):
    d, today = dt.datetime.fromtimestamp(t), dt.datetime.fromtimestamp(now).date()
    hm = d.strftime("%-I:%M %p")
    if d.date() == today:
        return f"today {hm}"
    if d.date() == today - dt.timedelta(days=1):
        return f"yesterday {hm}"
    return d.strftime("%b %-d, ") + hm


def config():
    try:
        with open(os.environ.get("BUG_KIT_CONFIG") or os.path.expanduser("~/.config/bug-kit/apps.json")) as f:
            return [a for a in json.load(f).get("apps", []) if isinstance(a, dict) and a.get("name")]
    except (OSError, ValueError, AttributeError):
        return []


def apps():
    found = [(a["name"], os.path.expanduser(a.get("repo") or "")) for a in config()]
    if not any(n == "context-grabber" for n, _ in found):
        found.insert(0, ("context-grabber", os.path.normpath(os.path.join(HERE, "..", ".."))))
    return found


class Repo:
    def __init__(self, path):
        self.path = path
        self.main = git(path, "rev-parse", "--verify", "--quiet", "refs/remotes/origin/main") if path else ""
        self._full = {}

    def full(self, sha):
        if sha not in self._full:
            self._full[sha] = git(self.path, "rev-parse", "--verify", "--quiet", f"{sha}^{{commit}}") if self.path else ""
        return self._full[sha]

    def merges(self, a, b):
        """[(pr, merged unix s)] of the PRs merged on main after a, up to and including b (a None: just b's own)."""
        rng = f"{a}..{b}" if a else f"{b}^!"
        out = []
        for line in git(self.path, "log", "--merges", "--first-parent", "--format=%ct %s", rng).splitlines()[:200]:
            m = re.match(r"(\d+) Merge pull request #(\d+) ", line)
            if m:
                out.append((int(m.group(2)), int(m.group(1))))
        return sorted(out)


def scrub_host(text):
    """A host name in an upload failure becomes "the Cockpit": user@host, or the word after "host"/"hostname". One
    pass, so the word after a scrubbed user@host is left alone."""
    return re.sub(r"\S+@\S+|\b(host|hostname) [^\s:]+",
                  lambda m: f"{m.group(1)} the Cockpit" if m.group(1) else "the Cockpit", text)


def build(now):
    ledger_path = os.environ.get("LEAD_TIMES_DEPLOYS") or os.path.expanduser("~/tmp/agent/notes/lead-times/deploys.jsonl")
    ledger = jsonl(ledger_path)
    attempts = jsonl(os.environ.get("DEPLOY_ATTEMPTS") or os.path.join(os.path.dirname(ledger_path),
                                                                       "deploy-attempts.jsonl"))
    logs = os.environ.get("GRABBER_LOGS", os.path.expanduser("~/tmp/agent/grabber-logs"))
    checker = load_check()
    week = now - 7 * 86400
    devices, lead, problems, skipped = [], [], [], 0
    repos = {}
    for device, label in DEVICES:
        seen_any = None
        rows_out = []
        for app, path in apps():
            repo = repos.setdefault(app, Repo(path))
            mine = []
            for r in ledger:
                if r.get("app", "context-grabber") != app or r.get("device") != device or utc(r.get("at")) is None:
                    continue
                full = repo.full(r.get("sha", ""))
                if not full:
                    skipped += 1  # a commit this app's checkout doesn't have: a test's fake one
                    continue
                mine.append(dict(r, full=full, t=utc(r["at"])))
            mine.sort(key=lambda r: r["t"])
            installs = [r for r in mine if r.get("kind", "cable") in INSTALLS]
            if not installs:
                last_any = max((r["t"] for r in mine), default=None)
                rows_out.append({"app": app, "name": NAMES.get(app, app), "recorded": False,
                                 "last_recorded_at": last_any})
                continue
            last = installs[-1]
            prev = installs[-2] if len(installs) > 1 else None
            confirmed, verdict, other = None, None, None
            if app == "context-grabber":
                _, verdict = checker.check(device, mine, logs)
                confirmed = ": MATCH " in verdict
                session = checker.newest_session(logs, device)
                if session:
                    t = session[1].timestamp()
                    seen_any = t if seen_any is None else max(seen_any, t)
                    if ": MISMATCH:" in verdict:
                        other = session[0]
                    if confirmed and not checker.same(session[0], last["full"]):
                        tapped = next((r for r in reversed(mine) if r.get("kind") in OFFERS and r["t"] >= last["t"]
                                       and checker.same(session[0], r["full"])), None)
                        if tapped:
                            prev, last = last, dict(tapped, kind="ota_tapped")
            brought = repo.merges(prev["full"] if prev else None, last["full"])
            behind = repo.merges(last["full"], repo.main) if repo.main and repo.main != last["full"] else []
            offer = next((r for r in reversed(mine) if r.get("kind") in OFFERS and r["t"] > last["t"]), None)
            waits = [last["t"] - m for _, m in brought]
            rows_out.append({
                "app": app, "name": NAMES.get(app, app), "recorded": True, "sha": last["full"],
                "installed_at": last["t"], "how": last.get("kind", "cable"),
                "prs": [p for p, _ in brought], "oldest_wait_s": max(waits) if waits else None,
                "newest_wait_s": min(waits) if waits else None,
                "behind": [p for p, _ in behind], "main": repo.main or None,
                "confirmed": confirmed, "check": verdict, "runs_other": other,
                "offer": {"sha": offer["full"], "at": offer["t"]} if offer else None,
                "trace": f"{VIEWER}/search?service=device&lookback=7d&tags="
                         + json.dumps({"sha": last["full"], "kind": "install"}, separators=(",", ":")),
            })
        # Merge to device, per install in the last week (every install, not only the newest).
        for app, path in apps():
            repo = repos[app]
            ins = [r for r in ledger if r.get("app", "context-grabber") == app and r.get("device") == device
                   and r.get("kind", "cable") in INSTALLS and utc(r.get("at")) and repo.full(r.get("sha", ""))]
            ins.sort(key=lambda r: utc(r["at"]))
            for a, b in zip([None] + ins[:-1], ins):
                t = utc(b["at"])
                if t < week:
                    continue
                prs = repo.merges(repo.full(a["sha"]) if a else None, repo.full(b["sha"]))
                if a and prs:
                    lead.append({"device": device, "app": app, "sha": repo.full(b["sha"]), "at": t,
                                 "prs": [p for p, _ in prs], "waits_s": [t - m for _, m in prs]})
        devices.append({"device": device, "label": label, "last_seen": seen_any, "apps": rows_out})
    for x in attempts:
        t = utc(x.get("at"))
        if t and t >= week and x.get("outcome") in ("failed", "unconfirmed", "mismatch"):
            problems.append({"at": t, "app": x.get("app", "context-grabber"), "device": x.get("device"),
                             "sha": x.get("sha"), "what": x.get("outcome"), "why": x.get("error") or x.get("check")})
    by_ota = {a.get("ota_name") or a["name"]: a["name"] for a in config()}
    by_ota.setdefault("grabber", "context-grabber")
    for line in open_lines(os.environ.get("OTA_UPLOAD_LOG") or os.path.expanduser("~/tmp/agent/notes/ota-uploads.log")):
        m = re.match(r"(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) (\S+): (.*(?:failed|didn't finish).*)", line)
        if m:
            t = time.mktime(time.strptime(m.group(1), "%Y-%m-%d %H:%M:%S"))
            if t >= week:
                problems.append({"at": t, "app": by_ota.get(m.group(2), m.group(2)), "device": "ipad", "sha": None, "what": "offer failed",
                                 "why": scrub_host(m.group(3))[:140]})
    problems.sort(key=lambda p: -p["at"])
    phone_waits = [w for x in lead if x["device"] == "phone" and x["app"] == "context-grabber" for w in x["waits_s"]]
    head = {"generated_at": now, "median_merge_to_phone_min": round(statistics.median(phone_waits) / 60, 1)
            if phone_waits else None, "installs_7d": len(lead), "problems_7d": len(problems),
            "left_out_unknown_commits": skipped}
    head["verdict"] = verdict_line(devices, now)
    return head, devices, sorted(lead, key=lambda x: -x["at"]), problems


def open_lines(path):
    try:
        with open(path) as f:
            return f.read().splitlines()
    except OSError:
        return []


def verdict_line(devices, now):
    parts = []
    for d in devices:
        g = next((a for a in d["apps"] if a["app"] == "context-grabber" and a["recorded"]), None)
        if not g:
            parts.append(f"{d['label']}: no Grabber install recorded.")
            continue
        s = f"{d['label']}: Grabber {g['sha'][:8]}"
        s += ", current" if not g["behind"] else f", {len(g['behind'])} PR{'s' if len(g['behind']) > 1 else ''} behind"
        if g.get("runs_other"):
            s += f"; recorded, not confirmed: the {d['label']} runs {g['runs_other'][:8]}, not this install"
        elif g["confirmed"] is False:
            seen = f" since {local(d['last_seen'], now)}" if d["last_seen"] else ""
            s += f"; recorded, not confirmed by the {d['label']} (no session{seen})"
        if g["offer"]:
            s += f"; {g['offer']['sha'][:8]} offered, tap to install"
        parts.append(s + ".")
    return " ".join(parts)


def page(head, devices, lead, problems, now):
    e = html.escape
    out = []
    for d in devices:
        seen = local(d["last_seen"], now) if d["last_seen"] else "no session pulled"
        rows = ""
        for a in d["apps"]:
            if not a["recorded"]:
                when = (f"no install recorded since {local(a['last_recorded_at'], now)}" if a["last_recorded_at"]
                        else "no install recorded")
                rows += (f'<div class="row"><div class="app">{e(a["name"])}</div><div class="what small">{e(when)}</div>'
                         f'<div><span class="pill unk">unknown</span></div></div>')
                continue
            prs = (f' · through #{a["prs"][-1]}' if a["prs"] else "")
            behind = (" · current with main" if not a["behind"] else
                      f' · <b>{len(a["behind"])} PR{"s" if len(a["behind"]) > 1 else ""} behind</b>: ' + ", ".join(f"#{p}" for p in a["behind"][:8])
                      + ("…" if len(a["behind"]) > 8 else ""))
            fresh = (f' · {ago(a["newest_wait_s"])} after merge' if a["newest_wait_s"] is not None else "")
            how = {"cable": "over the cable", "network": "over the network",
                   "ota_tapped": "over the air (offered then, tapped since)"}.get(a["how"], a["how"])
            if a["confirmed"] is True:
                pill = '<span class="pill ok">confirmed running</span>'
            elif a["confirmed"] is False:
                pill = '<span class="pill warn">recorded, not confirmed</span>'
            else:
                pill = '<span class="pill unk">not compared</span>'
            offer = (f'<div class="small">offered over the air: {e(a["offer"]["sha"][:8])} {e(local(a["offer"]["at"], now))},'
                     ' installed only when tapped</div>' if a["offer"] else "")
            rows += (f'<div class="row"><div class="app">{e(a["name"])}<div class="mono">{e(a["sha"][:8])}</div></div>'
                     f'<div class="what">installed {e(local(a["installed_at"], now))} {e(how)}{prs}{fresh}{behind}'
                     f'{offer}<div class="small">{e(a["check"] or "")} · <a href="{e(a["trace"])}">trace</a></div></div>'
                     f'<div>{pill}</div></div>')
        out.append(f'<section class="dev"><header><span>{e(d["label"])}</span><span class="small">last seen running: '
                   f'{e(seen)}</span></header>{rows}</section>')
    lt = "".join(
        f'<tr><td>{e(local(x["at"], now))}</td><td>{e(x["device"])}</td><td>{e(NAMES.get(x["app"], x["app"]))} '
        f'<span class="mono">{e(x["sha"][:8])}</span></td><td>{len(x["prs"])} PR{"s" if len(x["prs"]) > 1 else ""} '
        f'#{x["prs"][0]}{"–#" + str(x["prs"][-1]) if len(x["prs"]) > 1 else ""}</td>'
        f'<td class="n">{e(ago(min(x["waits_s"])))} – {e(ago(max(x["waits_s"])))}</td></tr>' for x in lead[:20])
    pr = "".join(f'<tr><td>{e(local(p["at"], now))}</td><td>{e(p["device"] or "")}</td><td>{e(NAMES.get(p["app"], p["app"]))}'
                 f'</td><td><span class="pill bad">{e(p["what"])}</span></td><td class="small">{e(str(p["why"] or ""))}</td></tr>'
                 for p in problems[:20]) or '<tr><td colspan="5" class="small">None recorded in the last 7 days.</td></tr>'
    med = (f'{head["median_merge_to_phone_min"]:.0f} min' if head["median_merge_to_phone_min"] is not None else "no installs")
    return f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>On my devices</title><style>
:root{{--bg:#f7f6f2;--card:#fff;--ink:#1c1b19;--mute:#6d6a63;--line:#e3e0d8;--ok:#1f7a4d;--okbg:#e3f3ea;--warn:#9a6200;--warnbg:#fff1d6;--bad:#b3261e;--badbg:#fde7e4;--unk:#5b5f6a;--unkbg:#eceef2;--link:#1558b0}}
@media (prefers-color-scheme: dark){{:root{{--bg:#151515;--card:#1f1f1f;--ink:#eee;--mute:#aaa;--line:#333;--okbg:#17321f;--ok:#7fd3a0;--warnbg:#3a2c0c;--warn:#f2c46b;--badbg:#3b1714;--bad:#ff9b8f;--unkbg:#2a2c30;--unk:#c2c6cf;--link:#7fb0ff}}}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--bg);color:var(--ink);font:15px/1.45 -apple-system,system-ui,sans-serif}}
main{{max-width:860px;margin:0 auto;padding:20px 16px 40px}}h1{{font-size:22px;margin:0 0 2px}}h2{{font-size:15px;margin:26px 0 8px;text-transform:uppercase;letter-spacing:.02em;color:var(--mute)}}
.sub,.small{{color:var(--mute);font-size:13px}}.verdict{{background:var(--card);border:1px solid var(--line);border-left:4px solid var(--warn);border-radius:8px;padding:12px 14px;margin:14px 0;font-size:16px}}
.dev{{background:var(--card);border:1px solid var(--line);border-radius:10px;margin:10px 0;overflow:hidden}}
.dev header{{display:flex;gap:12px;justify-content:space-between;align-items:baseline;padding:10px 14px;border-bottom:1px solid var(--line);font-weight:600}}
.row{{display:grid;grid-template-columns:150px 1fr auto;gap:10px;padding:10px 14px;border-bottom:1px solid var(--line);align-items:start}}.row:last-child{{border:0}}
.app{{font-weight:600}}.mono{{font:12.5px ui-monospace,Menlo,monospace;color:var(--mute)}}
.pill{{display:inline-block;border-radius:999px;padding:2px 9px;font-size:12px;font-weight:600;white-space:nowrap}}
.ok{{background:var(--okbg);color:var(--ok)}}.warn{{background:var(--warnbg);color:var(--warn)}}.bad{{background:var(--badbg);color:var(--bad)}}.unk{{background:var(--unkbg);color:var(--unk)}}
a{{color:var(--link);text-decoration:none}}table{{width:100%;border-collapse:collapse;background:var(--card);border:1px solid var(--line);border-radius:10px;overflow:hidden;font-size:14px}}
td,th{{padding:8px 12px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top}}th{{font-size:12px;color:var(--mute);font-weight:600}}.n{{text-align:right;white-space:nowrap}}
.scroll{{overflow-x:auto;max-width:100%}}.row>*{{min-width:0}}.what,.small,.verdict{{overflow-wrap:anywhere}}html,body{{overflow-x:hidden}}@media(max-width:560px){{.row{{grid-template-columns:1fr auto}}.row .what{{grid-column:1/-1;order:3}}}}
</style></head><body><main>
<h1>On my devices</h1><div class="sub">built {e(local(now, now))} · from the deploys ledger, each attempt, and each device's newest
session · <a href="pipeline-week.html">pipeline week</a></div>
<div class="verdict">{e(head["verdict"])}</div>
<h2>What is installed where</h2>{"".join(out)}
<h2>Merge to device, last 7 days · median to the phone {e(med)}</h2>
<div class="scroll"><table><tr><th>Installed</th><th>Device</th><th>Build</th><th>Brought</th><th class="n">Waited since merge</th></tr>
{lt or '<tr><td colspan="5" class="small">No installs in the last 7 days.</td></tr>'}</table></div>
<h2>Failed or unconfirmed, last 7 days</h2><div class="scroll"><table><tr><th>When</th><th>Device</th><th>App</th><th>What</th><th>Why</th></tr>{pr}</table></div>
<div class="small" style="margin-top:18px">Apps other than Grabber appear once BugKit's deploy-all records their installs; until
then a row says when one was last recorded. "Confirmed" means the app's own session named the build; only Grabber is
compared.</div></main></body></html>
"""


def main(argv):
    out = os.path.expanduser("~/tmp/agent/pipeline-week")
    now = time.time()
    it = iter(argv)
    for a in it:
        if a == "--out":
            out = next(it)
        elif a == "--now":
            now = float(next(it))
        else:
            raise SystemExit(__doc__)
    head, devices, lead, problems = build(now)
    os.makedirs(out, exist_ok=True)
    tile = dict(head, devices=[{"device": d["device"], "last_seen": d["last_seen"], "apps": [
        {k: a.get(k) for k in ("app", "name", "recorded", "sha", "installed_at", "how", "behind", "confirmed", "check", "runs_other", "offer",
                               "last_recorded_at")} for a in d["apps"]]} for d in devices],
        problems=problems[:10], lead=lead[:20])
    for name, text in (("devices.html", page(head, devices, lead, problems, now)), ("devices.json", json.dumps(tile, indent=1))):
        tmp = os.path.join(out, f".{name}.{os.getpid()}")
        with open(tmp, "w") as f:
            f.write(text)
        os.replace(tmp, os.path.join(out, name))
    print(f"devices-page: {head['verdict']} {out}/devices.html")
    return head


if __name__ == "__main__":
    main(sys.argv[1:])
