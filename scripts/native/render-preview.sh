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
  "${PREVIEW_TIMEOUT:-600}" "${PREVIEW_DRY_RUN:-0}" "$here/scripts/native/sim-profiles/slim.json" <<'PY'
import json, os, shutil, subprocess, sys, time

project, source, index, out, device, timeout, dry, slim_profile = sys.argv[1:9]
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

ident = 3
while True:
    send({"jsonrpc": "2.0", "id": ident, "method": "tools/call", "params": render})
    reply = answer(ident)
    if "Waiting for packages to load" in text_of(reply) and time.time() - start < int(timeout):
        time.sleep(10)
        ident += 1
        continue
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

# Bead context-grabber-iugn: Xcode boots its previews simulator stock (about 390 launchd jobs; load near 450 while it
# came up, 2026-12-13). Once it is up, it runs slim like the lanes' (story 1627): in place, no reboot, and the disables
# are stored, so its next boot comes up slim too. Measured on the iPad Pro 11-inch (M5): 388 jobs to 218, and the chat
# list, home tiles and a chart still render. Never fails the render; SIM_SLIM=0 leaves it stock.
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
