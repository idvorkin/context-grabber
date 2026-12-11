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
need() { python3 scripts/native/sim-needs.py "$@" --tests "$dir/ui" --profiles "$dir/profiles" --list "$dir/list"; }

printf 'slim:health TodayUITests  # accepts the sheet or the card\n' >"$dir/list"
out=$(need check)
[ $? -ne 0 ] && [[ $out == *"GalleryUITests shows \"Add Widget\" (widgets)"* ]] && [[ $out != *DrawUITests* ]] &&
  [[ $out != *TodayUITests* ]] && ok "an unlisted class that opens the widget gallery fails; a comment and a reviewed class don't" ||
  bad "an unlisted gallery class: $out"

printf 'slim:health TodayUITests  # accepts either\nwidgets GalleryUITests  # the gallery\nhealth @smoke  # mirror\n' >"$dir/list"
out=$(need check)
[ $? -eq 0 ] && ok "listed with a profile that keeps its service, it passes" || bad "listed: $out"

[ "$(need profiles GalleryUITests DrawUITests)" = widgets ] && [ "$(need profiles DrawUITests)" = slim ] &&
  [ "$(need profiles GalleryUITests @smoke TodayUITests)" = "health widgets" ] &&
  ok "profiles prints the groups' union, slim when none needs anything" || bad "profiles: $(need profiles GalleryUITests @smoke)"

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

[ "$fail" -eq 0 ] && echo "sim-needs: all passed" || { echo "sim-needs: failed"; exit 1; }
