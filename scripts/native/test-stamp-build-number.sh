#!/usr/bin/env bash
# Story 1903 (#1585): every build carries the commit count as its build number and names its commit. On a throwaway
# repo of 3 commits: the placeholders ("1", "dev") become 3 and the short commit; an explicit build number or commit
# (TestFlight's, the OTA's) is left alone; a plist with no GitSha (the widgets) gets none; a shallow clone and a
# missing plist keep the build going, leave 1 and say why.
cd "$(dirname "$0")/../.." || exit 1
stamp=$PWD/scripts/native/stamp-build-number.sh
tmp=$(mktemp -d "${TMPDIR:-/tmp}/stamp-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
buddy=/usr/libexec/PlistBuddy
get() { "$buddy" -c "Print :$1" "$2" 2>/dev/null; }

repo=$tmp/repo
git init -q "$repo" && for i in 1 2 3; do git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "c$i"; done
short=$(git -C "$repo" rev-parse --short HEAD)
plist() { # <path> [with GitSha]
  "$buddy" -c "Add :CFBundleVersion string 1" "$1" >/dev/null
  [ -z "${2:-}" ] || "$buddy" -c "Add :GitSha string dev" "$1" >/dev/null
}

plist "$tmp/app.plist" sha
out=$(CURRENT_PROJECT_VERSION=1 GIT_SHA=dev "$stamp" "$tmp/app.plist" "$repo")
[ "$(get CFBundleVersion "$tmp/app.plist")" = 3 ] && ok "placeholder build number becomes the commit count (3)" || bad "build number: got $(get CFBundleVersion "$tmp/app.plist")"
[ "$(get GitSha "$tmp/app.plist")" = "$short" ] && ok "placeholder commit becomes the short commit" || bad "commit: got $(get GitSha "$tmp/app.plist")"
grep -q 'CFBundleVersion 3' <<<"$out" && ok "the build log names the number" || bad "the build log names the number: $out"

plist "$tmp/tf.plist" sha
"$buddy" -c "Set :CFBundleVersion 4259" -c "Set :GitSha abc1234" "$tmp/tf.plist"
CURRENT_PROJECT_VERSION=4259 GIT_SHA=abc1234 "$stamp" "$tmp/tf.plist" "$repo" >/dev/null
[ "$(get CFBundleVersion "$tmp/tf.plist")" = 4259 ] && [ "$(get GitSha "$tmp/tf.plist")" = abc1234 ] &&
  ok "an explicit build number and commit are left alone" || bad "explicit values overwritten: $(get CFBundleVersion "$tmp/tf.plist") $(get GitSha "$tmp/tf.plist")"

plist "$tmp/widgets.plist"
CURRENT_PROJECT_VERSION=1 GIT_SHA=dev "$stamp" "$tmp/widgets.plist" "$repo" >/dev/null
[ "$(get CFBundleVersion "$tmp/widgets.plist")" = 3 ] && ok "an extension gets the same number" || bad "extension number: $(get CFBundleVersion "$tmp/widgets.plist")"
get GitSha "$tmp/widgets.plist" >/dev/null && bad "a plist with no GitSha key got one" || ok "a plist with no GitSha key gets none"

git clone -q --depth 1 "file://$repo" "$tmp/shallow" 2>/dev/null
plist "$tmp/shallow.plist" sha
out=$(CURRENT_PROJECT_VERSION=1 GIT_SHA=dev "$stamp" "$tmp/shallow.plist" "$tmp/shallow"); status=$?
[ "$status" -eq 0 ] && [ "$(get CFBundleVersion "$tmp/shallow.plist")" = 1 ] && grep -q 'shallow' <<<"$out" &&
  ok "a shallow clone keeps 1, says why, and doesn't fail the build" || bad "shallow clone: exit $status, $(get CFBundleVersion "$tmp/shallow.plist"), $out"

out=$("$stamp" "$tmp/nope.plist" "$repo"); status=$?
[ "$status" -eq 0 ] && grep -q 'no Info.plist' <<<"$out" && ok "a missing plist doesn't fail the build" || bad "missing plist: exit $status, $out"

# Under macOS's /bin/bash 3.2, which Xcode's build phases use.
plist "$tmp/b32.plist" sha
CURRENT_PROJECT_VERSION=1 GIT_SHA=dev /bin/bash "$stamp" "$tmp/b32.plist" "$repo" >/dev/null
[ "$(get CFBundleVersion "$tmp/b32.plist")" = 3 ] && ok "works under /bin/bash" || bad "under /bin/bash: $(get CFBundleVersion "$tmp/b32.plist")"
exit "$fail"
