"""Story 1952 (bead context-grabber-ctcr): what an agent turn in a pipeline run did, from the agent's own transcript.

turn_events(agent, worktree, t0, t1) -> [(start, end, label)] in unix seconds: each tool call from its call to its
result, labelled by the tool and, for a shell, the programs it ran (never the command line). Codex's rollouts are under
CODEX_SESSIONS (~/.codex/sessions), matched by their working directory; Claude's under CLAUDE_PROJECTS
(~/.claude/projects), in the folder named for the working directory. Only events inside the turn's window count, so a
resumed session's earlier turns stay out. Missing or unreadable transcripts give no events.
"""

import datetime
import glob
import json
import os
import re

PROGRAM = re.compile(r"^[a-z0-9_.][A-Za-z0-9._+-]{0,29}$")
SKIP = {"cd", "export", "set", "env", "timeout", "time", "nice", "sudo", "then", "do", "if", "else", "fi", "done",
        "for", "while", "true", "echo", "printf", "sleep", "local", "{", "}", "(", ")"}


def ts(value):
    try:
        return datetime.datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp()
    except (AttributeError, ValueError):
        return None


def programs(command):
    """The programs a shell command ran, by name: at most three, never their arguments."""
    out = []
    for seg in re.split(r"&&|\|\||[;|\n]", command or ""):
        words = seg.strip().split()
        while words and (words[0] in SKIP or "=" in words[0] or words[0].isdigit()):
            words = words[2:] if words[0] in ("cd", "timeout") else words[1:]
        if not words:
            continue
        name = os.path.basename(words[0].strip("'\"()"))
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
    """The shell commands in a Codex tool call: exec_command's cmd, or the cmd strings in an exec script."""
    text = payload.get("input") or payload.get("arguments") or ""
    try:
        args = json.loads(text)
        if isinstance(args, dict):
            cmd = args.get("cmd") or args.get("command")
            return " ; ".join(cmd) if isinstance(cmd, list) else (cmd or "")
    except (TypeError, ValueError):
        pass
    found = re.findall(r'cmd\s*:\s*"((?:[^"\\]|\\.)*)"', text) + re.findall(r'\["[^"]*","((?:[^"\\]|\\.)*)"\]', text)
    return " ; ".join(found)


def read_lines(path):
    try:
        with open(path, errors="ignore") as f:
            for line in f:
                try:
                    yield json.loads(line)
                except ValueError:
                    continue
    except OSError:
        return


def codex_files(worktree):
    root = os.environ.get("CODEX_SESSIONS") or os.path.expanduser("~/.codex/sessions")
    out = []
    for path in glob.glob(os.path.join(root, "**", "rollout-*.jsonl"), recursive=True):
        try:
            with open(path, errors="ignore") as f:
                first = json.loads(f.readline() or "{}")
        except (OSError, ValueError):
            continue
        if (first.get("payload") or {}).get("cwd") == worktree:
            out.append(path)
    return out


_codex_cache = {}


def codex_events(worktree, t0, t1):
    if worktree not in _codex_cache:
        _codex_cache[worktree] = codex_files(worktree)
    calls, ends = {}, {}
    for path in _codex_cache[worktree]:
        for d in read_lines(path):
            p = d.get("payload")
            if d.get("type") != "response_item" or not isinstance(p, dict):
                continue
            t = ts(d.get("timestamp"))
            if t is None or t < t0 - 2 or t > t1 + 2:
                continue
            kind, cid = p.get("type"), p.get("call_id")
            if kind in ("function_call", "custom_tool_call", "local_shell_call") and cid:
                name = p.get("name") or "shell"
                shell = name in ("exec", "exec_command", "shell", "local_shell") or kind == "local_shell_call"
                calls[cid] = (t, label(name, codex_commands(p) if shell else ""))
            elif kind in ("function_call_output", "custom_tool_call_output", "local_shell_call_output") and cid:
                ends[cid] = t
    return [(t, ends.get(cid, t), lab) for cid, (t, lab) in calls.items()]


def claude_events(worktree, t0, t1):
    root = os.environ.get("CLAUDE_PROJECTS") or os.path.expanduser("~/.claude/projects")
    folder = os.path.join(root, re.sub(r"[^A-Za-z0-9]", "-", worktree))
    calls, ends = {}, {}
    for path in glob.glob(os.path.join(folder, "*.jsonl")):
        for d in read_lines(path):
            t = ts(d.get("timestamp"))
            if t is None or t < t0 - 2 or t > t1 + 2:
                continue
            content = (d.get("message") or {}).get("content") if isinstance(d.get("message"), dict) else None
            if not isinstance(content, list):
                continue
            for c in content:
                if not isinstance(c, dict):
                    continue
                if d.get("type") == "assistant" and c.get("type") == "tool_use" and c.get("id"):
                    name = c.get("name") or "tool"
                    cmd = (c.get("input") or {}).get("command") if name == "Bash" else ""
                    calls[c["id"]] = (t, label(name, cmd if isinstance(cmd, str) else ""))
                elif d.get("type") == "user" and c.get("type") == "tool_result" and c.get("tool_use_id"):
                    ends[c["tool_use_id"]] = t
    return [(t, ends.get(cid, t), lab) for cid, (t, lab) in calls.items()]


def turn_events(agent, worktree, t0, t1):
    if not worktree:
        return []
    if agent == "codex":
        ev = codex_events(worktree, t0, t1)
    elif agent == "claude":
        ev = claude_events(worktree, t0, t1)
    else:
        return []
    return sorted((max(a, t0), min(max(b, a), t1), lab) for a, b, lab in ev)
