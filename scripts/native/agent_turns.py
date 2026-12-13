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
    """The shell commands in a Codex tool call: exec_command's cmd, or the cmd strings in an exec script."""
    text = payload.get("input") or payload.get("arguments") or ""
    try:
        args = json.loads(text)
        if isinstance(args, dict):
            cmd = args.get("cmd") or args.get("command")
            if isinstance(cmd, list):  # bead context-grabber-wj0u: one argv, not one command per element
                words = [str(w) for w in cmd]
                if len(words) >= 3 and os.path.basename(words[0]) in ("bash", "sh", "zsh") and words[1] in ("-c", "-lc"):
                    return words[2]
                return shlex.join(words)
            return cmd or ""
    except (TypeError, ValueError):
        pass
    found = re.findall(r'cmd\s*:\s*"((?:[^"\\]|\\.)*)"', text) + re.findall(r'\["[^"]*","((?:[^"\\]|\\.)*)"\]', text)
    out = []
    for f in found:  # the script's string literals, unescaped as JSON reads them (a "\\n" is a newline)
        try:
            out.append(json.loads(f'"{f}"'))
        except ValueError:
            out.append(f)
    return " ; ".join(out)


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


def codex_file_events(path):
    """A rollout's tool calls and results, [(t, "call"|"end", call id, label)], parsed once per process."""
    if path in _parsed:
        return _parsed[path]
    out = []
    for d in read_lines(path, ('"response_item"',)):
        p = d.get("payload")
        if d.get("type") != "response_item" or not isinstance(p, dict):
            continue
        t, kind, cid = ts(d.get("timestamp")), p.get("type"), p.get("call_id")
        if t is None or not cid:
            continue
        if kind in ("function_call", "custom_tool_call", "local_shell_call"):
            name = p.get("name") or "shell"
            shell = name in ("exec", "exec_command", "shell", "local_shell") or kind == "local_shell_call"
            out.append((t, "call", cid, label(name, codex_commands(p) if shell else "")))
        elif kind in ("function_call_output", "custom_tool_call_output", "local_shell_call_output"):
            out.append((t, "end", cid, None))
    _parsed[path] = out
    return out


def claude_file_events(path):
    if path in _parsed:
        return _parsed[path]
    out = []
    for d in read_lines(path, ('"tool_use"', '"tool_result"')):
        t = ts(d.get("timestamp"))
        content = (d.get("message") or {}).get("content") if isinstance(d.get("message"), dict) else None
        if t is None or not isinstance(content, list):
            continue
        for c in content:
            if not isinstance(c, dict):
                continue
            if d.get("type") == "assistant" and c.get("type") == "tool_use" and c.get("id"):
                name = c.get("name") or "tool"
                cmd = (c.get("input") or {}).get("command") if name == "Bash" else ""
                out.append((t, "call", c["id"], label(name, cmd if isinstance(cmd, str) else "")))
            elif d.get("type") == "user" and c.get("type") == "tool_result" and c.get("tool_use_id"):
                out.append((t, "end", c["tool_use_id"], None))
    _parsed[path] = out
    return out


def window(files, parse, t0, t1):
    calls, ends = {}, {}
    for path in files:
        for t, kind, cid, lab in parse(path):
            if t < t0 - 2 or t > t1 + 2:
                continue
            if kind == "call":
                calls[cid] = (t, lab)
            else:
                ends[cid] = t
    return [(t, ends.get(cid, t), lab) for cid, (t, lab) in calls.items()]


def codex_events(worktree, t0, t1):
    return window(codex_files(worktree), codex_file_events, t0, t1)


def claude_events(worktree, t0, t1):
    root = os.environ.get("CLAUDE_PROJECTS") or os.path.expanduser("~/.claude/projects")
    folder = os.path.join(root, re.sub(r"[^A-Za-z0-9]", "-", worktree))
    return window(glob.glob(os.path.join(folder, "*.jsonl")), claude_file_events, t0, t1)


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
