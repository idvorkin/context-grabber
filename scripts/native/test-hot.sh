#!/usr/bin/env bash
# Stories 1905-1909: the hot-reload commands run for real in a small checkout of their own. For wait, the app's side is a
# log written here in its format. For start and stop, Xcode, swift and the simulator are stand-ins that keep an installed
# app, its data and a running process. The build check runs on binaries linked here both ways. No simulator.
set -uo pipefail
# Bead context-grabber-19i4: no spans from this check's jobs to the real collector (empty is off; unset falls back).
export PIPELINE_TRACES=
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(cd "$(mktemp -d)" && pwd -P) || exit
owner='' session=''
cleanup() {
  [ -z "$owner" ] || kill "$owner" 2>/dev/null
  [ -z "$session" ] || kill "$session" 2>/dev/null
  [ ! -s "$tmp/sim/pid" ] || kill "$(cat "$tmp/sim/pid")" 2>/dev/null
  rm -rf "$tmp"
}
trap cleanup EXIT
fails=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }
truth() { # <name> <command…>
  local name=$1
  shift
  if "$@"; then ok "$name"; else bad "$name"; fi
}
expect() { # <name> <exit wanted> <text wanted> <command…>
  local name=$1 want=$2 text=$3 code
  shift 3
  "$@" >"$tmp/out" 2>&1
  code=$?
  if [ "$code" = "$want" ] && grep -qF -- "$text" "$tmp/out"; then ok "$name"; else
    echo "     exit $code, wanted $want and: $text"
    sed 's/^/     /' "$tmp/out"
    bad "$name"
  fi
}
repo=$tmp/repo
hot() { "$repo/scripts/native/hot.py" "$@"; }
dir=$repo/native/Build/hot
log=$dir/app.log
view=$repo/native/App/View.swift
mkdir -p "$repo/scripts/native" "$repo/native/App" "$dir"
echo 'name: GrabberNative' >"$repo/native/project.yml"
cp -f "$here/hot.py" "$here/xcodebuild-log.sh" "$here/smoke-lock.sh" "$here/own-child.sh" "$here/sim-lane.sh" "$repo/scripts/native/"

# --- wait ---
event() { echo "HOT {\"hot\":\"$1\",\"id\":$2,\"file\":\"${3:-}\",\"mtime\":$(python3 -c 'import os,sys; print(os.stat(sys.argv[1]).st_mtime_ns if sys.argv[1] else 0)' "${3:-}"),\"why\":\"${4:-}\",\"t\":5}" >>"$log"; }
hold() { # a session, up: its owner holds the lock
  python3 - "$dir/session.lock" <<'PY' &
import fcntl, sys, time
handle = open(sys.argv[1], "w")
fcntl.flock(handle, fcntl.LOCK_EX)
time.sleep(300)
PY
  owner=$!
  disown "$owner"
  until python3 -c 'import fcntl,sys
try: fcntl.flock(open(sys.argv[1],"w"), fcntl.LOCK_SH | fcntl.LOCK_NB)
except BlockingIOError: sys.exit(0)
sys.exit(1)' "$dir/session.lock"; do sleep 0.1; done
}
fresh() { # built a minute ago, nothing edited since
  : >"$log"
  rm -rf "$repo/native/App" "$repo/native/ContextCore"
  mkdir -p "$repo/native/App" "$repo/native/ContextCore/Sources/ContextCore" "$repo/native/ContextCore/Sources/BoardWasm"
  echo '// swift-tools-version:5.9' >"$repo/native/ContextCore/Package.swift"
  for f in "$view" "$repo/native/App/Same.swift" "$repo/native/ContextCore/Sources/ContextCore/Same.swift" \
    "$repo/native/ContextCore/Sources/BoardWasm/Web.swift"; do
    echo 'struct View {}' >"$f"
    touch -t 202601010000 "$f"
  done
  python3 - "$dir/session.json" <<'PY'
import json, sys, time
known = ["native/App/View.swift", "native/App/Same.swift", "native/ContextCore/Sources/ContextCore/Same.swift"]
json.dump({"pid": 0, "ready": True, "built": time.time_ns() - 60 * 10**9, "known": known}, open(sys.argv[1], "w"))
PY
}
# The wait's 30 seconds pass at once: python's clock jumps ahead each time it is read.
mkdir -p "$tmp/fast"
cat >"$tmp/fast/sitecustomize.py" <<'PY'
import time
real, reads = time.time, [0]
def hurried():
    reads[0] += 1
    return real() + reads[0] * 20
time.time = hurried
PY
hurried() { PYTHONPATH=$tmp/fast hot wait; }

expect "wait with no session" 2 "no session" hot wait
expect "start outside a build lane is refused" 2 "just hot" env -u BUILD_LANE "$repo/scripts/native/hot.py" start
fresh; hold
expect "wait with nothing edited" 2 "nothing has been edited" hot wait
touch "$view"
expect "wait runs out of time" 2 "not reloaded after 30 s: View.swift" hurried
event compiling 1 "$view"
expect "loaded but not displayed is not done" 2 "not reloaded" hurried
event drawn 1
expect "displayed" 0 '"reloaded": ["View.swift"]' hot wait
touch "$view"
expect "a save after the reload isn't in it" 2 "not reloaded" hurried
fresh; touch "$view"; event compiling 1 "$view"
{ echo "🔥 ❌ Compilation failed:"; echo "/x/View.swift:3:9: error: cannot find 'y' in scope"; } >>"$log"
event broken 1
expect "an edit that doesn't compile" 1 "/x/View.swift:3:9: error: cannot find 'y' in scope" hot wait
touch "$view"; event compiling 2 "$view"; event drawn 2
expect "and then one that does" 0 reloaded hot wait
fresh; touch "$view"; event compiling 1 "$view"; event refused 1 "" "a type's layout changed"
expect "a class that grew needs a rebuild" 3 "View.swift needs a rebuild: a type's layout changed" hot wait
fresh; touch "$view"; event compiling 1 "$view"; echo "🔥 ℹ️ No symbols replaced, have you added -Xlinker" >>"$log"; event drawn 1
expect "a swap that replaced nothing is not a reload" 3 "nothing in the running app was replaced" hot wait
app=$repo/native/App/Same.swift core=$repo/native/ContextCore/Sources/ContextCore/Same.swift
fresh; touch "$app" "$core"; event compiling 1 "$app"; event compiling 2 "$core"; event drawn 1; event drawn 2
expect "two files saved together, of one name, both reload" 0 '"reloaded": ["Same.swift", "Same.swift"]' hot wait
fresh; touch "$app" "$core"; event compiling 1 "$app"; event compiling 2 "$core"; event refused 2 "" "couldn't load"; event drawn 1
expect "one file's redraw doesn't hide another's failure" 3 "couldn't load" hot wait
fresh; touch "$app" "$core"; event compiling 1 "$app"; event compiling 2 "$core"; event drawn 1
expect "one file's redraw isn't the other's" 2 "not reloaded after 30 s: Same.swift" hurried
fresh; echo 'struct New {}' >"$repo/native/App/New.swift"
expect "a new file needs a rebuild" 3 "native/App/New.swift (new)" hot wait
fresh; rm -f "$app"
expect "a removed file needs a rebuild" 3 "native/App/Same.swift (removed)" hot wait
touch "$view"; event compiling 1 "$view"; event drawn 1
expect "a removed file needs one though its caller reloaded" 3 "native/App/Same.swift (removed)" hot wait
fresh; touch "$repo/native/ContextCore/Sources/BoardWasm/Web.swift"
expect "a file the app isn't built from doesn't count" 2 "nothing has been edited" hot wait
touch "$view"; kill "$owner"; owner=
expect "a session that died" 2 "no session" hot wait
rm -f "$dir/session.json"
expect "stop with no session" 0 "no session" hot stop

# --- start and stop ---
token=FAKETOKEN0123456789
bin=$tmp/bin sim=$tmp/sim
mkdir -p "$bin" "$sim/data/tmp"
# Bead context-grabber-c7wt: hot reload asks the needs list for its @hot group and boots with what it says.
printf '#!/bin/sh\necho "SIM_PROFILES=$SIM_PROFILES" >>"%s/boots"\nexit 0\n' "$tmp" >"$repo/scripts/native/sim-boot.sh"
printf '#!/bin/sh\necho "$*" >>"%s/needs"\necho kit\n' "$tmp" >"$repo/scripts/native/sim-needs.py"
chmod +x "$repo/scripts/native/sim-needs.py"
printf '#!/bin/sh\necho "iPhone 17"\n' >"$repo/scripts/native/build-lane.sh"
printf '#!/bin/sh\necho SIM-1\n' >"$repo/scripts/native/sim-udid.sh"
printf '#!/bin/sh\nexit 0\n' >"$bin/just"
cat >"$bin/swift" <<'S'
#!/bin/sh
mkdir -p "$SHIM_DIR" && : >"$SHIM_DIR/libHotShim.dylib" && echo "Build complete!"
S
# Xcode: a clean build logs a compile command for every source file, an incremental one only for those saved since.
cat >"$bin/xcodebuild" <<'S'
#!/bin/sh
[ "$1" = -version ] && { echo "Xcode ${XCODE:-27.0}"; exit; }
echo "X-Apple-GS-Token: $TOKEN; DSESSIONID=$TOKEN error: the account said no"
echo "X-Apple-GS-Token: $TOKEN error: on stderr" >&2
case $(cat "$SIM_STATE/build") in
  fail) exit 65 ;;
  hang) echo $$ >"$SIM_STATE/xcodebuild"; sleep 300 & echo $! >"$SIM_STATE/compiler"; wait ;;
esac
mkdir -p "$HOT_DIR/Logs/Build" "$HOT_DIR/Build/Products/Debug-iphonesimulator"
case " $* " in *" clean "*) echo clean >>"$SIM_STATE/builds"; since=/dev/null ;; *) echo incremental >>"$SIM_STATE/builds"; since=$SIM_STATE/last-build ;; esac
for f in $(find "$HOT_DIR/../../App" -name '*.swift'); do
  [ "$since" = /dev/null ] || [ "$f" -nt "$since" ] && echo "swift-frontend -frontend -c -primary-file $(cd "$(dirname "$f")" && pwd -P)/$(basename "$f") -o x.o"
done | gzip >"$HOT_DIR/Logs/Build/$(date +%s%N).xcactivitylog"
touch "$SIM_STATE/last-build"
cp -R "$SIM_STATE/hot.app" "$HOT_DIR/Build/Products/Debug-iphonesimulator/GrabberNative.app"
echo "** BUILD SUCCEEDED **"
S
cat >"$bin/xcrun" <<'S'
#!/usr/bin/env bash
[ "$1" = --sdk ] && { echo /sdk; exit; }
[ "$1" = simctl ] || exec /usr/bin/xcrun "$@"
shift
echo "$*" >>"$SIM_STATE/calls"
case $1 in
  get_app_container)
    [ "$4" != data ] || { echo "$SIM_STATE/data"; exit; }
    [ -d "$SIM_STATE/app" ] && echo "$SIM_STATE/app" ;;
  install) rm -rf "$SIM_STATE/app" && cp -R "$3" "$SIM_STATE/app" ;;
  launch)
    prev=; for a in "$@"; do [ "$prev" != -HotReloadingBuildLogsDir ] || echo "$a" >"$SIM_STATE/logs"; prev=$a; done
    sleep 300 >/dev/null 2>&1 & echo $! >"$SIM_STATE/pid"
    echo 'HOT {"hot":"ready"}' >>"${2#--stdout=}"
    echo "com.idvorkin.grabbernative: $(cat "$SIM_STATE/pid")" ;;
  terminate) [ ! -s "$SIM_STATE/pid" ] || kill "$(cat "$SIM_STATE/pid")" 2>/dev/null; exit 0 ;;
esac
S
chmod +x "$bin"/* "$repo"/scripts/native/*.sh
printf 'int f(int x){return x;} int h(int x){return f(x);}\n' >"$tmp/app.c"
mkdir -p "$sim/hot.app" "$tmp/normal.app"
/usr/bin/xcrun clang -O0 -dynamiclib "$tmp/app.c" -o "$tmp/normal.app/GrabberNative" &&
  /usr/bin/xcrun clang -O0 -dynamiclib -Xlinker -interposable "$tmp/app.c" -o "$sim/hot.app/GrabberNative" || exit 1
simulated() { env PATH="$bin:$PATH" BUILD_LANE=1 TOKEN="$token" SIM_STATE="$sim" HOT_DIR="$dir" SHIM_DIR="$dir/shim" "$@"; }
start() { # <how the build goes>
  echo "$1" >"$sim/build"
  simulated "$repo/scripts/native/hot.py" start >"$tmp/session" 2>&1 &
  session=$!
}
# Bead context-grabber-4ytu: these wait for something that comes, so the limit is a guard against a hang, not a speed
# test: a first session that took over 30 s under load (a simulator smoke alongside) failed with 30. A session that ends
# without saying ready is failed at once by session_ready, not left to the guard.
until_true() { local n=0; until "$@"; do n=$((n + 1)); [ $n -lt "${HOT_TEST_WAIT_TENTHS:-3000}" ] || return 1; sleep 0.1; done; }
ready_or_ended() { grep -q 'hot: ready' "$tmp/session" || ! kill -0 "$session" 2>/dev/null; }
session_ready() { until_true ready_or_ended && grep -q 'hot: ready' "$tmp/session"; }
gone() { ! kill -0 "$1" 2>/dev/null; }
leak_free() { ! grep -rqF "$token" "$dir" "$repo/native" "$tmp/session"; }
# shellcheck disable=SC2012
private() { local f; for f in "$dir/build.log" "$dir/shim-build.log" "$@"; do [ "$(stat -f %Lp "$f")" = 600 ] || return 1; done; }
reset_sim() { rm -rf "$sim/app" "$sim/pid" "$sim/calls" "$dir/normal"; [ -z "${1:-}" ] || cp -R "$1" "$sim/app"; echo kept >"$sim/data/journal"; : >"$sim/data/tmp/eval1.o"; }
put_back() { cmp -s "$sim/app/GrabberNative" "$tmp/normal.app/GrabberNative"; }
data_kept() { [ "$(cat "$sim/data/journal")" = kept ] && ! grep -qE '^(uninstall|erase)' "$sim/calls"; }

reset_sim "$tmp/normal.app"; start fail; wait "$session"; code=$?; session=
[ "$code" = 1 ] && ok "a failed build fails the start" || bad "a failed build fails the start ($code)"
truth "a failed build: the account's token is nowhere, on screen or on disk" leak_free
truth "a failed build: what was said about it is kept" grep -q 'the account said no' "$dir/build.log"
truth "a failed build: the logs are private" private
truth "a failed build: the app on the simulator is untouched" put_back

start hang
truth "the build is under way" until_true test -s "$sim/compiler"
truth "a build in progress: the token is nowhere" leak_free
expect "a second start is refused during the build" 2 "already up" simulated env BUILD_LANE=2 "$repo/scripts/native/hot.py" start
expect "wait during the build says it is starting" 2 "still starting" hot wait
expect "stop works during the build" 0 stopped simulated "$repo/scripts/native/hot.py" stop
wait "$session"; session=
truth "stop ended the build" gone "$(cat "$sim/xcodebuild")"
truth "and what the build had started" gone "$(cat "$sim/compiler")"
truth "a stopped build: the token is nowhere" leak_free
truth "a stopped build: the logs are private" private
truth "a stopped build: the app on the simulator is untouched" put_back

rm -f "$sim/compiler" "$sim/pid"; start good
truth "the app is launched" until_true test -s "$sim/pid"
expect "stop works while it warms up" 0 stopped simulated "$repo/scripts/native/hot.py" stop
wait "$session"; session=
truth "a warm-up stopped: the app has ended" gone "$(cat "$sim/pid")"
truth "a warm-up stopped: the normal app is back" put_back

reset_sim "$tmp/normal.app"; start good
truth "ready" session_ready
truth "up: the app's log is private" private "$log" "$log.err" "$dir/session.json"
truth "up: the hot app is on the simulator" cmp -s "$sim/app/GrabberNative" "$sim/hot.app/GrabberNative"
expect "a second start is refused while it is up" 2 "already up" simulated "$repo/scripts/native/hot.py" start
grep -qx "profiles @hot" "$tmp/needs" && grep -qx "SIM_PROFILES=kit" "$tmp/boots" &&
  ok "it boots the simulator with what the needs list says for @hot, the kit" ||
  bad "the simulator's profile: asked $(cat "$tmp/needs" 2>/dev/null), booted with $(cat "$tmp/boots" 2>/dev/null)"
expect "stop ends the session" 0 stopped simulated "$repo/scripts/native/hot.py" stop
wait "$session" && ok "the session ends well" || bad "the session ends well"
session=
truth "stopped: the app has ended" gone "$(cat "$sim/pid")"
truth "stopped: the normal app is back" put_back
truth "stopped: the simulator's data is kept" data_kept
truth "stopped: the hot library's scraps are gone" test ! -e "$sim/data/tmp/eval1.o"
truth "stopped: the token is nowhere" leak_free

start good
truth "ready again" session_ready
kill "$(cat "$sim/pid")"; wait "$session"; code=$?; session=
[ "$code" = 1 ] && ok "an app that ends by itself fails the session" || bad "an app that ends by itself fails the session ($code)"
truth "and the normal app is back" put_back

reset_sim; start good
truth "ready, with no app on the simulator before" session_ready
expect "stop with no normal app to put back says so" 1 "no normal app was on simulator SIM-1" simulated "$repo/scripts/native/hot.py" stop
wait "$session"; session=
truth "no normal app: the hot one has ended" gone "$(cat "$sim/pid")"
truth "no normal app: the simulator's data is kept" data_kept
expect "and stop keeps saying so" 1 "no normal app was on simulator SIM-1" simulated "$repo/scripts/native/hot.py" stop

# The reloader's search for a file's compile command (InjectionLite's LogParser at the pinned commit): the logs in the
# folder of the log it was given, newest first, the first holding " -primary-file <file> ".
command_for() {
  local logs
  logs=$(dirname "$(cat "$sim/logs")")
  (cd "$logs" && for l in $(ls -t ./*.xcactivitylog); do gunzip <"$l" | tr '\r' '\n' | grep -q " -primary-file $1 " && exit 0; done; exit 1)
}
session_once() { # <xcode version>
  : >"$sim/builds"
  reset_sim "$tmp/normal.app"
  echo good >"$sim/build"
  XCODE=$1 simulated "$repo/scripts/native/hot.py" start >"$tmp/session" 2>&1 &
  session=$!
  session_ready || return 1
  simulated "$repo/scripts/native/hot.py" stop >/dev/null 2>&1
  wait "$session"; session=
}
rm -rf "$dir/commands" "$dir/Logs"
untouched=$(cd "$repo/native/App" && pwd -P)/Same.swift saved=$(cd "$repo/native/App" && pwd -P)/View.swift
session_once 27.0 && [ "$(cat "$sim/builds")" = clean ] && ok "the first session builds clean" || bad "the first session builds clean ($(cat "$sim/builds"))"
truth "the kept logs are private" test "$(stat -f %Lp "$dir/commands")" = 700 -a "$(stat -f %Lp "$dir/commands/latest.xcactivitylog")" = 600
touch "$view"
session_once 27.0 && [ "$(cat "$sim/builds")" = incremental ] && ok "a second session builds incrementally" || bad "a second session builds incrementally ($(cat "$sim/builds"))"
truth "a second session: a file it didn't compile still has its command" command_for "$untouched"
truth "a second session: a file it did compile has its command" command_for "$saved"
rm -rf "$dir/Logs"
session_once 27.0
truth "Xcode's own logs gone: the kept full build's commands still serve" command_for "$untouched"
session_once 27.1 && [ "$(cat "$sim/builds")" = clean ] && ok "another Xcode builds clean again" || bad "another Xcode builds clean again ($(cat "$sim/builds"))"
truth "and only its own full build's log is kept" test "$(ls "$dir/commands" | grep -c '^full-')" = 1
echo 'struct View { var edited = 1 }' >"$view"
session_once 27.1 && [ "$(cat "$sim/builds")" = incremental ] && ok "an edit to a file's content builds incrementally" || bad "an edit to a file's content builds incrementally ($(cat "$sim/builds"))"
added=$repo/native/App/Added.swift
echo 'struct Added {}' >"$added"
session_once 27.1 && [ "$(cat "$sim/builds")" = clean ] && ok "a file added builds clean again" || bad "a file added builds clean again ($(cat "$sim/builds"))"
mv -f "$added" "$repo/native/App/Renamed.swift"
session_once 27.1 && [ "$(cat "$sim/builds")" = clean ] && ok "a file renamed builds clean again" || bad "a file renamed builds clean again ($(cat "$sim/builds"))"
rm -f "$repo/native/App/Renamed.swift"
session_once 27.1 && [ "$(cat "$sim/builds")" = clean ] && ok "a file removed builds clean again" || bad "a file removed builds clean again ($(cat "$sim/builds"))"
echo 'options: {}' >>"$repo/native/project.yml"
session_once 27.1 && [ "$(cat "$sim/builds")" = clean ] && ok "a project change builds clean again" || bad "a project change builds clean again ($(cat "$sim/builds"))"
session_once 27.1 && [ "$(cat "$sim/builds")" = incremental ] && ok "and then incrementally again" || bad "and then incrementally again ($(cat "$sim/builds"))"
# Bead context-grabber-bxdi: a file moved between ContextCore's modules changes only its manifest, not the file list.
echo '// ChatWireKit takes ChatDecisionTapGuard.swift' >>"$repo/native/ContextCore/Package.swift"
session_once 27.1 && [ "$(cat "$sim/builds")" = clean ] && ok "a move between ContextCore's modules builds clean again" || bad "a move between ContextCore's modules builds clean again ($(cat "$sim/builds"))"
session_once 27.1 && [ "$(cat "$sim/builds")" = incremental ] && ok "and then incrementally again after the move" || bad "and then incrementally again after the move ($(cat "$sim/builds"))"

# --- check ---
for i in 1 2 3 4 5; do echo "int f$i(int x) { return x > 9 ? x : $([ "$i" = 1 ] || echo "f$((i - 1))")(x + 1); }"; done >"$tmp/five.c"
cat >"$tmp/weak.cpp" <<'E'
extern "C" __attribute__((weak)) int w(void) { return 1; }
extern "C" int v(void) { return w(); }
E
printf '#import <Foundation/Foundation.h>\n@interface InjectionLite : NSObject\n@end\n@implementation InjectionLite\n@end\n' >"$tmp/lib.m"
echo 'const char *story = "InjectionLite GRABBER_HOT"; int main(void) { return 0; }' >"$tmp/words.c"
cc() { /usr/bin/xcrun clang -O0 "$@" || exit 1; }
mkdir -p "$tmp"/{plain,weak,words,hotlinked,library,linked,empty}.app "$tmp/plain.app/PlugIns/A.appex" "$tmp/hotlinked.app/PlugIns/A.appex"
cc -dynamiclib "$tmp/five.c" -o "$tmp/plain.app/PlugIns/A.appex/A"
cc "$tmp/words.c" -o "$tmp/plain.app/App"; cc "$tmp/words.c" -o "$tmp/hotlinked.app/App"
cc "$tmp/words.c" -o "$tmp/words.app/App"; cc "$tmp/words.c" -o "$tmp/library.app/App"
cc -dynamiclib "$tmp/weak.cpp" -o "$tmp/weak.app/App"
cc -dynamiclib -Xlinker -interposable "$tmp/five.c" -o "$tmp/hotlinked.app/PlugIns/A.appex/A"
cc -dynamiclib -framework Foundation -install_name @rpath/Renamed.dylib "$tmp/lib.m" -o "$tmp/library.app/Renamed.dylib"
cc -dynamiclib -framework Foundation -install_name @rpath/libHotShim.dylib "$tmp/lib.m" -o "$tmp/libHotShim.dylib"
cc "$tmp/words.c" "$tmp/libHotShim.dylib" -o "$tmp/linked.app/App"
passes() { hot check "$@" && echo passed; }
packed() { # <app> <ipa>
  rm -rf "$tmp/Payload" "$2"
  mkdir "$tmp/Payload" && cp -R "$1" "$tmp/Payload/GrabberNative.app" && (cd "$tmp" && zip -qr "$2" Payload)
}
archived() { rm -rf "$2" && mkdir -p "$2/Products/Applications" && cp -R "$1" "$2/Products/Applications/GrabberNative.app"; }
expect "a plain app and its extension pass" 0 passed passes "$tmp/plain.app"
expect "a weak function passes" 0 passed passes "$tmp/weak.app"
expect "naming the library in text passes" 0 passed passes "$tmp/words.app"
expect "a five-function extension linked for hot reload fails" 1 "linked for hot reload" hot check "$tmp/hotlinked.app"
expect "an app holding the library under another name fails" 1 "carries the hot library" hot check "$tmp/library.app"
expect "an app linked to the library fails" 1 "carries the hot library" hot check "$tmp/linked.app"
packed "$tmp/plain.app" "$tmp/plain.ipa"; packed "$tmp/hotlinked.app" "$tmp/hot.ipa"
expect "a plain .ipa passes" 0 passed passes "$tmp/plain.ipa"
expect "a hot-linked extension inside an .ipa fails" 1 "linked for hot reload" hot check "$tmp/hot.ipa"
archived "$tmp/plain.app" "$tmp/plain.xcarchive"; archived "$tmp/library.app" "$tmp/hot.xcarchive"
expect "a plain archive passes" 0 passed passes "$tmp/plain.xcarchive"
expect "an archive holding the library fails" 1 "carries the hot library" hot check "$tmp/hot.xcarchive"
mkdir -p "$tmp/none.xcarchive" "$tmp/broken.app"; echo not-a-zip >"$tmp/bad.ipa"
cp -R "$tmp/plain.app" "$tmp/locked.app"; chmod 000 "$tmp/locked.app/App"
head -c 40 "$tmp/plain.app/App" >"$tmp/broken.app/App"
expect "an archive with no app fails" 1 "no app in it" hot check "$tmp/none.xcarchive"
expect "an app with nothing to check fails" 1 "no binary to check" hot check "$tmp/empty.app"
expect "a missing app fails" 1 "FAIL hot check" hot check "$tmp/none.app"
expect "an unreadable package fails" 1 "can't be read" hot check "$tmp/bad.ipa"
expect "an unreadable file fails" 1 "can't be read" hot check "$tmp/locked.app"
expect "a broken binary fails" 1 "can't be read" hot check "$tmp/broken.app"
[ "$fails" -eq 0 ] || { echo "$fails failed"; exit 1; }
