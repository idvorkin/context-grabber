#!/usr/bin/env python3
"""Story 1932 (bead context-grabber-w29m): what each UI test group needs its simulator to keep running.

scripts/native/sim-needs.txt holds one line per test group that needs a system service, or that shows a sign of one
and was reviewed as not needing it:
  <profile> <Class>        a UI test class
  <profile> @<group>       a named set: @smoke:<section> is one section of the launch smoke (sim-smoke.sh's
                           `want <section>`), @hot is hot reload (hot.py)
  slim:<service> <Class>   a class that shows <service>'s sign (a SIGNS key) and was reviewed as not needing it
each with a `# why`. <profile> is a file in scripts/native/sim-profiles/. A review waives only the service it names; a
bare `slim <Class>` is refused. A group with no line runs fully slim.

`profiles <group>…` prints the profiles those groups need, space-separated (slim when none), for sim-slim.sh. A smoke
group may name several sections as the smoke's SMOKE_ONLY does: `@smoke:timer,places`; `@smoke`, `@smoke:` and
`@smoke:all` are every section, `@smoke:none` none (bead context-grabber-c7wt). `--suite FILE` adds a suite script's
own classes, its `-only-testing:<Target>/<Class>` arguments (comments aside), to the groups.
`check` fails when a UI test class shows a sign of a service (SIGNS: the widget gallery, Health's access sheet, the
photo picker, iCloud) and none of its lines keeps that service, when a listed class or group is gone, or when a profile
is missing, isn't valid, names a service simslim doesn't know, or keeps something the kit (story 1627's keep-list,
what sim-slim.sh switches in place) doesn't. It can't see a service the app reaches with no sign in the test: those
were found by running every class fully slim.

Usage: sim-needs.py check|profiles [group…] [--list FILE] [--tests DIR] [--profiles DIR] [--smoke FILE] [--suite FILE]
"""
import argparse
import json
import pathlib
import re
import sys

# simslim 0.15's categories (`simslim profiles`).
CATEGORIES = {
    "widgets", "siri", "search", "icloud", "store", "pim", "web", "family", "health", "photos", "apps", "messaging",
    "connectivity", "telemetry", "mdm", "other",
}
# What a test that needs a service shows, in its code (comments aside).
SIGNS = {
    "widgets": ["\"Add Widget\"", "'Add Widget'"],
    "health": ["HealthSheet.", "\"Health Access\"", "UIA.Health"],
    "photos": ["PHPicker", "photoLibrary", "\"Photo Library\""],
    "icloud": ["CloudKit", "CKContainer", "\"iCloud\""],
}
OTHER_GROUPS = {"@hot"}


def smoke_sections(smoke):
    """The launch smoke's sections: each `want <section>` in sim-smoke.sh."""
    return sorted(set(re.findall(r"\bwant ([a-z][\w-]*)", code_sh(pathlib.Path(smoke).read_text()))))


def code_sh(src):
    """A shell script without its # comments."""
    return re.sub(r"(?m)(^|\s)#.*$", r"\1", src)


def suite_classes(suite):
    """A suite script's own classes: each `-only-testing:<Target>/<Class>` in it."""
    return sorted(set(re.findall(r"-only-testing:\w+/(\w+)", code_sh(pathlib.Path(suite).read_text()))))


def expand(groups, sections):
    """Groups with every smoke group as its sections' own groups."""
    out = set()
    for g in groups:
        if g == "@smoke" or g.startswith("@smoke:"):
            want = g.partition(":")[2]
            names = sections if want in ("", "all") else [w for w in want.split(",") if w and w != "none"]
            out.update(f"@smoke:{w}" for w in names)
        else:
            out.add(g)
    return out


def code(src):
    """The source without its // comments (a URL's // follows a colon, so it stays)."""
    return re.sub(r"(?m)(^|\s)//.*$", r"\1", src)


def classes(tests_dir):
    """Class -> its file's code, for every XCTestCase subclass in the UI tests."""
    out = {}
    for path in sorted(pathlib.Path(tests_dir).glob("*.swift")):
        src = code(path.read_text())
        for m in re.finditer(r"class (\w+)\s*:\s*XCTestCase", src):
            out[m.group(1)] = src
    return out


def read_list(path):
    entries = []
    for n, line in enumerate(pathlib.Path(path).read_text().splitlines(), 1):
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        parts = line.split()
        if len(parts) != 2:
            sys.exit(f"{path}:{n}: expected '<profile> <Class>' or '<profile> @<group>': {line}")
        entries.append((parts[0], parts[1], n))
    return entries


def load_profile(pdir, name):
    with open(pathlib.Path(pdir) / f"{name}.json") as f:
        return json.load(f)


def main():
    here = pathlib.Path(__file__).resolve().parent
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["check", "profiles"])
    ap.add_argument("groups", nargs="*")
    ap.add_argument("--list", default=str(here / "sim-needs.txt"))
    ap.add_argument("--tests", default=str(here.parent.parent / "native" / "UITests"))
    ap.add_argument("--profiles", default=str(here / "sim-profiles"))
    ap.add_argument("--smoke", default=str(here / "sim-smoke.sh"))
    ap.add_argument("--suite")
    a = ap.parse_args()
    entries = read_list(a.list)
    shown = pathlib.Path(a.list).name
    sections = smoke_sections(a.smoke)
    groups = OTHER_GROUPS | {f"@smoke:{w}" for w in sections}
    if a.cmd == "profiles":
        wanted = expand(a.groups + (suite_classes(a.suite) if a.suite else []), sections)
        names = sorted({p for p, g, _ in entries if g in wanted and not p.startswith("slim")})
        print(" ".join(names or ["slim"]))
        return 0

    bad = 0

    def fail(msg):
        nonlocal bad
        print(f"FAIL {msg}")
        bad = 1

    pdir = pathlib.Path(a.profiles)
    profiles = {}
    for path in sorted(pdir.glob("*.json")):
        try:
            p = json.loads(path.read_text())
        except ValueError as e:
            fail(f"{path}: not JSON: {e}")
            continue
        if set(p) - {"name", "description", "except", "keep"} or not isinstance(p.get("except"), list) \
                or not isinstance(p.get("keep"), list):
            fail(f"{path}: a simslim profile has name, description, an except list and a keep list only")
            continue
        for c in set(p["except"]) - CATEGORIES:
            fail(f"{path}: '{c}' is no simslim category")
        profiles[path.stem] = p
    for need in ("slim", "kit"):
        if need not in profiles:
            fail(f"{pdir}/{need}.json is missing")
    kit = profiles.get("kit", {"except": [], "keep": []})
    for name, p in profiles.items():
        extra = (set(p["except"]) - set(kit["except"])) | (set(p["keep"]) - set(kit["keep"]))
        if extra:
            fail(f"{pdir}/{name}.json keeps {', '.join(sorted(extra))}, which the kit doesn't: sim-slim.sh switches "
                 "in place only within the kit, so add it to kit.json too")
    if profiles.get("slim", {}).get("except") or profiles.get("slim", {}).get("keep"):
        fail(f"{pdir}/slim.json keeps something: it is the fully slim profile")

    every = classes(a.tests)
    kept = {}
    waived = {}
    for prof, group, n in entries:
        if prof == "slim":
            fail(f"{a.list}:{n}: a bare 'slim {group}' waives nothing: name the service reviewed, "
                 f"'slim:<service> {group}  # why', <service> one of {', '.join(sorted(SIGNS))}")
            continue
        if prof.startswith("slim:"):
            service = prof.split(":", 1)[1]
            if service not in SIGNS:
                fail(f"{a.list}:{n}: '{service}' is no service the check knows ({', '.join(sorted(SIGNS))})")
            elif group not in every:
                fail(f"{a.list}:{n}: {group} is no UI test class any more")
            else:
                waived.setdefault(group, set()).add(service)
            continue
        if prof not in profiles:
            fail(f"{a.list}:{n}: no profile '{prof}' in {pdir}")
            continue
        if group.startswith("@") and group not in groups:
            fail(f"{a.list}:{n}: {group} is no group: the groups are {', '.join(sorted(OTHER_GROUPS))} and "
                 f"@smoke:<section>, a section of the smoke ({', '.join(sections)})")
            continue
        if not group.startswith("@") and group not in every:
            fail(f"{a.list}:{n}: {group} is no UI test class any more")
            continue
        kept.setdefault(group, set()).update(profiles[prof]["except"])
    for cls, src in sorted(every.items()):
        for service, signs in SIGNS.items():
            hits = [s for s in signs if s in src]
            if hits and service not in kept.get(cls, set()) and service not in waived.get(cls, set()):
                fail(f"{cls} shows {hits[0]} ({service}) and {shown} keeps no {service} for it: list it as "
                     f"'<profile> {cls}  # why' with a profile that keeps {service}, or 'slim:{service} {cls}  # why' "
                     "if it doesn't need it")
    if not bad:
        need = sum(1 for p, _, _ in entries if not p.startswith("slim:"))
        print(f"ok   every UI test class that shows a service declares it ({need} need one, "
              f"{len(entries) - need} reviewed slim; the rest run fully slim)")
    return bad


if __name__ == "__main__":
    sys.exit(main())
