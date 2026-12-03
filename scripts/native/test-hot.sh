#!/usr/bin/env bash
# Stories 1905-1909: the hot-reload commands run for real. The app's side is a log written here in its format; the build
# check runs on libraries linked both ways. No simulator.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit
sleeper=
trap '[ -z "$sleeper" ] || kill "$sleeper" 2>/dev/null; rm -rf "$tmp"' EXIT
fails=0
expect() { # <name> <exit wanted> <text wanted> <command…>
  local name=$1 want=$2 text=$3 code
  shift 3
  "$@" >"$tmp/out" 2>&1
  code=$?
  if [ "$code" = "$want" ] && grep -qF -- "$text" "$tmp/out"; then echo "ok   $name"; else
    echo "FAIL $name (exit $code, wanted $want and: $text)"
    sed 's/^/     /' "$tmp/out"
    fails=$((fails + 1))
  fi
}
hot() { HOT_ROOT=$tmp "$here/hot.py" "$@"; }
log=$tmp/native/Build/hot/app.log
view=$tmp/native/App/View.swift
mkdir -p "$tmp/native/App" "$tmp/native/Build/hot"
event() { echo "HOT {\"hot\":\"$1\",\"file\":\"${2:-}\",\"t\":$(python3 -c 'import time;print(time.time()+1)')}" >>"$log"; }
fresh() { # a running session built a minute ago, nothing edited since
  : >"$log"
  rm -f "$tmp"/native/App/*
  echo 'struct View {}' >"$view"
  touch -t 202601010000 "$view"
  [ -n "$sleeper" ] && kill -0 "$sleeper" 2>/dev/null || { sleep 300 & sleeper=$!; }
  python3 - "$sleeper" "$tmp/native/Build/hot/session.json" <<'PY'
import json, sys, time
json.dump({"pid": int(sys.argv[1]), "built": time.time() - 60, "known": ["native/App/View.swift"]}, open(sys.argv[2], "w"))
PY
}

expect "wait with no session" 2 "no session" hot wait
expect "start outside a build lane is refused" 2 "just hot" env -u BUILD_LANE HOT_ROOT="$tmp" "$here/hot.py" start
fresh
expect "wait with nothing edited" 2 "nothing has been edited" hot wait --timeout 1
fresh; touch "$view"
expect "wait runs out of time" 2 "not reloaded after 1 s: View.swift" hot wait --timeout 1
fresh; touch "$view"; event compiling View.swift; event compiled View.swift; event swapped
expect "swapped but not drawn is not done" 2 "not reloaded" hot wait --timeout 1
event drawn
expect "drawn" 0 '"reloaded": ["View.swift"]' hot wait --timeout 1
fresh; echo "HOT {\"hot\":\"compiling\",\"file\":\"View.swift\",\"t\":1}" >"$log"; event drawn; touch "$view"
expect "a reload from before the edit doesn't count" 2 "not reloaded" hot wait --timeout 1
fresh; touch "$view"; event compiling View.swift
echo "🔥 ❌ Compilation failed:" >>"$log"
echo "/x/View.swift:3:9: error: cannot find 'y' in scope" >>"$log"
event failed View.swift
expect "an edit that doesn't compile" 1 "/x/View.swift:3:9: error: cannot find 'y' in scope" hot wait --timeout 1
event compiling View.swift; event drawn
expect "and then one that does" 0 reloaded hot wait --timeout 1
fresh; touch "$view"; event compiling View.swift
echo "🔥 ⚠️ Size of a type changed over injection, this will likely fail" >>"$log"
expect "a class that grew needs a rebuild" 3 "View.swift needs a rebuild: Size of a type" hot wait --timeout 1
fresh; touch "$view"; event compiling View.swift; echo "🔥 ℹ️ No symbols replaced, have you added -Xlinker" >>"$log"; event drawn
expect "a swap that replaced nothing is not a reload" 3 "nothing in the running app was replaced" hot wait --timeout 1
fresh; echo 'struct New {}' >"$tmp/native/App/New.swift"
expect "a new file needs a rebuild" 3 "New.swift needs a rebuild" hot wait --timeout 1
fresh; touch "$view"; kill "$sleeper"; wait "$sleeper" 2>/dev/null
expect "a session that died" 2 "no session" hot wait --timeout 1
sleeper=; fresh
disown "$sleeper"
expect "stop ends the session" 0 stopped hot stop
if kill -0 "$sleeper" 2>/dev/null; then echo "FAIL stop left the session running"; fails=$((fails + 1)); else echo "ok   stop left nothing running"; fi
sleeper=
expect "stop with no session" 0 "no session" hot stop

# The check, on real libraries: sixty functions that call each other, linked plainly and for hot reload.
for i in $(seq 60); do echo "int f$i(int x) { return x > 9 ? x : f$((i % 60 + 1))(x + 1); }"; done >"$tmp/body.c"
{ for i in $(seq 60); do echo "int f$i(int);"; done; cat "$tmp/body.c"; } >"$tmp/lib.c"
mkdir -p "$tmp/plain.app" "$tmp/hot.app" "$tmp/lib.app" "$tmp/empty.app"
xcrun clang -O0 -dynamiclib "$tmp/lib.c" -o "$tmp/plain.app/App" &&
  xcrun clang -O0 -dynamiclib -Xlinker -interposable "$tmp/lib.c" -o "$tmp/hot.app/App" || exit 1
{ cat "$tmp/lib.c"; echo 'const char *name = "libHotShim";'; } >"$tmp/named.c"
xcrun clang -O0 -dynamiclib "$tmp/named.c" -o "$tmp/lib.app/App" || exit 1
plain() { hot check "$tmp/plain.app" && echo passed; }
expect "a plain build passes the check" 0 passed plain
expect "a build linked for hot reload fails it" 1 "linked for hot reload" hot check "$tmp/hot.app"
expect "a build carrying the library fails it" 1 "carries libHotShim" hot check "$tmp/plain.app" "$tmp/lib.app"
expect "an app with nothing to check fails it" 1 "no binary to check" hot check "$tmp/empty.app"
expect "a missing app fails it" 2 "check: no" hot check "$tmp/none.app"
[ "$fails" -eq 0 ] || { echo "$fails failed"; exit 1; }
