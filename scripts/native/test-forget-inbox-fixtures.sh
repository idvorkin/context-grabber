#!/usr/bin/env bash
# Story 1992 (bead context-grabber-e1bz): the real forget-inbox-fixtures.sh against a fake xcrun; no simulator is
# touched. Only the GRABBER_INBOX_FIXTURE items go (with what lies beside them); real items, a file named like a fixture
# whose id says otherwise, and anything outside the Inbox stay. A fresh simulator is 0, an installed app with no App
# Group fails. And the chat suite runs it before its tests.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
# simctl get_app_container <udid> <bundle> <group.bundle | app>: FAKE_GROUP is the group's folder, FAKE_APP says installed.
[ "$1 $2" = "simctl get_app_container" ] || exit 1
case "$5" in
  group.*) [ -n "${FAKE_GROUP:-}" ] && { echo "$FAKE_GROUP"; exit 0; } ;;
  app) [ -n "${FAKE_APP:-}" ] && { echo /fake/app; exit 0; } ;;
esac
echo "No such container" >&2; exit 2
FAKE
chmod +x "$tmp/bin/xcrun"
failed=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$2', got '$3'"; failed=1; fi; }
forget() { PATH="$tmp/bin:$PATH" /bin/bash "$here/forget-inbox-fixtures.sh" SIM com.idvorkin.grabbernative 2>"$tmp/err"; }

group="$tmp/group"
inbox="$group/Inbox"
mkdir -p "$inbox"
item() { echo "{\"id\":\"$2\",\"kind\":\"text\",\"shared_at\":1}" >"$inbox/$1.json"; }
item fixture-aaa fixture-aaa
echo png >"$inbox/fixture-aaa.png"
item fixture-bbb fixture-bbb
item fixture-bbbx fixture-bbbx         # another fixture whose id starts with the first's: its own, not bbb's
item 1234-real 1234-real
echo png >"$inbox/1234-real.png"
item fixture-liar not-a-fixture        # named like a fixture, but its id says otherwise
echo '{' >"$inbox/fixture-broken.json" # unreadable: not known to be a fixture item
item note-fixture-ccc note-fixture-ccc # "fixture-" not at the start
echo keep >"$group/fixture-outside.json"
out=$(FAKE_GROUP="$group" forget); status=$?
check "fixture items removed" "0 3" "$status $out"
check "what stays" "1234-real.json 1234-real.png fixture-broken.json fixture-liar.json note-fixture-ccc.json" \
  "$(cd "$inbox" && ls | LC_ALL=C sort | paste -sd' ' -)"
check "outside the Inbox stays" "keep" "$(cat "$group/fixture-outside.json")"
out=$(FAKE_GROUP="$group" forget); check "a second run removes nothing" "0" "$out"

rm -rf "$inbox"
out=$(FAKE_GROUP="$group" forget); status=$?
check "no Inbox folder" "0 0" "$status $out"

out=$(forget); status=$?
check "a fresh simulator, no app" "0 0" "$status $out"

out=$(FAKE_APP=1 forget); status=$?
check "the app with no App Group fails" "1" "$status"
grep -q "group.com.idvorkin.grabbernative container was not found" "$tmp/err" \
  && echo "ok   says which container is missing" || { echo "FAIL no message for the missing group"; failed=1; }

# The chat suite clears them before its xcodebuild, after stopping the app.
suite="$here/test-chat-ui.sh"
forget_line=$(grep -n 'forget-inbox-fixtures.sh "$udid" com.idvorkin.grabbernative' "$suite" | head -1 | cut -d: -f1)
stop_line=$(grep -n 'simctl terminate' "$suite" | head -1 | cut -d: -f1)
build_line=$(grep -n 'xcodebuild -project' "$suite" | head -1 | cut -d: -f1)
if [ -n "$forget_line" ] && [ "$stop_line" -lt "$forget_line" ] && [ "$forget_line" -lt "$build_line" ]; then
  echo "ok   test-chat-ui.sh removes them after stopping the app, before the suite"
else
  echo "FAIL test-chat-ui.sh does not run forget-inbox-fixtures.sh between stopping the app and xcodebuild"; failed=1
fi
exit $failed
