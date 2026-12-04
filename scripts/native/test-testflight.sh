#!/usr/bin/env bash
# Stories 1012, 1013 (#1012): what `just testflight` refuses before it spends a build, and its plan, from the real
# script's --dry-run in a throwaway repository (nothing is built or signed).
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fails=0
ok() { echo "ok   $1"; }
bad() {
  echo "FAIL $1"
  fails=$((fails + 1))
}
repo=$tmp/repo
mkdir -p "$repo/scripts/native" "$repo/native" "$tmp/keys"
cp -f "$here/testflight.sh" "$here/asc-key.sh" "$here/hot.py" "$repo/scripts/native/"
printf 'settings:\n  base:\n    DEVELOPMENT_TEAM: TEAM\n    MARKETING_VERSION: "2.0.0"\n' >"$repo/native/project.yml"
(
  cd "$repo" || exit 1
  git init -q && git add -A && git -c user.name=t -c user.email=t@t commit -qm one && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m two
) || exit 1
echo key >"$tmp/keys/AuthKey_T.p8"
out=$tmp/out

# Runs the script's dry run: VAR=value words, then -- and the script's own arguments. The key's three are cleared first.
dry() {
  local vars=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do
    vars+=("$1")
    shift
  done
  [ $# -gt 0 ] && shift
  env -u ASC_KEY_ID -u ASC_ISSUER_ID -u ASC_KEY_PATH -u BUILD_NUMBER TESTFLIGHT_LOCAL="$tmp/none" ${vars[@]+"${vars[@]}"} \
    "$repo/scripts/native/testflight.sh" --dry-run "$@" >"$out" 2>&1
}
expect() { # <exit> <name> <exit wanted> <text wanted>
  local code=$1 name=$2 want=$3 text=$4
  if [ "$code" = "$want" ] && grep -qF -- "$text" "$out"; then ok "$name"; else
    echo "     exit $code, wanted $want and: $text"
    sed 's/^/     /' "$out"
    bad "$name"
  fi
}

dry
expect $? "no key: stops, naming all three" 78 "ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH not set"
dry ASC_KEY_ID=K ASC_ISSUER_ID=I
expect $? "no key file: names the one missing" 78 "ASC_KEY_PATH not set"
dry ASC_KEY_ID=K ASC_ISSUER_ID=I ASC_KEY_PATH="$tmp/keys/nothing.p8"
expect $? "a key path that names nothing" 78 "names no readable file"
echo key >"$repo/AuthKey_T.p8"
dry ASC_KEY_ID=K ASC_ISSUER_ID=I ASC_KEY_PATH="$repo/AuthKey_T.p8" -- --allow-dirty
expect $? "a key file inside the checkout is refused" 78 "inside the repository"
rm -f "$repo/AuthKey_T.p8"

printf 'ASC_KEY_ID=KEYID123\nASC_ISSUER_ID="ISSUER456"\nASC_KEY_PATH=%s\n' "$tmp/keys/AuthKey_T.p8" >"$tmp/local"
env -u ASC_KEY_ID -u ASC_ISSUER_ID -u ASC_KEY_PATH -u BUILD_NUMBER TESTFLIGHT_LOCAL="$tmp/local" \
  "$repo/scripts/native/testflight.sh" --dry-run >"$out" 2>&1
expect $? "the key from the ignored local file: the plan" 0 "upload:  with the App Store Connect key"
grep -qF "testflight: 2.0.0 (2) from" "$out" && ok "the build number is the commit count" || bad "the build number is the commit count"
grep -qE "KEYID123|ISSUER456|AuthKey_T" "$out" && bad "the key's ids and path are never printed" || ok "the key's ids and path are never printed"

dry -- --export-only
expect $? "export only: no key needed" 0 ", export only"
expect 0 "export only, no key: provisioning uses Xcode's Apple ID" 0 "provisioning with Xcode's Apple ID"
dry ASC_KEY_ID=KEYID123 ASC_ISSUER_ID=ISSUER456 ASC_KEY_PATH="$tmp/keys/AuthKey_T.p8" -- --export-only
expect $? "export only, with a key: provisioning uses the key" 0 "provisioning with the App Store Connect key"
grep -qE "KEYID123|ISSUER456|AuthKey_T" "$out" && bad "export only, with a key: never printed" || ok "export only, with a key: never printed"
dry ASC_KEY_ID=KEYID123 ASC_ISSUER_ID=ISSUER456 ASC_KEY_PATH="$tmp/keys/missing.p8" -- --export-only
expect $? "export only, unreadable key: falls back to the Apple ID" 0 "provisioning with Xcode's Apple ID"
dry -- --archive-only
expect $? "archive only: no key needed, no export planned" 0 "export:  none (archive only)"
grep -qF "upload:" "$out" && bad "archive only: no upload planned" || ok "archive only: no upload planned"
dry BUILD_NUMBER=41 -- --export-only
expect $? "a build number given" 0 "2.0.0 (41)"
dry -- --export-only --build-number 4x
expect $? "a build number that isn't one" 64 "is not a number"

echo change >>"$repo/native/project.yml"
dry -- --export-only
expect $? "uncommitted changes: stops, naming them" 65 "native/project.yml"
dry -- --export-only --allow-dirty
expect $? "uncommitted changes, allowed" 0 ", export only"
(cd "$repo" && git checkout -q -- native/project.yml)
mkdir -p "$repo/native/App" && echo x >"$repo/native/App/New.swift"
dry -- --export-only
expect $? "an untracked source the build would compile" 65 "native/App/"

# A pool slot or other worktree, with no key in its own checkout and TESTFLIGHT_LOCAL unset, finds the main checkout's.
printf 'ASC_KEY_ID=SLOTKEY77\nASC_ISSUER_ID=slot-issuer-77\nASC_KEY_PATH=%s\n' "$tmp/keys/AuthKey_T.p8" \
  >"$repo/scripts/native/testflight.local"
slot=$tmp/slot
git -C "$repo" worktree add -q --detach "$slot" || exit 1
cp -f "$here/testflight.sh" "$here/asc-key.sh" "$slot/scripts/native/"
(cd "$slot" && env -u ASC_KEY_ID -u ASC_ISSUER_ID -u ASC_KEY_PATH -u BUILD_NUMBER -u TESTFLIGHT_LOCAL \
  scripts/native/testflight.sh --dry-run --export-only --allow-dirty) >"$out" 2>&1
expect $? "a worktree uses the main checkout's key" 0 "provisioning with the App Store Connect key"
grep -qE "SLOTKEY77|slot-issuer-77|AuthKey_T" "$out" && bad "a worktree: the main checkout's key is never printed" ||
  ok "a worktree: the main checkout's key is never printed"

# A real export-only run with a key, against stand-ins for xcodebuild, BugKit's guard and the logged xcodebuild: the
# archive and the export each pass all three key flags right after -allowProvisioningUpdates.
mkdir -p "$tmp/bin" "$tmp/calls" "$repo/native/Build/SourcePackages/checkouts/bug-kit/scripts"
printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/xcodebuild"
cp -f "$tmp/bin/xcodebuild" "$repo/native/Build/SourcePackages/checkouts/bug-kit/scripts/signing-guard.sh"
cat >"$repo/scripts/native/xcodebuild-log.sh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$@" >>"$CALLS/$1"
archive=
for arg in "$@"; do
  [ "$archive" != -archivePath ] || { mkdir -p "$arg/Products/Applications/GrabberNative.app" && cp -f /usr/bin/true "$arg/Products/Applications/GrabberNative.app/"; }
  archive=$arg
done
while [ $# -gt 1 ]; do
  if [ "$1" = -exportPath ]; then
    app=$(mktemp -d)/Payload/GrabberNative.app && mkdir -p "$app" && cp -f /usr/bin/true "$app/" || exit 1
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>2.0.0</string><key>CFBundleVersion</key><string>2</string><key>GitSha</key><string>abc</string></dict></plist>\n' >"$app/Info.plist"
    (cd "${app%/Payload/*}" && zip -qr - Payload) >"$2/GrabberNative.ipa"
    exit
  fi
  shift
done
STUB
chmod +x "$tmp/bin/xcodebuild" "$repo/native/Build/SourcePackages/checkouts/bug-kit/scripts/signing-guard.sh" \
  "$repo/scripts/native/xcodebuild-log.sh"
(cd "$repo" && env -u BUILD_NUMBER HOME="$tmp" PATH="$tmp/bin:$PATH" CALLS="$tmp/calls" TESTFLIGHT_LOCAL="$tmp/none" \
  ASC_KEY_ID=KEYID123 ASC_ISSUER_ID=ISSUER456 ASC_KEY_PATH="$tmp/keys/AuthKey_T.p8" \
  scripts/native/testflight.sh --export-only --allow-dirty) >"$out" 2>&1
expect $? "export only, with a key: the run finishes" 0 "export only, nothing uploaded"
want=$(printf '%s\n' -allowProvisioningUpdates -authenticationKeyPath "$tmp/keys/AuthKey_T.p8" \
  -authenticationKeyID KEYID123 -authenticationKeyIssuerID ISSUER456)
for call in testflight-archive testflight-export; do
  [ "$(grep -x -A6 -- -allowProvisioningUpdates "$tmp/calls/$call" 2>/dev/null)" = "$want" ] &&
    ok "$call carries all three key flags" || bad "$call carries all three key flags"
done
grep -qE "KEYID123|ISSUER456|AuthKey_T" "$out" && bad "a real run never prints the key" || ok "a real run never prints the key"

# An archive-only run (what `just ota` builds on): the archive carries the key, and no App Store export runs at all,
# since that export needs a distribution certificate a Developer-role key can't get (2026-12-01, exit 70).
rm -f "$tmp/calls/"*
(cd "$repo" && env -u BUILD_NUMBER HOME="$tmp" PATH="$tmp/bin:$PATH" CALLS="$tmp/calls" TESTFLIGHT_LOCAL="$tmp/none" \
  ASC_KEY_ID=KEYID123 ASC_ISSUER_ID=ISSUER456 ASC_KEY_PATH="$tmp/keys/AuthKey_T.p8" \
  scripts/native/testflight.sh --archive-only --allow-dirty) >"$out" 2>&1
expect $? "archive only, with a key: the run finishes" 0 "archive only, no App Store export"
[ "$(grep -x -A6 -- -allowProvisioningUpdates "$tmp/calls/testflight-archive" 2>/dev/null)" = "$want" ] &&
  ok "archive only: the archive carries all three key flags" || bad "archive only: the archive carries all three key flags"
[ ! -e "$tmp/calls/testflight-export" ] && ok "archive only: no App Store export runs" ||
  bad "archive only: no App Store export runs"

# macOS's own /bin/bash is 3.2, where sourcing a process substitution (`. <(...)`) silently loads nothing: the key
# loader must read the local file with a plain read loop, and load all three there.
printf 'ASC_KEY_ID=FAKEID1\nASC_ISSUER_ID="fake-iss-1"\nASC_KEY_PATH=~/fake/AuthKey_X.p8\n' >"$tmp/bash32.local"
if [ -x /bin/bash ]; then
  env -u ASC_KEY_ID -u ASC_ISSUER_ID -u ASC_KEY_PATH /bin/bash -c '
    . "$1"; asc_key_load "$2"
    [ "$ASC_KEY_ID" = FAKEID1 ] && [ "$ASC_ISSUER_ID" = fake-iss-1 ] && [ "$ASC_KEY_PATH" = "$HOME/fake/AuthKey_X.p8" ]
  ' bash "$here/asc-key.sh" "$tmp/bash32.local" && ok "/bin/bash (3.2 on macOS) loads all three from the local file" ||
    bad "/bin/bash (3.2 on macOS) loads all three from the local file"
fi

[ "$fails" = 0 ] || exit 1
