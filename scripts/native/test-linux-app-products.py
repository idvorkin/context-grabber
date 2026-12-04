#!/usr/bin/env python3
"""The Linux rung's app compile (scripts/native/test-linux.sh) writes its own package for the app, the widgets and the
share extension. Each target there must link every package product that native/project.yml gives it, or an import in
the app fails only on Linux (2026-12-04: BugKitTracing, then WatchRelayKit). This runs on the Mac too."""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TARGETS = ("GrabberNative", "GrabberWidgets", "GrabberShare")


def project_products():
    """Each target's package products in native/project.yml: `product:` when named, else the package's own name."""
    products, target, pending = {}, None, None
    for line in (ROOT / "native/project.yml").read_text().splitlines():
        if m := re.match(r"^  ([A-Za-z]+):\s*$", line):
            target = m.group(1) if m.group(1) in TARGETS else None
            pending = None
            continue
        if target is None:
            continue
        if m := re.match(r"^\s+- package: (\S+)", line):
            if pending:
                products[target].add(pending)
            pending = m.group(1)
            products.setdefault(target, set())
        elif (m := re.match(r"^\s+product: (\S+)", line)) and pending:
            products[target].add(m.group(1))
            pending = None
        elif re.match(r"^\s+- ", line) and pending:
            products[target].add(pending)
            pending = None
    if target and pending:
        products[target].add(pending)
    return products


def generated_products():
    """Each target's dependencies in the package test-linux.sh writes."""
    script = (ROOT / "scripts/native/test-linux.sh").read_text()
    out = {}
    for name in TARGETS:
        m = re.search(r'name: "%s",?\s*dependencies: \[(.*?)\]' % name, script, re.S)
        if not m:
            continue
        deps = m.group(1)
        out[name] = set(re.findall(r'\.product\(name: "([^"]+)"', deps)) | set(
            re.findall(r'(?<![\w(:] )"([A-Za-z]+)"(?=\s*,|\s*$)', re.sub(r"\.product\([^)]*\)", "", deps)))
    return out


def main():
    want, have = project_products(), generated_products()
    failed = False
    for name in TARGETS:
        missing = sorted(want.get(name, set()) - have.get(name, set()))
        if missing:
            failed = True
            print(f"FAIL {name}: native/project.yml links {', '.join(missing)}, the Linux app compile doesn't")
    if not failed:
        print("ok   the Linux app compile links every package product native/project.yml gives the app, widgets and share")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
