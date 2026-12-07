#!/usr/bin/env python3
"""Check story commit links against the commits reachable from HEAD.

A rebase can leave the old commit object in Git even though it is no longer in
the branch's history. The host check is documented in docs/TESTING.md.

A link to a commit a rebase replaced (story 1638, bead context-grabber-zisx) is
matched by patch-id to the one commit on the branch that carries the same
change. The check passes it with a note, and --fix rewrites the link to that
commit, which `just pre-merge` does on the branch before it merges, so a
pipeline rebase no longer costs a review round. A link with no such commit, or
more than one, still fails.

A Status line can also name a commit in plain text ("in c91a83f55 (bead ...)", bead context-grabber-fhb9). Such a
sha is renamed the same way when one branch commit carries its change; one with no such commit is left alone,
since main already carries plain shas from before this check and plain hex can't be told from a sha for sure.

Usage: story-commits.py [--rev REV] [--base REF] [--repo DIR] [--fix] [stories-dir]
  --rev REV  judge against REV's history (default HEAD)
  --base REF the branch's base, whose commits are never a replacement (default origin/main); when it
             doesn't resolve, no link is matched as replaced
  --repo DIR the repository to read history from (default: the one holding stories-dir)
  --fix      rewrite each replaced commit's links in place, printing each rewrite
  stories-dir defaults to docs/stories
"""

import argparse
import os
import re
import subprocess
import sys

LINK = re.compile(r"(github\.com/idvorkin/context-grabber/commit/)([0-9a-fA-F]{7,40})\b")
# A plain sha on a Status line: lowercase hex with a letter and a digit, not part of a word, path or id.
PLAIN = re.compile(r"(?<![-/\w])([0-9a-f]{7,40})(?![-\w])")
LINKED = re.compile(r"\[[^\]]*\]\([^)]*\)|https?://\S+")
STATUS = "**Status:**"


def plain_shas(line):
    """The plain-text shas on a Status line, outside its links."""
    if STATUS not in line:
        return []
    bare = LINKED.sub(" ", line)
    return list(dict.fromkeys(t for t in PLAIN.findall(bare) if re.search("[a-f]", t) and re.search("[0-9]", t)))


def git(*args, cwd, stdin=None, check=True):
    return subprocess.run(
        ["git", *args], cwd=cwd, input=stdin, capture_output=True, text=True, check=check
    ).stdout


def commit(ref, repo):
    out = subprocess.run(
        ["git", "rev-parse", "-q", "--verify", ref + "^{commit}"],
        cwd=repo, capture_output=True, text=True,
    )
    return out.stdout.strip() if out.returncode == 0 else None


def commits(tokens, repo):
    """Each token that names a commit, mapped to its full sha, in one git call."""
    tokens = list(dict.fromkeys(tokens))
    if not tokens:
        return {}
    out = git("cat-file", "--batch-check=%(objectname) %(objecttype)", cwd=repo,
              stdin="".join(t + "\n" for t in tokens), check=False).splitlines()
    return {t: o.split()[0] for t, o in zip(tokens, out) if o.endswith(" commit")}


def patch_ids(shas, repo):
    """The stable patch-id of each commit's change, in one pass; an empty commit or a merge has none."""
    shas = list(dict.fromkeys(shas))
    if not shas:
        return {}
    show = git("show", "--no-color", "--no-ext-diff", "--diff-merges=off", "--format=commit %H", *shas,
               cwd=repo, check=False)
    out = git("patch-id", "--stable", cwd=repo, stdin=show, check=False)
    return {c: p for p, c in (line.split() for line in out.splitlines())}


class Replacements:
    """Finds, for a sha not in the history, the one branch commit with the same patch-id."""

    def __init__(self, repo, rev, base):
        self.repo, self.rev, self.base, self.ids, self.pids = repo, rev, commit(base, repo), None, {}

    def _branch_ids(self):
        if self.ids is None:
            self.ids = {}
            if self.base is None:
                return self.ids
            branch = git("rev-list", "--no-merges", self.rev, "--not", self.base, cwd=self.repo).split()
            for sha, pid in patch_ids(branch, self.repo).items():
                self.ids.setdefault(pid, []).append(sha)
        return self.ids

    def prime(self, fulls):
        """Takes the patch-ids of these commits in one pass, for match()."""
        if self._branch_ids():
            self.pids.update(patch_ids([f for f in fulls if f not in self.pids], self.repo))

    def find(self, sha):
        full = commit(sha, self.repo)
        if full:
            self.prime([full])
        return self.match(full)

    def match(self, full):
        pid = self.pids.get(full)
        matches = self._branch_ids().get(pid, []) if pid else []
        return matches[0] if len(matches) == 1 else None


def main(argv):
    p = argparse.ArgumentParser(add_help=False)
    p.add_argument("--rev", default="HEAD")
    p.add_argument("--fix", action="store_true")
    p.add_argument("--repo")
    p.add_argument("--base", default="origin/main")
    p.add_argument("root", nargs="?", default="docs/stories")
    a = p.parse_args(argv)
    root = a.root
    repo = a.repo or git("rev-parse", "--show-toplevel", cwd=root).strip()
    shallow = git("rev-parse", "--is-shallow-repository", cwd=repo).strip() == "true"
    missing = (
        "which is not in this checkout's available history"
        if shallow
        else "which is not in this branch's history (a sha from before a rebase? name the commit as it is on the branch)"
    )
    by_prefix = {}
    for sha in git("rev-list", a.rev, cwd=repo).split():
        by_prefix.setdefault(sha[:7], []).append(sha)
    repl = Replacements(repo, a.rev, a.base)
    problems, notes = [], []
    links = 0

    def in_history(sha):
        return any(h.startswith(sha) for h in by_prefix.get(sha[:7], ()))

    files = {}
    for name in sorted(os.listdir(root)):
        if name.endswith(".md"):
            with open(os.path.join(root, name), encoding="utf-8") as f:
                files[name] = f.readlines()
    plain_commits = commits(
        (t for lines in files.values() for line in lines for t in plain_shas(line) if not in_history(t)), repo
    )
    repl.prime(plain_commits.values())
    for name, lines in files.items():
        path = os.path.join(root, name)
        changed = False
        for n, line in enumerate(lines, 1):
            for plain in plain_shas(line):
                if in_history(plain):
                    continue
                new = repl.match(plain_commits.get(plain))
                if new is None:
                    continue
                short = new[: len(plain)]
                notes.append(f"{name}:{n}: {plain} was rebased to {short} (plain text)")
                if a.fix:
                    line = re.sub(rf"(?<![-/\w]){plain}(?![-\w])", short, line)
                    lines[n - 1] = line
                    changed = True
            for prefix, linked_sha in LINK.findall(line):
                links += 1
                sha = linked_sha.lower()
                if in_history(sha):
                    continue
                new = repl.find(sha)
                if new is None:
                    problems.append(f"FAIL {name}:{n}: links commit {linked_sha}, {missing}")
                    continue
                short = new[: len(linked_sha)]
                notes.append(f"{name}:{n}: {linked_sha} was rebased to {short}")
                if a.fix:
                    line = line.replace(prefix + linked_sha, prefix + short)
                    line = line.replace(f"[{linked_sha}]", f"[{short}]")
                    lines[n - 1] = line
                    changed = True
        if changed:
            with open(path, "w", encoding="utf-8") as f:
                f.writelines(lines)
    for problem in problems:
        print(problem)
    for note in notes:
        print(("fixed " if a.fix else "note ") + note)
    if problems:
        if shallow:
            print(
                "story-commits: this clone is shallow. Fetch the full history (git fetch --unshallow) and rerun."
            )
        return 1
    tail = ""
    if notes and not a.fix:
        tail = f"; {len(notes)} name a commit a rebase replaced (just pre-merge renames them, or story-commits.py --fix)"
    print(f"story-commits: {links} commit links, every one in this branch's history{tail}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
