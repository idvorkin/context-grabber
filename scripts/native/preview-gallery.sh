#!/usr/bin/env bash
# Story 1971 (bead context-grabber-l4ly): every SwiftUI #Preview in the app rendered to a folder, with a contact
# sheet: the fast path for a UI review. One build lane for the whole run (the renders share Xcode's preview build, so
# after the first, about 1-4 s each); each preview through render-preview.sh.
# Usage: preview-gallery.sh [folder] [filter]
#   folder  where the pictures go (default native/Build/logs/previews/gallery-<UTC stamp>); printed at the end
#   filter  only the preview files whose path contains this text (default all)
# Writes <folder>/<file>-<index>.png, <folder>/index.tsv (picture, file, index, name, seconds or the error),
# <folder>/contact.png (a labelled contact sheet, ImageMagick's montage) and <folder>/index.html (every picture, named).
# A preview that doesn't render is listed with its error and the gallery goes on; the run fails at the end if any did.
# GALLERY_DRY_RUN=1 prints what it would render and stops (the script test). RENDER_PREVIEW and PREVIEWS_PY override the
# renderer and the planner, for the test.
set -uo pipefail
cd "$(dirname "$0")/../.."
here=$PWD
dir=${1:-${NATIVE_LOG_DIR:-native/Build/logs}/previews/gallery-$(date -u +%Y%m%dT%H%M%SZ)}
filter=${2:-}
case $dir in /*) ;; *) dir=$here/$dir ;; esac

files=()
while IFS= read -r f; do
  [ -z "$filter" ] || case $f in *"$filter"*) ;; *) continue ;; esac
  files+=("$f")
done < <(grep -rlE '^[[:space:]]*#Preview\b' native/App --include='*.swift' 2>/dev/null | LC_ALL=C sort)
[ ${#files[@]} -gt 0 ] || { echo "preview-gallery: no preview files${filter:+ matching $filter}" >&2; exit 2; }

renders=()
while IFS=$'\t' read -r kind f i name; do
  [ "$kind" = render ] && renders+=("$f"$'\t'"$i"$'\t'"$name")
done < <("${PREVIEWS_PY:-scripts/native/previews.py}" plan "${files[@]}")

if [ "${GALLERY_DRY_RUN:-}" = 1 ]; then
  echo "preview-gallery: ${#renders[@]} preview(s) in ${#files[@]} file(s) to $dir"
  for r in "${renders[@]}"; do IFS=$'\t' read -r f i name <<<"$r"; echo "  $f #$i${name:+ ($name)}"; done
  exit 0
fi

if [ -z "${BUILD_LANE:-}" ]; then
  exec scripts/native/build-lane.sh run "$here/scripts/native/preview-gallery.sh" "$dir" "$filter"
fi

mkdir -p "$dir" || exit 1
: >"$dir/index.tsv"
failed=0 start=$SECONDS
for r in "${renders[@]}"; do
  IFS=$'\t' read -r f i name <<<"$r"
  pic=$(printf '%s' "${f#native/App/}" | sed -e 's/\.swift$//' -e 's|/|_|g')-$i.png
  t=$SECONDS
  if msg=$("${RENDER_PREVIEW:-scripts/native/render-preview.sh}" "$f" "$dir/$pic" "$i" 2>&1); then
    printf '%s\t%s\t%s\t%s\t%s s\n' "$pic" "$f" "$i" "$name" "$((SECONDS - t))" >>"$dir/index.tsv"
    echo "  $f #$i${name:+ ($name)}: $((SECONDS - t)) s"
  else
    failed=$((failed + 1))
    why=$(printf '%s' "$msg" | tail -1 | tr '\t' ' ')
    printf '%s\t%s\t%s\t%s\t%s\n' "-" "$f" "$i" "$name" "FAILED: $why" >>"$dir/index.tsv"
    echo "  $f #$i${name:+ ($name)}: FAILED: $why" >&2
  fi
done

# The contact sheet: each picture labelled with its file and the preview's name.
pics=() labels=()
while IFS=$'\t' read -r pic f i name secs; do
  [ "$pic" = - ] && continue
  pics+=("$dir/$pic")
  labels+=("${name:-$(basename "$f" .swift) #$i}")  # the preview's own name; index.html has the file too
done <"$dir/index.tsv"
if [ ${#pics[@]} -gt 0 ] && command -v magick >/dev/null; then
  args=()
  for k in "${!pics[@]}"; do args+=(-label "${labels[$k]}" "${pics[$k]}"); done
  font=()  # ImageMagick has no default font for labels on macOS: it writes the sheet but exits 1 without one
  [ -e /System/Library/Fonts/Helvetica.ttc ] && font=(-font /System/Library/Fonts/Helvetica.ttc)
  magick montage ${font[@]+"${font[@]}"} "${args[@]}" -tile 6x -geometry 300x436+12+12 -pointsize 14 -background '#f2f2f7' \
    "$dir/contact.png" 2>/dev/null || echo "preview-gallery: the contact sheet failed (magick montage)" >&2
fi
{
  echo '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">'
  echo '<title>Preview gallery</title><style>body{font:14px -apple-system,sans-serif;margin:16px;background:#f2f2f7}'
  echo 'main{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:16px}figure{margin:0}'
  echo 'img{width:100%;border-radius:12px;background:#fff}figcaption{padding:4px 2px}.bad{color:#b00020}</style>'
  echo "<h1>Preview gallery</h1><p>$(date -u '+%Y-%m-%d %H:%M UTC'), $(git rev-parse --short HEAD 2>/dev/null)</p><main>"
  while IFS=$'\t' read -r pic f i name secs; do
    label="${f#native/App/} #$i${name:+: $name}"
    label=${label//&/&amp;}; label=${label//</&lt;}
    if [ "$pic" = - ]; then
      echo "<figure><figcaption class=bad>$label: ${secs//</&lt;}</figcaption></figure>"
    else
      echo "<figure><img src=\"$pic\" alt=\"\"><figcaption>$label</figcaption></figure>"
    fi
  done <"$dir/index.tsv"
  echo '</main>'
} >"$dir/index.html"

echo "preview-gallery: $((${#renders[@]} - failed)) of ${#renders[@]} preview(s) in $((SECONDS - start)) s"
[ -e "$dir/contact.png" ] && echo "preview-gallery: contact sheet $dir/contact.png"
echo "preview-gallery: $dir"
[ "$failed" -eq 0 ]
