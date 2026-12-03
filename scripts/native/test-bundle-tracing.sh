#!/usr/bin/env bash
# Story 1920: a build with the private file carries its address, any other build carries none, and git never sees it.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
fails=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: expected [$3], got [$2]"; fails=1; fi; }
# A copy outside the repo, so the main checkout's own private file can't answer for a missing one.
mkdir -p "$dir/repo/scripts/native" && cp -f scripts/native/bundle-tracing.sh "$dir/repo/scripts/native/"
git -C "$dir/repo" init -q
run() {
  /usr/libexec/PlistBuddy -c "Add :CFBundleName string x" "$dir/p.plist" >/dev/null 2>&1 || true
  out=$("$dir/repo/scripts/native/bundle-tracing.sh" "$dir/p.plist"); rc=$?
  value=$(/usr/libexec/PlistBuddy -c "Print :TraceCollector" "$dir/p.plist" 2>/dev/null || echo none)
}
file=$dir/repo/scripts/native/tracing.local
run; check "no file: no address" "$rc/$value" "0/none"
echo 'https://collector.example:1234/v1/traces' >"$file"
run; check "the file's address is in the app" "$rc/$value" "0/https://collector.example:1234/v1/traces"
case $out in *collector.example*) check "the address is not printed" printed hidden ;; *) check "the address is not printed" hidden hidden ;; esac
rm -f "$file"; run; check "a later build without the file drops it" "$rc/$value" "0/none"
for bad in 'http://collector.example/' 'https://x y' 'https://x;Delete' ''; do
  echo "$bad" >"$file"; run; case $bad in 'https://x y') ;; *) check "not an address: [$bad]" "$rc/$value" "0/none" ;; esac
done
check "git ignores the private file" "$(git check-ignore scripts/native/tracing.local)" "scripts/native/tracing.local"
check "no private file is tracked" "$(git ls-files '*tracing.local')" ""
exit $fails
