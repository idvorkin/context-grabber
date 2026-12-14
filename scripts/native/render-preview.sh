#!/usr/bin/env bash
# Story 1625 (bead context-grabber-7xme): render one SwiftUI #Preview to a PNG from the command line, through Xcode's own
# MCP tool service (`xcrun mcpbridge`, JSON-RPC over stdio), with no MCP client and no Xcode window.
# Usage: render-preview.sh <file.swift> [out.png] [preview-index]
#   <file.swift>  a source file under native/ (or a path relative to it) that holds a #Preview
#   out.png       where to copy the snapshot (default: no copy; the path of the picture is printed either way)
#   preview-index which #Preview in the file, counting from 0 (default 0)
# Environment: PREVIEW_DEVICE (default "iPad Pro 11-inch (M5)": no iPhone while the whiteboard rule stands),
#   PREVIEW_TIMEOUT seconds (default 600), PREVIEW_DRY_RUN=1 prints the JSON-RPC requests and stops (the script test).
# Needs, once per Mac (sudo, so Igor types it): headless mode on, `xcrun mcp-server allow-folder` for the checkout's
# folder (~/gits/context-grabber, ~/.treehouse) and `xcrun mcp-server approve <id>` for the caller. The caller Xcode
# sees is /usr/bin/timeout, which this script always puts in front of mcpbridge, so one approval covers every run.
# A cold render builds the app (35-105 s on the M5 Pro, depending on load); a warm one takes about half a second. A render runs in a
# build lane (scripts/native/build-lane.sh), since Xcode builds and boots a preview simulator for it.
set -euo pipefail

src=${1:?usage: render-preview.sh <file.swift> [out.png] [preview-index]}
out=${2:-}
index=${3:-0}
here=$(cd "$(dirname "$0")/../.." && pwd)
native="$here/native"
project="$native/GrabberNative.xcodeproj"

case "$src" in
  /*) abs=$src ;;
  native/*) abs="$here/$src" ;;
  *) abs="$native/$src" ;;
esac
[ -f "$abs" ] || { echo "render-preview: no such file: $abs" >&2; exit 2; }
case "$abs" in
  "$native"/*) rel=${abs#"$native"/} ;;
  *) echo "render-preview: $abs is not under $native" >&2; exit 2 ;;
esac
lane=()
if [ "${PREVIEW_DRY_RUN:-}" != 1 ]; then
  (cd "$native" && xcodegen --quiet --use-cache)
  [ -n "${BUILD_LANE:-}" ] || lane=("$here/scripts/native/build-lane.sh" run)
fi

exec ${lane[@]+"${lane[@]}"} python3 -I - "$project" "GrabberNative/$rel" "$index" "$out" "${PREVIEW_DEVICE:-iPad Pro 11-inch (M5)}" \
  "${PREVIEW_TIMEOUT:-600}" "${PREVIEW_DRY_RUN:-0}" "$here/scripts/native/sim-profiles/slim.json" "$abs" "$here/scripts/native" <<'PY'
import json, os, re, shutil, subprocess, sys, time

project, source, index, out, device, timeout, dry, slim_profile, source_file, scripts = sys.argv[1:11]
requests = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize",
     "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "render-preview", "version": "1"}}},
    {"jsonrpc": "2.0", "method": "notifications/initialized"},
    {"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": "XcodeOpenWorkspace", "arguments": {"path": project}}},
]
render = {"name": "RenderPreview", "arguments": {
    "sourceFilePath": source, "previewDefinitionIndexInFile": int(index), "timeout": int(timeout),
    "preferredRenderDestination": {"deviceModelName": device}}}
if dry == "1":
    for r in requests:
        print(json.dumps(r))
    print(json.dumps({"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": render}))
    sys.exit(0)

# /usr/bin/timeout is the approved caller; keep it the parent of mcpbridge.
bridge = subprocess.Popen(["/usr/bin/timeout", str(int(timeout) + 120), "xcrun", "mcpbridge"],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
closed = "render-preview: the bridge closed before answering (is headless mode on? `xcrun mcp-server status`)"

def send(message):
    try:
        bridge.stdin.write(json.dumps(message) + "\n")
        bridge.stdin.flush()
    except BrokenPipeError:
        sys.exit(closed)

def answer(ident):
    while True:
        line = bridge.stdout.readline()
        if not line:
            sys.exit(closed)
        try:
            message = json.loads(line)
        except ValueError:
            continue
        if message.get("id") == ident:
            return message

def text_of(message):
    return " ".join(c.get("text", "") for c in message.get("result", {}).get("content", []))

start = time.time()
for r in requests:
    send(r)
    if "id" in r:
        reply = answer(r["id"])
opened = reply.get("result", {})
if opened.get("isError"):
    sys.exit("render-preview: Xcode would not open the project: " + text_of(reply)
             + "\n(its folder may need `sudo xcrun mcp-server allow-folder`; pending ids: `xcrun mcp-server status`)")
workspace = (opened.get("structuredContent") or {}).get("workspaceIdentifier") or project
render["arguments"]["workspaceIdentifier"] = workspace

# Bead context-grabber-l4ly: asked for a file's later preview soon after another of its previews, Xcode can render the
# file's first one instead (the gallery's Gym "sets" came back as "rounds", 2026-12-14). Its snapshot is named for the
# preview it rendered, so a named preview's picture is checked against the name asked for and asked again, after a
# pause, until it matches.
def name_key(name):
    return re.sub(r"[^0-9a-z]+", " ", name.lower()).strip()

expected = ""
try:
    sys.path.insert(0, scripts)
    import previews
    with open(source_file, errors="replace") as f:
        found = previews.previews_in(*previews.swift_code(f.read()))
    names = [getattr(p, "name", p) for p in (found[0] if isinstance(found, tuple) else found)]
    expected = names[int(index)] if int(index) < len(names) else ""
except Exception:  # the check is a guard on the picture, never a reason not to render
    expected = ""

ident, tries = 3, 0
while True:
    send({"jsonrpc": "2.0", "id": ident, "method": "tools/call", "params": render})
    reply = answer(ident)
    ident += 1
    if "Waiting for packages to load" in text_of(reply) and time.time() - start < int(timeout):
        time.sleep(10)
        continue
    result = reply.get("result", {})
    snapshot = ((result.get("structuredContent") or {}).get("snapshot") or {}).get("path")
    if snapshot and expected and not result.get("isError"):
        got = re.sub(r" - \d{4}-\d{2}-\d{2} at .*$", "", os.path.splitext(os.path.basename(snapshot))[0])
        g, e = name_key(got), name_key(expected)
        if not g or not (e == g or e.startswith(g)):  # a long name's file may be cut short
            tries += 1
            if tries <= 4:
                print(f"render-preview: Xcode rendered \"{got}\" for \"{expected}\"; reopening the project and asking again",
                      file=sys.stderr)
                # Asking again in the same session returns the same stale picture: the workspace is closed and opened
                # again, which starts the file's preview session afresh.
                send({"jsonrpc": "2.0", "id": ident, "method": "tools/call",
                      "params": {"name": "XcodeCloseWorkspace", "arguments": {"workspaceIdentifier": workspace}}})
                answer(ident)
                ident += 1
                send({"jsonrpc": "2.0", "id": ident, "method": "tools/call", "params": requests[2]["params"]})
                reopened = answer(ident)
                ident += 1
                workspace = ((reopened.get("result") or {}).get("structuredContent") or {}).get("workspaceIdentifier") \
                    or workspace
                render["arguments"]["workspaceIdentifier"] = workspace
                time.sleep(2 * tries)
                continue
            bridge.stdin.close()
            bridge.terminate()
            sys.exit(f"render-preview: Xcode kept rendering \"{got}\" for preview {index}, \"{expected}\"")
    break
bridge.stdin.close()
bridge.terminate()

result = reply.get("result", {})
snapshot = ((result.get("structuredContent") or {}).get("snapshot") or {}).get("path")
if result.get("isError") or not snapshot:
    sys.exit("render-preview: no picture:\n" + text_of(reply)[:4000])
if out:
    shutil.copyfile(snapshot, out)
    snapshot = out
print(f"render-preview: {snapshot} ({time.time() - start:.1f} s)")

# Xcode manages the previews device set separately from the lane simulators. Apply the slim profile in place so Xcode
# keeps its booted destination and later renders can reuse it. See the render-preview section in docs/TESTING.md.
simslim = os.environ.get("SIMSLIM", "simslim")
if os.environ.get("SIM_SLIM", "1") != "0" and shutil.which(simslim):
    try:
        listed = json.loads(subprocess.run(["xcrun", "simctl", "--set", "previews", "list", "devices", "booted", "-j"],
                                           capture_output=True, text=True, timeout=60).stdout or "{}")
        for devices in listed.get("devices", {}).values():
            for d in devices:
                udid = d["udid"]
                ok = subprocess.run([simslim, "--set", "previews", "verify", udid, "--profile", slim_profile],
                                    capture_output=True, timeout=120).returncode == 0
                if not ok:
                    r = subprocess.run([simslim, "--set", "previews", "on", udid, "--profile", slim_profile,
                                        "--no-reboot"], capture_output=True, text=True, timeout=600)
                    print(f"render-preview: the previews simulator {udid} slimmed"
                          + ("" if r.returncode == 0 else f" (failed, left as it is: {r.stderr.strip()[-200:]})"))
    except (OSError, ValueError, subprocess.SubprocessError) as e:
        print(f"render-preview: the previews simulator left as it is ({e})")
PY
