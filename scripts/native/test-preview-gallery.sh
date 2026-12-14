#!/usr/bin/env bash
# Story 1971 (bead context-grabber-l4ly): preview-gallery.sh against a stand-in renderer, so nothing reaches Xcode: every
# #Preview in the app is asked for once, in a build lane, each picture lands in the folder with index.tsv, index.html and
# a contact sheet, a preview that won't render is listed with its error and fails the run at the end, and the filter
# narrows it.
set -uo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cg-gallery-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; sed 's/^/     /' "$tmp/out"; fail=1; }
cat >"$tmp/render" <<'F'
#!/usr/bin/env bash
echo "$1 $3 lane=${BUILD_LANE:-}" >>"$MARKS"
case " ${FAKE_FAILS:-} " in *" $1#$3 "*) echo '{"data":"PreviewFailedError: no"}'; exit 1 ;; esac
magick -size 40x60 xc:white "$2" 2>/dev/null || printf 'png' >"$2"
echo "render-preview: $2 (0.1 s)"
F
chmod +x "$tmp/render"
want=$(scripts/native/previews.py plan $(grep -rlE '^[[:space:]]*#Preview\b' native/App --include='*.swift' | LC_ALL=C sort) | grep -c '^render')

GALLERY_DRY_RUN=1 scripts/native/preview-gallery.sh "$tmp/dry" >"$tmp/out" 2>&1
if grep -qx "preview-gallery: $want preview(s) in [0-9]* file(s) to $tmp/dry" "$tmp/out"; then ok "dry run: every preview, $want"; else bad "dry run: every preview, $want"; fi

MARKS=$tmp/marks BUILD_LANE=1 RENDER_PREVIEW=$tmp/render scripts/native/preview-gallery.sh "$tmp/g" >"$tmp/out" 2>&1
status=$?
[ "$status" -eq 0 ] && ok "all render: passes" || bad "all render: passes, exit $status"
[ "$(wc -l <"$tmp/marks" | tr -d ' ')" = "$want" ] && ok "each preview asked for once" || bad "each preview asked for once"
grep -q " lane=1$" "$tmp/marks" && ok "in the build lane" || bad "in the build lane"
[ "$(grep -c '\.png' "$tmp/g/index.tsv")" = "$want" ] && ok "index.tsv names every picture" || bad "index.tsv names every picture"
[ "$(ls "$tmp/g"/*-[0-9]*.png | wc -l | tr -d ' ')" = "$want" ] && ok "every picture in the folder" || bad "every picture in the folder"
[ "$(grep -c '<img ' "$tmp/g/index.html")" = "$want" ] && ok "index.html shows every picture" || bad "index.html shows every picture"
if command -v magick >/dev/null; then
  [ -s "$tmp/g/contact.png" ] && ok "a contact sheet" || bad "a contact sheet"
fi
grep -qx "preview-gallery: $tmp/g" "$tmp/out" && ok "names the folder" || bad "names the folder"

rm -f "$tmp/marks"
MARKS=$tmp/marks BUILD_LANE=1 RENDER_PREVIEW=$tmp/render FAKE_FAILS="native/App/Previews/AppPreviews.swift#4" \
  scripts/native/preview-gallery.sh "$tmp/f" Previews/ >"$tmp/out" 2>&1
status=$?
[ "$status" -ne 0 ] && ok "one that won't render fails the run" || bad "one that won't render fails the run"
grep -q $'^-\tnative/App/Previews/AppPreviews.swift\t4\t.*FAILED: ' "$tmp/f/index.tsv" && ok "and is listed with its error" || bad "and is listed with its error"
grep -q "class=bad" "$tmp/f/index.html" && ok "and shown as failed in index.html" || bad "and shown as failed in index.html"
if grep -qv "^native/App/Previews/" "$tmp/marks"; then bad "the filter: only the matching files"; else ok "the filter: only the matching files"; fi
exit $fail
