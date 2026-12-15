#!/usr/bin/env python3
"""Stories 1964, 1965 (bead context-grabber-t2ea): the pipeline week, a page and a tile's numbers from the gate's records.

Usage:
  pipeline-week.py [--out DIR] [--now UNIX] [--publish]
      Writes DIR/pipeline-week.html and DIR/pipeline-week.json (DIR: ~/tmp/agent/pipeline-week) for the seven days
      before now, from every repo in NO_MISTAKES_STATE (~/.no-mistakes/state.sqlite, read only). With --publish, copies
      both to the Cockpit's data folder, PIPELINE_WEEK_DEST (developer@c-5004:gits/igor2/cockpit-data/analytics), over
      scp. A copy that fails says so and exits 0.

Story 1984 (bead context-grabber-sgu4): it also builds "On my devices" (devices-page.py) into DIR first, shows its
median merge to phone as a tile with a link to it, and publishes devices.html and devices.json beside the week's.

Report definitions: docs/superpowers/specs/2026-12-13-pipeline-week-design.md.
Trace links follow the run reporter's naming so both tools point to the same trace.
"""

import html
import importlib.util
import json
import os
import statistics
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import span  # noqa: E402

VIEWER = "https://c-5004.squeaker-teeth.ts.net:8686/trace/"
KINDS = [("agents", "Agents working", "#257de0"), ("checks", "Checks and commands", "#f47230"),
         ("gates", "Parked at a gate", "#00b894"), ("merge", "Waiting for merge", "#f2a600"),
         ("stalled", "Stalled (asleep or hung)", "#ee7fac")]


def runs(since, until):
    rows = span.query("select r.id, r.branch, r.created_at, r.pr_url, r.intent, p.working_path, r.parked_ms,"
                      " (select completed_at from step_results s where s.run_id = r.id and s.step_name = 'ci')"
                      " from runs r join repos p on p.id = r.repo_id"
                      " where r.status = 'completed' and r.pr_state = 'merged'")
    out = []
    for rid, branch, created, pr_url, intent, repo_path, parked_ms, merged in rows:
        if not merged or not (since <= merged < until):
            continue
        out.append(split(rid, branch, created, merged, pr_url, intent, repo_path, parked_ms))
    return out


def split(rid, branch, created, merged, pr_url, intent, repo_path, parked_ms=None):
    parts = {k: 0.0 for k, _, _ in KINDS}
    steps = span.query("select id, step_name, started_at, completed_at from step_results where run_id = ?", (rid,))
    stepped = 0.0
    rounds_review = 0
    for sid_, name, s0, s1 in steps:
        if not s0 or not s1:
            continue
        rounds = span.query("select round, trigger_type, duration_ms, created_at from step_rounds"
                            " where step_result_id = ? order by round", (sid_,))
        turns = span.query("select round, started_at, completed_at, duration_ms from agent_invocations"
                           " where run_id = ? and step_name = ? order by started_at", (rid, name))
        if turns:
            s0 = min(s0, turns[0][1])
        if name == "review":
            rounds_review = len(rounds)
        if name == "ci":
            parts["merge"] += s1 - s0
            continue
        stepped += s1 - s0
        for _, t0, t1, active in turns:
            wall = max(0, t1 - t0)
            act = min(wall, (active if active is not None else wall * 1000) / 1000)
            parts["agents"] += act
            parts["stalled"] += wall - act
        first = {}
        for r, t0, _, _ in turns:
            first.setdefault(r, t0)
        for i, (rn, trig, rdur, rend) in enumerate(rounds):
            nxt = s1
            if i + 1 < len(rounds):
                nr = rounds[i + 1]
                nxt = None if nr[1] == "initial" else (first.get(nr[0]) or (nr[3] - nr[2] / 1000 if nr[2] else None))
            if nxt and rend and nxt > rend:
                parts["gates"] += nxt - rend
    parts["checks"] = max(0.0, stepped - parts["agents"] - parts["stalled"] - parts["gates"])
    repo = os.path.basename(repo_path.rstrip("/"))
    key = span.bead_for(branch, intent, repo_path) or f"{repo}:{branch}"
    pr = pr_url.rstrip("/").rsplit("/", 1)[-1] if pr_url else ""
    return {"run": rid, "repo": repo, "branch": branch, "pr": pr, "start": created, "merged": merged,
            "total": merged - created, "work": parts["agents"] + parts["checks"], "parts": parts,
            "rounds": rounds_review, "trace": VIEWER + span.trace_id(key)}


def codex_failures(since, until):
    rows = span.query("select exit_status from agent_invocations where agent = 'codex' and started_at >= ?"
                      " and started_at < ?", (since, until))
    return sum(1 for (e,) in rows if e != "ok"), len(rows)


def mins(s):
    return f"{round(s / 60)} min" if s < 5400 else f"{s / 3600:.1f} h"


def median(xs):
    return statistics.median(xs) if xs else 0


def build(now):
    week = runs(now - 7 * 86400, now)
    prev = runs(now - 14 * 86400, now - 7 * 86400)
    fails, codex = codex_failures(now - 7 * 86400, now)
    totals = [r["total"] for r in week]
    hours = {k: sum(r["parts"][k] for r in week) / 3600 for k, _, _ in KINDS}
    all_h = sum(hours.values()) or 1
    waiting = (hours["gates"] + hours["merge"] + hours["stalled"]) / all_h
    p90 = sorted(totals)[int(0.9 * (len(totals) - 1))] if totals else 0
    trend, fortnight = [], prev + week
    for d in range(13, -1, -1):
        a, b = now - (d + 1) * 86400, now - d * 86400
        day = [r for r in fortnight if a <= r["merged"] < b]
        if len(day) >= 5:
            trend.append({"day": time.strftime("%m-%d", time.localtime(a + 43200)), "n": len(day),
                          "total_min": round(median([r["total"] for r in day]) / 60, 1),
                          "work_min": round(median([r["work"] for r in day]) / 60, 1)})
    by_repo = {}
    for r in week:
        by_repo.setdefault(r["repo"], []).append(r["total"])
    head = {
        "generated_at": int(now), "week_start": int(now - 7 * 86400), "week_end": int(now),
        "merged": len(week), "merged_previous_week": len(prev), "repos": len(by_repo),
        "median_start_to_merge_min": round(median(totals) / 60, 1),
        "median_start_to_merge_previous_min": round(median([r["total"] for r in prev]) / 60, 1),
        "median_work_min": round(median([r["work"] for r in week]) / 60, 1),
        "slowest_tenth_hours": round(p90 / 3600, 2), "codex_failed": fails, "codex_calls": codex,
        "hours": {k: round(v, 1) for k, v in hours.items()}, "waiting_share": round(waiting, 3),
        "page": "pipeline-week.html",
    }
    return head, week, trend, by_repo


def bar(parts, width, height, total=None):
    total = total or sum(parts.values()) or 1
    x, out = 0.0, []
    for k, label, color in KINDS:
        w = width * parts.get(k, 0) / total
        if w < 0.5:
            continue
        out.append(f'<rect x="{x:.1f}" y="0" width="{max(w - 2, 1):.1f}" height="{height}" rx="3" fill="{color}">'
                   f'<title>{label}: {mins(parts[k])}</title></rect>')
        x += w
    return f'<svg viewBox="0 0 {width} {height}" width="100%" height="{height}" role="img">{"".join(out)}</svg>'


def page(head, week, trend, by_repo):
    e = html.escape
    hours = head["hours"]
    total_h = sum(hours.values())
    verdict = (f"A typical PR took {mins(head['median_start_to_merge_min'] * 60)}, of which "
               f"{mins(head['median_work_min'] * 60)} was work. Of {total_h:.0f} pipeline hours this week, "
               f"{head['waiting_share'] * 100:.0f}% was waiting: on a merge, at a gate, or on a sleeping Mac.")
    prev = head["median_start_to_merge_previous_min"]
    change = (f"{(head['median_start_to_merge_min'] - prev) / prev * 100:+.0f}% vs last week ({mins(prev * 60)})"
              if prev else "no runs last week")
    tiles = [("Median start to merge", mins(head["median_start_to_merge_min"] * 60), change),
             ("Median work", mins(head["median_work_min"] * 60), "agents plus checks, per PR"),
             ("Slowest tenth took over", mins(head["slowest_tenth_hours"] * 3600), f"{head['merged']} PRs merged"),
             ("Codex calls that failed", f"{head['codex_failed']} of {head['codex_calls']}", "each falls back to Claude")]
    phone = head.get("median_merge_to_phone_min")
    tiles.append(("Median merge to phone", mins(phone * 60) if phone is not None else "no installs",
                  '<a href="devices.html">On my devices</a>, last 7 days'))
    legend = "".join(f'<span class="lg"><i style="background:{c}"></i>{label}</span>' for _, label, c in KINDS)
    where = bar({k: v * 3600 for k, v in hours.items()}, 1000, 30)
    where_lab = " · ".join(f"{label} {hours[k]:.0f} h" for k, label, _ in KINDS)
    pts = ""
    if trend:
        top = max(max(t["total_min"] for t in trend), 1)
        n = len(trend)
        def line(key, color):
            xy = [(40 + (900 * i / max(n - 1, 1)), 170 - 160 * t[key] / top) for i, t in enumerate(trend)]
            dots = "".join(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="4" fill="{color}"><title>{trend[i]["day"]}: '
                           f'{trend[i][key]} min, {trend[i]["n"]} PRs</title></circle>' for i, (x, y) in enumerate(xy))
            return (f'<polyline points="{" ".join(f"{x:.0f},{y:.0f}" for x, y in xy)}" fill="none" stroke="{color}"'
                    f' stroke-width="2"/>{dots}')
        labels = "".join(f'<text x="{40 + 900 * i / max(n - 1, 1):.0f}" y="192" text-anchor="middle" class="ax">'
                         f'{t["day"]}</text>' for i, t in enumerate(trend))
        pts = (f'<svg viewBox="0 0 1000 200" width="100%" height="200">{line("total_min", "#257de0")}'
               f'{line("work_min", "#f47230")}{labels}<text x="8" y="14" class="ax">{top:.0f} min</text></svg>'
               '<div class="sub"><span class="lg"><i style="background:#257de0"></i>Start to merge</span><span class="lg">'
               '<i style="background:#f47230"></i>Work</span> Days with fewer than five merges are left out. The gap '
               'between the lines is waiting.</div>')
    else:
        pts = '<div class="sub">Fewer than five merges a day in the last 14 days.</div>'
    rows = ""
    for r in sorted(week, key=lambda r: -r["total"])[:10]:
        big = max(KINDS, key=lambda k: r["parts"][k[0]])
        rows += (f'<tr><td><a href="{e(r["trace"])}">{e(r["repo"])} #{e(r["pr"])}</a><div class="sub">{e(r["branch"])}'
                 f'</div></td><td class="n">{mins(r["total"])}</td><td class="n">{mins(r["work"])}</td>'
                 f'<td class="b">{bar(r["parts"], 360, 14, r["total"])}</td><td>{big[1]}: {mins(r["parts"][big[0]])}</td>'
                 f'<td class="n">{r["rounds"]}</td></tr>')
    repos = "".join(f'<tr><td>{e(k)}</td><td class="n">{len(v)}</td><td class="n">{mins(median(v))}</td></tr>'
                    for k, v in sorted(by_repo.items(), key=lambda kv: -len(kv[1])))
    span_dates = (time.strftime("%-d %b", time.localtime(head["week_start"])) + " – "
                  + time.strftime("%-d %b", time.localtime(head["week_end"])))
    return f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Pipeline week</title><style>
:root{{--bg:#f9f9f9;--card:#fff;--fg:#191919;--sub:#666;--line:#e6e6e6;--link:#1757ac}}
@media (prefers-color-scheme: dark){{:root{{--bg:#151515;--card:#1f1f1f;--fg:#eee;--sub:#aaa;--line:#333;--link:#7fb0ff}}}}
body{{font:14px/1.45 -apple-system,system-ui,sans-serif;color:var(--fg);background:var(--bg);margin:0;padding:20px 16px;max-width:1100px}}
h1{{font-size:22px;margin:0 0 2px}} h2{{font-size:15px;margin:0 0 10px}} .sub{{color:var(--sub);font-size:12px}}
.card{{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:14px 16px;margin-top:14px;overflow-x:auto}}
.tiles{{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px;margin-top:14px}}
.tile{{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:12px 14px}}
.big{{font-size:28px;font-weight:650}} .ax{{font-size:11px;fill:var(--sub)}}
table{{border-collapse:collapse;width:100%}} td,th{{padding:7px 8px;border-bottom:1px solid var(--line);text-align:left;font-size:13px}}
th{{color:var(--sub);font-weight:500;font-size:12px}} .n{{text-align:right;font-variant-numeric:tabular-nums}} td.b{{min-width:200px}}
a{{color:var(--link);text-decoration:none;font-weight:600}} .lg{{margin-right:14px;font-size:12px;color:var(--sub)}}
.lg i{{display:inline-block;width:10px;height:10px;border-radius:3px;margin-right:5px}} .verdict{{font-size:15px;margin-top:8px}}
</style></head><body>
<h1>Pipeline week · {span_dates}</h1><div class="sub">{head["merged"]} merged PRs across {head["repos"]} repos ·
previous week {head["merged_previous_week"]} · built {time.strftime("%Y-%m-%d %H:%M", time.localtime(head["generated_at"]))}</div>
<div class="verdict"><b>{e(verdict.split(". ")[0])}.</b> {e(". ".join(verdict.split(". ")[1:]))}</div>
<div class="tiles">{"".join(f'<div class="tile"><div class="sub">{a}</div><div class="big">{b}</div><div class="sub">{c}</div></div>' for a, b, c in tiles)}</div>
<div class="sub" style="margin-top:8px">What is installed on each device, and how long after its merge: <a href="devices.html">On my devices</a></div>
<div class="card"><h2>Where the {total_h:.0f} hours went</h2>{where}<div class="sub">{where_lab}</div></div>
<div class="card"><h2>Is it getting faster? Median minutes per merged PR, by day</h2>{pts}</div>
<div class="card"><h2>Slowest PRs this week · each opens its trace</h2><div style="margin-bottom:8px">{legend}</div>
<table><tr><th>PR</th><th class="n">Start to merge</th><th class="n">Work</th><th>Where it went</th><th>Biggest part</th><th class="n">Review rounds</th></tr>{rows}</table></div>
<div class="card"><h2>By repo</h2><table><tr><th>Repo</th><th class="n">Merged</th><th class="n">Median start to merge</th></tr>{repos}</table></div>
<div class="card"><h2>What this page cannot see</h2><div class="sub">Runs on other Macs; build lanes, simulator runs and installs
(those are in the trace viewer). "Stalled" is an agent call's clock time minus the gate's own active time: usually the Mac
asleep, sometimes a hung agent.</div></div>
</body></html>
"""


def main(argv):
    out = os.path.expanduser("~/tmp/agent/pipeline-week")
    now, publish = time.time(), False
    it = iter(argv)
    for a in it:
        if a == "--out":
            out = next(it)
        elif a == "--now":
            now = float(next(it))
        elif a == "--publish":
            publish = True
        else:
            raise SystemExit(__doc__)
    head, week, trend, by_repo = build(now)
    os.makedirs(out, exist_ok=True)
    head["median_merge_to_phone_min"] = None
    try:  # story 1984: the devices page first, so the week's tile has its number; its trouble never stops the week
        spec = importlib.util.spec_from_file_location("devices_page", os.path.join(HERE, "devices-page.py"))
        devices = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(devices)
        head["median_merge_to_phone_min"] = devices.main(["--out", out, "--now", str(now)])["median_merge_to_phone_min"]
    except Exception as err:  # noqa: BLE001
        print(f"pipeline-week: no devices page: {type(err).__name__}: {err}")
    for name, text in (("pipeline-week.html", page(head, week, trend, by_repo)),
                       ("pipeline-week.json", json.dumps(dict(head, trend=trend), indent=1))):
        tmp = os.path.join(out, f".{name}.{os.getpid()}")
        with open(tmp, "w") as f:
            f.write(text)
        os.replace(tmp, os.path.join(out, name))
    print(f"pipeline-week: {head['merged']} PRs, median {head['median_start_to_merge_min']} min to merge, "
          f"{head['median_work_min']} min work; {out}/pipeline-week.html")
    if publish:
        dest = os.environ.get("PIPELINE_WEEK_DEST", "developer@c-5004:gits/igor2/cockpit-data/analytics")
        host, _, folder = dest.partition(":")
        try:
            subprocess.run(["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", host, "mkdir", "-p", folder],
                           check=True, capture_output=True, timeout=30)
            subprocess.run(["scp", "-q", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10",
                            os.path.join(out, "pipeline-week.html"), os.path.join(out, "pipeline-week.json")]
                           + [os.path.join(out, n) for n in ("devices.html", "devices.json")
                              if os.path.exists(os.path.join(out, n))] + [f"{dest}/"], check=True, capture_output=True, timeout=60)
            print(f"pipeline-week: published to {dest}")
        except (OSError, subprocess.SubprocessError) as err:
            print(f"pipeline-week: not published to {dest}: {err}")


if __name__ == "__main__":
    main(sys.argv[1:])
