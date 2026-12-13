"""Stories 1952, 1959 (beads context-grabber-ctcr, -19i4): what an agent turn in a pipeline run did, from the agent's
own transcript.

turn_events(agent, worktree, t0, t1) -> a list of dicts in unix seconds, sorted by start:
  {"kind": "chat", start, end, model, n, input, output, cache_read, reasoning}: one model call, from the result it
      answered (or the turn's start) to its reply, with the tokens that reply used;
  {"kind": "tool", start, end, tool, word, exit, call_id}: one command (a codex exec script's commands one each, with
      the exit code its output reports), or one tool call; `word` is the program it ran, never its arguments. A codex
      command also has `result`: its output came back but recorded no exit code (story 1966). Codex's rollouts are under
CODEX_SESSIONS (~/.codex/sessions), matched by their working directory; Claude's under CLAUDE_PROJECTS
(~/.claude/projects), in the folder named for the working directory. Only events inside the turn's window count, so a
resumed session's earlier turns stay out. Missing or unreadable transcripts give no events.
"""

import datetime
import glob
import json
import os
import re
import shlex

PROGRAM = re.compile(r"^[a-z0-9_.][A-Za-z0-9._+-]{0,29}$")
PREFIX = {"env", "timeout", "time", "nice", "exec", "command", "then", "do", "if", "elif", "else", "while",
          "until", "!", "{"}
IGNORE = {"cd", "export", "set", "unset", "fi", "done", "for", "case", "esac", "true", "false", "echo", "printf",
          "sleep", "local", "read", "return", "exit", "shift", "}"}
SEPARATORS = set(";|&()\n")
HEREDOC = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_]\w*)\1")


def ts(value):
    try:
        return datetime.datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp()
    except (AttributeError, ValueError):
        return None


def without_heredocs(command):
    # Bead context-grabber-wj0u: a backslash-newline continues the command; read as a separator, the next argument
    # would be taken for a program.
    command = re.sub(r"\\\r?\n", " ", command)
    out, end = [], None
    for line in command.split("\n"):
        if end is not None:
            if line.strip() == end:
                end = None
            continue
        out.append(line)
        found = [m.group(2) for m in HEREDOC.finditer(line) if not line[max(m.start() - 1, 0):m.start()] == "<"]
        end = found[-1] if found else None
    return "\n".join(out)


def segments(command):
    """The command's simple commands as word lists, quotes respected; the first word alone if it can't be parsed."""
    lex = shlex.shlex(without_heredocs(command), posix=True, punctuation_chars=";|&()<>\n")
    lex.whitespace = " \t\r"
    lex.whitespace_split = True
    try:
        tokens = list(lex)
    except ValueError:
        return [command.split()[:1]]
    out, cur = [], []
    for tok in tokens:
        if tok and set(tok) <= SEPARATORS:
            out.append(cur)
            cur = []
        else:
            cur.append(tok)
    return out + [cur]


def programs(command):
    """The programs a shell command ran, by name: at most three, never their arguments."""
    out = []
    for words in segments(command or ""):
        while words and (words[0] in PREFIX or "=" in words[0] or words[0].isdigit()):
            words = words[2:] if words[0] == "timeout" else words[1:]
        if not words or words[0] in IGNORE:
            continue
        name = os.path.basename(words[0])
        if name in ("git", "just", "bd", "gh", "no-mistakes", "xcrun", "swift") and len(words) > 1 \
                and PROGRAM.match(words[1]) and not words[1].startswith("-"):
            name = f"{name} {words[1]}"
        if all(PROGRAM.match(p) for p in name.split(" ")) and name not in out:
            out.append(name)
    return out[:3]


def label(tool, command):
    progs = programs(command) if command else []
    return f"{tool}: {', '.join(progs)}" if progs else tool


def codex_commands(payload):
    """The shell commands in a Codex tool call, one string each: exec_command's cmd, or each cmd in an exec script."""
    text = payload.get("input") or payload.get("arguments") or ""
    try:
        args = json.loads(text)
        if isinstance(args, dict):
            cmd = args.get("cmd") or args.get("command")
            if isinstance(cmd, list):  # bead context-grabber-wj0u: one argv, not one command per element
                words = [str(w) for w in cmd]
                if len(words) >= 3 and os.path.basename(words[0]) in ("bash", "sh", "zsh") and words[1] in ("-c", "-lc"):
                    return [words[2]]
                return [shlex.join(words)]
            return [cmd] if cmd else []
    except (TypeError, ValueError):
        pass
    found = re.findall(r'cmd\s*:\s*"((?:[^"\\]|\\.)*)"', text) + re.findall(r'\["[^"]*","((?:[^"\\]|\\.)*)"\]', text)
    out = []
    for f in found:  # the script's string literals, unescaped as JSON reads them (a "\\n" is a newline)
        try:
            out.append(json.loads(f'"{f}"'))
        except ValueError:
            out.append(f)
    return out


def read_lines(path, needles):
    """The file's JSON lines that contain one of the needles (checked before parsing: transcripts run to megabytes)."""
    try:
        with open(path, errors="ignore") as f:
            for line in f:
                if not any(n in line for n in needles):
                    continue
                try:
                    yield json.loads(line)
                except ValueError:
                    continue
    except OSError:
        return


_codex_index = {}
_parsed = {}
CWD = re.compile(r'"cwd"\s*:\s*"((?:[^"\\]|\\.)*)"')
EXIT = re.compile(r'\\?"exit_code\\?"\s*:\s*(-?\d+)')
WALL = re.compile(r'\\?"wall_time_seconds\\?"\s*:\s*([0-9.eE+-]+)')
CLAUDE_EXIT = re.compile(r"Exit code (\d+)")


def codex_files(worktree):
    """Rollouts by working directory, read once per process: a backfill asks for every run's checkout."""
    root = os.environ.get("CODEX_SESSIONS") or os.path.expanduser("~/.codex/sessions")
    if root not in _codex_index:
        index = _codex_index[root] = {}
        for path in glob.glob(os.path.join(root, "**", "rollout-*.jsonl"), recursive=True):
            try:
                with open(path, errors="ignore") as f:
                    head = f.readline(65536)
            except OSError:
                continue
            m = CWD.search(head)
            if m:
                try:
                    index.setdefault(json.loads(f'"{m.group(1)}"'), []).append(path)
                except ValueError:
                    continue
    return _codex_index[root].get(worktree, [])


def output_text(p):
    out = p.get("output")
    if isinstance(out, list):
        return "\n".join(str(x.get("text", "")) for x in out if isinstance(x, dict))
    return out if isinstance(out, str) else json.dumps(out or "")


def codex_file_events(path):
    """A rollout's raw events, parsed once per process: ("model", t, name), ("call", t, id, commands, tool),
    ("end", t, id, exits, walls), ("usage", t, usage), ("reply", t)."""
    if path in _parsed:
        return _parsed[path]
    out = []
    for d in read_lines(path, ('"response_item"', '"turn_context"', '"token_usage_record"')):
        p = d.get("payload") if isinstance(d.get("payload"), dict) else {}
        t = ts(d.get("timestamp"))
        if t is None:
            continue
        if d.get("type") == "turn_context" and p.get("model"):
            out.append(("model", t, p["model"]))
        elif d.get("type") == "token_usage_record" and isinstance(p.get("usage"), dict):
            out.append(("usage", t, p["usage"]))
        elif d.get("type") == "response_item":
            kind, cid = p.get("type"), p.get("call_id")
            if kind in ("function_call", "custom_tool_call", "local_shell_call") and cid:
                name = p.get("name") or "shell"
                shell = name in ("exec", "exec_command", "shell", "local_shell") or kind == "local_shell_call"
                out.append(("call", t, cid, codex_commands(p) if shell else [], name))
            elif kind in ("function_call_output", "custom_tool_call_output", "local_shell_call_output") and cid:
                text = output_text(p)
                exits = [int(x) for x in EXIT.findall(text)]
                walls = []
                for w in WALL.findall(text):
                    try:
                        walls.append(float(w))
                    except ValueError:
                        walls.append(0.0)
                out.append(("end", t, cid, exits, walls))
            elif kind == "message" and p.get("role") == "assistant":
                out.append(("reply", t))
    _parsed[path] = out
    return out


def codex_turn(worktree, t0, t1):
    raw = sorted((e for path in codex_files(worktree) for e in codex_file_events(path)), key=lambda e: e[1])
    model = None
    for e in raw:
        if e[0] == "model" and e[1] <= t1 + 2:
            model = e[2]
    inside = [e for e in raw if t0 - 2 <= e[1] <= t1 + 2]
    ends = {e[2]: e for e in inside if e[0] == "end"}
    usage = [e for e in inside if e[0] == "usage"]
    out, anchor, n, used, prev = [], t0, 0, set(), None
    for e in inside:
        if e[0] == "model":
            model = e[2]
            continue
        parallel = e[0] == "call" and prev == "call"
        prev = e[0]
        if e[0] not in ("call", "reply"):
            continue
        if not parallel:
            n += 1
            u = next((x for x in usage if id(x) not in used and x[1] >= e[1] - 2), None)
            if u:
                used.add(id(u))
            uu = u[2] if u else {}
            out.append({"kind": "chat", "start": anchor, "end": e[1], "model": model, "n": n,
                        "input": uu.get("input_tokens"), "output": uu.get("output_tokens"),
                        "cache_read": uu.get("cached_input_tokens"), "reasoning": uu.get("reasoning_output_tokens")})
        if e[0] == "reply":
            anchor = e[1]
            continue
        _, t, cid, commands, tool = e
        end = ends.get(cid)
        t_end = end[1] if end else t
        exits, walls = (end[3], end[4]) if end else ([], [])
        if not commands:
            out.append({"kind": "tool", "start": t, "end": t_end, "tool": tool, "word": None, "call_id": cid,
                        "exit": exits[0] if len(exits) == 1 else None})
        for i, cmd in enumerate(commands):
            progs = programs(cmd)
            wall = walls[i] if i < len(walls) and len(walls) == len(commands) else None
            out.append({"kind": "tool", "start": t, "end": min(t + wall, t_end) if wall is not None else t_end,
                        "tool": tool, "word": progs[0] if progs else None, "words": progs, "call_id": f"{cid}:{i}",
                        "result": end is not None and not exits,
                        "exit": exits[i] if len(exits) == len(commands) else None})
        anchor = max(anchor, t_end)
    return out


def claude_file_events(path):
    """A transcript's raw events, parsed once per process: ("reply", t, message id, model, usage, [tool uses]),
    ("result", t, tool use id, exit)."""
    if path in _parsed:
        return _parsed[path]
    out = []
    for d in read_lines(path, ('"assistant"', '"tool_result"')):
        t = ts(d.get("timestamp"))
        m = d.get("message") if isinstance(d.get("message"), dict) else {}
        content = m.get("content")
        if t is None:
            continue
        if d.get("type") == "assistant":
            uses = []
            for c in content if isinstance(content, list) else []:
                if isinstance(c, dict) and c.get("type") == "tool_use" and c.get("id"):
                    name = c.get("name") or "tool"
                    cmd = (c.get("input") or {}).get("command") if name == "Bash" else ""
                    progs = programs(cmd) if isinstance(cmd, str) and cmd else []
                    uses.append((c["id"], name, progs))
            out.append(("reply", t, m.get("id"), m.get("model"), m.get("usage") or {}, uses))
        elif d.get("type") == "user" and isinstance(content, list):
            for c in content:
                if isinstance(c, dict) and c.get("type") == "tool_result" and c.get("tool_use_id"):
                    text = c.get("content")
                    text = text if isinstance(text, str) else json.dumps(text or "")
                    m2 = CLAUDE_EXIT.search(text[:200])
                    code = int(m2.group(1)) if m2 else (1 if c.get("is_error") else 0)
                    out.append(("result", t, c["tool_use_id"], code))
    _parsed[path] = out
    return out


def claude_turn(worktree, t0, t1):
    root = os.environ.get("CLAUDE_PROJECTS") or os.path.expanduser("~/.claude/projects")
    folder = os.path.join(root, re.sub(r"[^A-Za-z0-9]", "-", worktree))
    raw = sorted((e for path in glob.glob(os.path.join(folder, "*.jsonl")) for e in claude_file_events(path)),
                 key=lambda e: e[1])
    inside = [e for e in raw if t0 - 2 <= e[1] <= t1 + 2]
    results = {e[2]: e for e in inside if e[0] == "result"}
    replies = {}
    for e in inside:  # one model reply may be several lines (thinking, then text, then tool uses): one call
        if e[0] == "reply":
            r = replies.setdefault(e[2] or id(e), {"first": e[1], "last": e[1], "model": e[3], "usage": e[4], "uses": []})
            r["last"] = e[1]
            r["uses"] += e[5]
            r["usage"] = e[4] or r["usage"]
    out, anchor, n = [], t0, 0
    for r in sorted(replies.values(), key=lambda r: r["first"]):
        n += 1
        u = r["usage"]
        out.append({"kind": "chat", "start": anchor, "end": r["last"], "model": r["model"], "n": n,
                    "input": u.get("input_tokens"), "output": u.get("output_tokens"),
                    "cache_read": u.get("cache_read_input_tokens"), "reasoning": None})
        anchor = r["last"]
        for cid, name, progs in r["uses"]:
            res = results.get(cid)
            end = res[1] if res else r["last"]
            out.append({"kind": "tool", "start": r["last"], "end": end, "tool": name,
                        "word": progs[0] if progs else None, "words": progs, "call_id": cid,
                        "exit": res[3] if res else None})
            anchor = max(anchor, end)
    return out


def turn_events(agent, worktree, t0, t1):
    if not worktree:
        return []
    if agent == "codex":
        ev = codex_turn(worktree, t0, t1)
    elif agent == "claude":
        ev = claude_turn(worktree, t0, t1)
    else:
        return []
    for e in ev:  # inside the turn, and never ending before it starts
        e["start"] = min(max(e["start"], t0), t1)
        e["end"] = min(max(e["end"], e["start"]), t1)
    return sorted(ev, key=lambda e: (e["start"], e["kind"] != "chat"))
