#!/usr/bin/env bash
# Story 1932 (bead context-grabber-w29m): scripts/native/sim-needs.txt says which UI test groups need a system service
# kept on their simulator, and sim-needs.py check holds the UI tests and the profiles to it. Checked here against
# fixtures (a class that opens the widget gallery and isn't listed fails, a reviewed one passes, a gone class fails, a
# profile outside the kit or with an unknown category fails, a review waives only the service it names and a bare
# `slim` line fails), `profiles` against them, then the real list.
set -uo pipefail
cd "$(dirname "$0")/../.."
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
mkdir -p "$dir/ui" "$dir/profiles"
cp -f scripts/native/sim-profiles/*.json "$dir/profiles/"
cat >"$dir/ui/GalleryUITests.swift" <<'SWIFT'
final class GalleryUITests: XCTestCase {
  func testAddsTheTile() throws {
    springboard.buttons["Add Widget"].tap()
  }
}
SWIFT
cat >"$dir/ui/DrawUITests.swift" <<'SWIFT'
final class DrawUITests: XCTestCase {
  // Not "Add Widget": a comment is no sign.
  func testDraws() throws {
    app.buttons["whiteboard-send"].tap()
  }
}
SWIFT
cat >"$dir/ui/TodayUITests.swift" <<'SWIFT'
final class TodayUITests: XCTestCase {
  func testTodayOpens() throws {
    XCTAssertTrue(app.buttons["card-sleep"].exists || app.navigationBars["Health Access"].exists)
  }
}
SWIFT
# A smoke with three sections (bead context-grabber-c7wt: each is a group of its own).
cat >"$dir/smoke.sh" <<'SH'
want() { :; }
if want mirror; then :; fi  # want gone, in a comment, is no section
if want timer || want whiteboard; then :; fi
SH
need() { python3 scripts/native/sim-needs.py "$@" --tests "$dir/ui" --profiles "$dir/profiles" --list "$dir/list" --smoke "$dir/smoke.sh"; }

printf 'slim:health TodayUITests  # accepts the sheet or the card\n' >"$dir/list"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"GalleryUITests shows \"Add Widget\" (widgets)"* ]] && [[ $out != *DrawUITests* ]] &&
  [[ $out != *TodayUITests* ]] && ok "an unlisted class that opens the widget gallery fails; a comment and a reviewed class don't" ||
  bad "an unlisted gallery class: $out"

printf 'slim:health TodayUITests  # accepts either\nwidgets GalleryUITests  # the gallery\nhealth @smoke:mirror  # mirror\nicloud @smoke:whiteboard  # sync\nkit @hot  # by hand\n' >"$dir/list"
out=$(need check)
[ $? -eq 0 ] && ok "listed with a profile that keeps its service, it passes" || bad "listed: $out"

[ "$(need profiles GalleryUITests DrawUITests)" = widgets ] && [ "$(need profiles DrawUITests)" = slim ] &&
  [ "$(need profiles GalleryUITests @smoke:mirror TodayUITests)" = "health widgets" ] &&
  ok "profiles prints the groups' union, slim when none needs anything" || bad "profiles: $(need profiles GalleryUITests @smoke:mirror)"

# Bead context-grabber-c7wt: the smoke runs with what its sections need, named as its SMOKE_ONLY names them.
[ "$(need profiles @smoke:timer)" = slim ] && [ "$(need profiles @smoke:timer,mirror)" = health ] &&
  [ "$(need profiles @smoke)" = "health icloud" ] && [ "$(need profiles @smoke:)" = "health icloud" ] &&
  [ "$(need profiles @smoke:all)" = "health icloud" ] && [ "$(need profiles @smoke:none)" = slim ] &&
  [ "$(need profiles @smoke:timer DrawUITests)" = slim ] &&
  ok "a smoke of sections that need nothing is slim; every section (bare, empty or all) their union; none is slim" ||
  bad "smoke sections: timer=$(need profiles @smoke:timer) all=$(need profiles @smoke:all) none=$(need profiles @smoke:none)"
[ "$(need profiles @hot)" = kit ] && ok "hot reload's group keeps the kit" || bad "@hot: $(need profiles @hot)"

printf 'widgets GalleryUITests  # x\nslim:health TodayUITests  # y\nhealth @smoke  # the old whole smoke\nicloud @smoke:gone  # no such section\n' >"$dir/list"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"@smoke is no group"* ]] && [[ $out == *"@smoke:gone is no group"* ]] &&
  [[ $out == *"a section of the smoke (mirror, timer, whiteboard)"* ]] &&
  ok "a line for the whole smoke, or a section it doesn't have, fails and names the sections" || bad "smoke lines: $out"

printf 'health GalleryUITests  # wrong\nslim:health TodayUITests  # either\n' >"$dir/list"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"GalleryUITests shows"* ]] && ok "a line whose profile doesn't keep the service fails" || bad "wrong profile: $out"

printf 'widgets GalleryUITests  # x\nslim:health TodayUITests  # y\nwidgets GoneUITests  # z\nnope DrawUITests  # w\n' >"$dir/list"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"GoneUITests is no UI test class"* ]] && [[ $out == *"no profile 'nope'"* ]] &&
  ok "a gone class and an unknown profile fail" || bad "gone and unknown: $out"

printf 'widgets GalleryUITests  # x\nslim:health TodayUITests  # y\n' >"$dir/list"
printf '{"name":"x","description":"","except":["store"],"keep":[]}\n' >"$dir/profiles/store.json"
printf '{"name":"y","description":"","except":["nosuch"],"keep":[]}\n' >"$dir/profiles/typo.json"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"store.json keeps store, which the kit doesn't"* ]] && [[ $out == *"'nosuch' is no simslim category"* ]] &&
  ok "a profile outside the kit, or with an unknown category, fails" || bad "bad profiles: $out"

printf 'slim:health TodayUITests  # either\nwidgets GalleryUITests  # x\n' >"$dir/list"
cat >"$dir/ui/TodayUITests.swift" <<'SWIFT'
final class TodayUITests: XCTestCase {
  func testTodayOpens() throws {
    XCTAssertTrue(app.buttons["card-sleep"].exists || app.navigationBars["Health Access"].exists)
    springboard.buttons["Add Widget"].tap()
  }
}
SWIFT
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"TodayUITests shows \"Add Widget\" (widgets)"* ]] && [[ $out != *"(health)"* ]] &&
  ok "a review of one service waives only that one" || bad "a review waiving another service: $out"

printf 'slim TodayUITests  # either\nwidgets GalleryUITests  # x\n' >"$dir/list"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"a bare 'slim TodayUITests' waives nothing"* ]] && ok "a bare slim line fails" ||
  bad "a bare slim line: $out"

printf 'slim:nosuch TodayUITests  # either\nwidgets GalleryUITests  # x\n' >"$dir/list"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"'nosuch' is no service the check knows"* ]] && ok "a review of an unknown service fails" ||
  bad "an unknown reviewed service: $out"

out=$(python3 scripts/native/sim-needs.py check)
[ $? -eq 0 ] && ok "the real list: $out" || bad "the real list: $out"

# Bead context-grabber-c7wt: a suite runs with what its own -only-testing classes declare, as `profiles --suite` reads
# them from the script the suite runs (a class with a digit counts; one in a comment doesn't).
cat >"$dir/suite.sh" <<'SH'
xcodebuild -only-testing:GrabberNativeUITests/DrawUITests \
  -only-testing:BoardLabUITests/Gallery2UITests test
# -only-testing:GrabberNativeUITests/OldUITests
SH
printf 'widgets Gallery2UITests  # x\nicloud OldUITests  # x\n' >"$dir/list"
out=$(python3 scripts/native/sim-needs.py profiles --suite "$dir/suite.sh" --list "$dir/list")
[ "$out" = widgets ] && ok "a suite's profiles are its own classes', not a commented one's" || bad "a suite's profiles: $out"
out=$(python3 scripts/native/sim-needs.py profiles @smoke:timer --suite "$dir/suite.sh" --list "$dir/list")
[ "$out" = widgets ] && ok "a suite's classes join the groups named" || bad "a suite with a group: $out"

# The real suites: the chat suite holds LarryWidgetUITests (widgets); no whiteboard class needs anything.
chat=$(python3 scripts/native/sim-needs.py profiles --suite scripts/native/test-chat-ui.sh)
board=$(python3 scripts/native/sim-needs.py profiles --suite scripts/native/test-whiteboard-ui.sh)
[ "$chat" = widgets ] && [ "$board" = slim ] &&
  ok "the chat suite runs with widgets (LarryWidgetUITests), the whiteboard suite fully slim" ||
  bad "suites: chat=$chat whiteboard=$board"

[ "$fail" -eq 0 ] && echo "sim-needs: all passed" || { echo "sim-needs: failed"; exit 1; }
