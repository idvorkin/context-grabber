#!/usr/bin/env bash
# Host test for the device build's signing path (bug-kit#53): `just native-build-device` with fake xcodebuild, lockf,
# ioreg and caffeinate, and BugKit's real signing guard. Nothing signs, nothing takes the real lock.
#   1. unlocked, a clean build: the recipe passes, and the guard ran it (caffeinate held the display)
#   2. "No Accounts" in a build that still printed BUILD SUCCEEDED: the recipe fails with 78, so no install follows
#   3. the Mac locked: the guard waits, and the build does not start
#   4. the Mac locked with an App Store Connect key (bug-kit story 029): the guard signs with the key and builds at once
# Hermetic against the host's own key (bead context-grabber-of3e): every run has the guard's key lookup off
# (BUGKIT_ASC_KEY=0) and no ASC_* variables, so a Mac with ~/.config/bug-kit/asc-key.local still sees cases 1-3 as
# written; case 4 turns the lookup back on with a fake key of its own.
# Hermetic and safe to run several at once (#981): every run has its own fake device id, so the cleanup that ends the
# waiting guard can only reach this run's processes, never another copy's build (the pipeline's test step and an
# agent's `just test` often overlap).
set -uo pipefail
cd "$(dirname "$0")/../.."
guard_dir=""
for d in native/Build/SourcePackages/checkouts/bug-kit/scripts "${BUG_KIT:-$HOME/gits/bug-kit}/scripts"; do
  [ -x "$d/signing-guard.sh" ] && { guard_dir=$d; break; }
done
if [ -z "$guard_dir" ]; then
  echo "test-signing-guard: skipped, no BugKit signing-guard.sh (BugKit 0.3.3 resolves it at the next build)"
  exit 0
fi
guard_dir=$(cd "$guard_dir" && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cg-signing-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
device=fake-device-${tmp##*.}  # mktemp's random suffix: no other run's command lines carry it
fakes=$tmp/bin
mkdir -p "$fakes"
cat >"$fakes/xcodebuild" <<'F'
#!/usr/bin/env bash
# Like the real one, refuse -derivedDataPath without -scheme (the resolve step once forgot it).
case " $* " in *" -derivedDataPath "*) case " $* " in *" -scheme "*) ;; *)
  echo "xcodebuild: error: The flag -scheme, -testProductsPath, or -xctestrun is required when specifying -derivedDataPath." >&2
  exit 64 ;; esac ;; esac
case " $* " in *" -resolvePackageDependencies "*) exit 0 ;; esac
echo "xcodebuild $*" >>"$MARKS/build"
# The guard starts caffeinate in the background just before the build: wait for it to say so, so "held the display
# awake" is seen every time rather than racing a build that ends before caffeinate's first line (#981). Bead
# context-grabber-srvp: it comes, so the 300 s is a guard only a hang reaches, not a speed test (4ytu).
for _ in $(seq 3000); do [ -s "$MARKS/awake" ] && break; sleep 0.1; done
[ -n "${FAKE_NO_ACCOUNTS:-}" ] && echo "error: No Accounts: Add a new account in Accounts settings."
echo "** BUILD SUCCEEDED **"
F
cat >"$fakes/xcodegen" <<'F'
#!/usr/bin/env bash
exit 0
F
cat >"$fakes/lockf" <<'F'
#!/usr/bin/env bash
shift
exec "$@"
F
cat >"$fakes/ioreg" <<'F'
#!/usr/bin/env bash
echo "\"CGSSessionScreenIsLocked\"=${FAKE_LOCKED:-No}"
F
cat >"$fakes/caffeinate" <<'F'
#!/usr/bin/env bash
echo "caffeinate $*" >>"$MARKS/awake"
while kill -0 "${@: -1}" 2>/dev/null; do sleep 0.2; done
F
chmod +x "$fakes"/*
fail=0
run() {
  export MARKS=$tmp/marks/$1
  mkdir -p "$MARKS"
  shift
  # Story 1973: native-build-device's own key lookup (ASC_*, testflight.local, the main checkout's copy) must not
  # reach the unkeyed cases either: no local file, and a HOME of the run's own (a keyed build skips the lock wait).
  env -u ASC_KEY_ID -u ASC_ISSUER_ID -u ASC_KEY_PATH BUGKIT_ASC_KEY=0 TESTFLIGHT_LOCAL="$tmp/no-key.local" HOME="$tmp/home" \
    "$@" PATH="$fakes:$PATH" MARKS="$MARKS" DEVICE="$device" NATIVE_LOG_DIR="$tmp/logs" \
    just bugkit_scripts="$guard_dir" native-build-device >"$MARKS/out" 2>&1
}
check() {
  if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; sed 's/^/     /' "$MARKS/out"; fail=1; fi
}

run clean
status=$?
check "an unlocked clean build passes" '[ "$status" -eq 0 ]'
check "the guard held the display awake during it" '[ -s "$MARKS/awake" ] && grep -q -- "-d" "$MARKS/awake"'
check "the build ran once" '[ "$(wc -l <"$MARKS/build")" -eq 1 ]'

run noaccounts FAKE_NO_ACCOUNTS=1
status=$?
check "No Accounts fails the recipe with 78" '[ "$status" -eq 78 ]'

export MARKS=$tmp/marks/locked
mkdir -p "$MARKS"
(run locked FAKE_LOCKED=Yes) &
pid=$!
# Until the guard says it's waiting (a tenth of a second at a time), not a fixed 3 s. Bead context-grabber-srvp: up to
# 300 s, a guard only a hang reaches; the line comes, and under load it can take longer than the 10 s this once was.
for _ in $(seq 3000); do
  grep -q "Mac is locked; waiting" "$tmp/logs/build-device.log" 2>/dev/null && break
  kill -0 "$pid" 2>/dev/null || break
  sleep 0.1
done
sleep 1  # and a second of it, for "starts no build" to mean something
check "the guard is waiting for the Mac to unlock" 'grep -q "Mac is locked; waiting" "$tmp/logs/build-device.log"'
check "a locked Mac starts no build" '[ ! -e "$MARKS/build" ]'
# The waiting guard and its wrappers carry this run's fake device or its directory on their command lines.
pkill -f "id=$device" 2>/dev/null
pkill -f "$tmp" 2>/dev/null
kill "$pid" 2>/dev/null
wait "$pid" 2>/dev/null

# Case 4 only when the guard has the key lookup (bug-kit story 029); an older pinned guard has no BUGKIT_ASC_KEY.
# asc-key.sh refuses a key inside a Git checkout, so a TMPDIR inside one skips it too rather than wait out the lock.
if ! grep -q BUGKIT_ASC_KEY "$guard_dir/signing-guard.sh"; then
  echo "skip the keyed locked-Mac case: this BugKit guard predates story 029"
elif git -C "$tmp" rev-parse --git-dir >/dev/null 2>&1; then
  echo "skip the keyed locked-Mac case: $tmp is inside a Git checkout, where asc-key.sh refuses a key"
else
  key=$tmp/AuthKey_FAKE.p8  # outside any Git checkout, as asc-key.sh insists
  echo "not a real key" >"$key"
  run keyed FAKE_LOCKED=Yes BUGKIT_ASC_KEY=1 ASC_KEY_ID=FAKEKEYID ASC_ISSUER_ID=fake-issuer ASC_KEY_PATH="$key" HOME="$tmp/home"
  status=$?
  check "a locked Mac with a key builds at once" '[ "$status" -eq 0 ] && [ "$(wc -l <"$MARKS/build" 2>/dev/null)" -eq 1 ]'
  check "the build signs with that key" 'grep -q -- "-authenticationKeyID FAKEKEYID" "$MARKS/build"'
  check "the guard says it is using the key" 'grep -q "building with the App Store Connect key" "$tmp/logs/build-device.log"'
fi
exit $fail
