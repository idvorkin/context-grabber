#!/usr/bin/env bash
# `just ota`: main, development-signed, on the Cockpit's /builds page, from where the iPad installs it over the air
# (bead context-grabber-omes, stories 1027-1029; spec docs/superpowers/specs/2026-11-22-ota-builds-design.md;
# docs/DEPLOYING.md). Archives main as `just testflight --archive-only` does (no App Store export: /builds needs no distribution certificate), exports it signed for development under
# the signing lock and BugKit's screen-lock guard, checks the profile lists the iPad, and copies it to the Cockpit.
#
# Usage: ota.sh [--dry-run] [--check-ipa <ipa>]
#   --dry-run          the plan: the commit, the package, the iPad check and the destination; switches, builds,
#                      signs and copies nothing
#   --check-ipa <ipa>  only check that an .ipa's profiles list the iPad (and say when they expire)
#
# Environment: OTA_HOST (developer@c-5004) and OTA_DIR (gits/igor2/cockpit-data/builds), where the package goes.
# OTA_PROBE_TIMEOUT (30) seconds for the check that the Cockpit answers, OTA_REMOTE_TIMEOUT (300) for each call that
# copies the package; OTA_COPY_TRIES (3) copies, OTA_COPY_BACKOFF (15) s times the try between them (story 1976).
# The iPad's UDID comes from the gitignored scripts/native/ipad-udid.local (never printed whole).
# Exits: 0 built and copied; 64 usage; 65 main can't be checked out or pulled; 66 no such .ipa; 69 the Cockpit can't
# be reached; 75 another OTA is running; 76 Tailscale SSH waits for an
# approval (its login link is printed); 78 a person must act (ID, profile or Xcode account);
# 80 the Mac stayed locked (BugKit's guard); a failed build's own code otherwise.
set -uo pipefail
# Stories 1927-1929: with BEAD set and a collector, this run is a span "ota" in the bead's trace (span.py passes the
# output and exit code through; nothing changes without BEAD).
if [ -n "${BEAD:-}" ] && [ -z "${SPAN_OTA:-}" ] && [ -x "$(dirname "$0")/span.py" ]; then
  SPAN_OTA=1 exec "$(dirname "$0")/span.py" "$BEAD" ota -- "$0" "$@"
fi
repo=$(cd "$(dirname "$0")/../.." && pwd) || exit 1
cd "$repo" || exit 1
args=("$@")

dry_run=0 check_ipa=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry_run=1 ;;
    --check-ipa)
      check_ipa=${2:-}
      [[ -n "$check_ipa" && "$check_ipa" != -* ]] || {
        echo "ota: --check-ipa needs a path" >&2
        exit 64
      }
      shift
      ;;
    -h | --help)
      sed -n '2,16p' "$repo/scripts/native/ota.sh" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "ota: unknown argument $1 (--help)" >&2
      exit 64
      ;;
  esac
  shift
done

host=${OTA_HOST:-developer@c-5004}
dir=${OTA_DIR:-gits/igor2/cockpit-data/builds}
lock=$HOME/tmp/agent/locks/ota.lock
timings=$HOME/tmp/agent/notes/ota-timings.log

ipad=""
[ ! -r scripts/native/ipad-udid.local ] || ipad=$(tr -d '[:space:]' <scripts/native/ipad-udid.local)
if [ -z "$ipad" ]; then
  echo "ota: no iPad id: write it to scripts/native/ipad-udid.local (gitignored; docs/DEPLOYING.md \"Adding a device\")" >&2
  exit 78
fi
shown_ipad=…
[ "${#ipad}" -le 8 ] || shown_ipad="${ipad:0:4}…${ipad: -4}"

# Every embedded profile in the package (the app, the widgets, the share extension) must list the iPad.
check_profiles() ( # <ipa>
  local ipa=$1 tmp profiles p name expires missing=0 want plist
  want=$(tr 'a-z' 'A-Z' <<<"$ipad")
  tmp=$(mktemp -d) || return 78
  trap 'rm -rf "$tmp"' EXIT
  plist=$tmp/profile.plist
  if ! unzip -qo "$ipa" 'Payload/*/embedded.mobileprovision' -d "$tmp" 2>/dev/null ||
    ! profiles=$(find "$tmp/Payload" -name embedded.mobileprovision | sort) ||
    [ -z "$profiles" ]; then
    echo "ota: can't extract and enumerate the embedded profiles in $ipa (is it a device build?)" >&2
    return 78
  fi
  while IFS= read -r p; do
    if ! security cms -D -i "$p" >"$plist" 2>/dev/null ||
      ! name=$(plutil -extract Name raw "$plist" 2>/dev/null) ||
      ! expires=$(plutil -extract ExpirationDate raw "$plist" 2>/dev/null); then
      echo "ota: can't read the profile ${p#"$tmp"/}" >&2
      missing=1
      continue
    fi
    if ! plutil -extract ProvisionedDevices json -o - "$plist" 2>/dev/null | tr 'a-z' 'A-Z' | grep -F "\"$want\"" >/dev/null; then
      echo "ota: the profile \"$name\" doesn't list the iPad ($shown_ipad): register it and build again (docs/DEPLOYING.md \"Adding a device\")" >&2
      missing=1
      continue
    fi
    echo "ota: profile \"$name\" lists the iPad ($shown_ipad), expires $expires"
  done <<<"$profiles"
  [ "$missing" = 0 ] || return 78
)

if [ -n "$check_ipa" ]; then
  [ -f "$check_ipa" ] || {
    echo "ota: no such .ipa: $check_ipa" >&2
    exit 66
  }
  check_profiles "$check_ipa"
  exit
fi

# The App Store Connect key, when there is one, so a locked Mac doesn't hold the export (asc-key.sh).
# shellcheck source=asc-key.sh
. "$repo/scripts/native/asc-key.sh"
asc_key_load "${TESTFLIGHT_LOCAL:-scripts/native/testflight.local}"
asc_key_flags

if [ "$dry_run" = 1 ]; then
  branch=$(git branch --show-current)
  plan=$(scripts/native/testflight.sh --archive-only --dry-run --allow-dirty) || exit
  stamp=$(sed -n 's#^  archive: native/Build/Archives/\(.*\)\.xcarchive$#\1#p' <<<"$plan")
  echo "ota: dry run: would switch to main$([ "$branch" = main ] || echo " (now on ${branch:-a detached HEAD})") and pull, then:"
  echo "  build:   $(head -1 <<<"$plan" | sed 's/^testflight: //') (after the pull it may be newer)"
  echo "  archive: native/Build/Archives/$stamp.xcarchive, as just testflight --archive-only (no App Store export)"
  echo "  export:  native/Build/Export/$stamp-dev, development-signed"
  echo "  signing: provisioning with $(asc_key_mode)"
  echo "  check:   the profiles list the iPad ($shown_ipad)"
  echo "  copy:    $host:$dir/grabber-${stamp##*-}.ipa"
  exit 0
fi

# One ota at a time on this Mac, by hand or from the watcher: a second one stops at once (lockf's 75).
if [ -z "${OTA_LOCKED:-}" ]; then
  mkdir -p "$(dirname "$lock")" || exit
  OTA_LOCKED=1 exec lockf -k -t 0 "$lock" "$repo/scripts/native/ota.sh" ${args[@]+"${args[@]}"}
fi

# Story 1976: every call to the Cockpit has a time limit. A pending Tailscale SSH check holds ssh with no timeout of its
# own, printing a login link; that link is the problem a person acts on (exit 76).
remote=(ssh -n -o BatchMode=yes -o ConnectTimeout=15 -- "$host")
remote_errs=$(mktemp) || exit
trap 'rm -f "$remote_errs"' EXIT
within() { # <seconds> <command…>: within that many seconds, its stderr kept in $remote_errs
  local limit=$1
  shift
  if command -v timeout >/dev/null; then
    timeout -k 5 "$limit" "$@" 2>"$remote_errs"
  else
    "$@" 2>"$remote_errs"
  fi
}
approval() { # prints the Tailscale login link, if the last call to the Cockpit asked for one
  grep -o 'https://login\.tailscale\.com/[^[:space:]]*' "$remote_errs" | tail -1
}
reach() { # 0 when the Cockpit answers; else says why and returns 76 (an approval) or 69
  local url
  within "${OTA_PROBE_TIMEOUT:-30}" "${remote[@]}" true && return 0
  url=$(approval)
  if [ -n "$url" ]; then
    echo "ota: Tailscale SSH waits for an approval before $host takes the package: open $url on this Mac" >&2
    return 76
  fi
  echo "ota: can't reach $host: $(tail -1 "$remote_errs")" >&2
  return 69
}

t0=$(date +%s)
# Before the three-minute archive, not after it.
reach || exit
if [ "$(git branch --show-current)" != main ]; then
  git checkout -q main || {
    echo "ota: can't check out main here (is it checked out in another worktree?)" >&2
    exit 65
  }
fi
git fetch -q origin +refs/heads/main:refs/remotes/origin/main || exit 65
selected=$(git rev-parse refs/remotes/origin/main) || exit 65
if ! git merge -q --ff-only "$selected" || [ "$(git rev-parse HEAD)" != "$selected" ]; then
  echo "ota: main can't be pulled fast-forward" >&2
  exit 65
fi
# Story 1980 (bead context-grabber-bt1g): an offer that fails from here on is a red "OFFER FAILED" trace, never nothing.
offer_phase=build offer_done=
offer_exit() {
  local rc=$?
  rm -f "${plist:-}" "${remote_errs:-}"
  if [ "$rc" -ne 0 ] && [ -z "$offer_done" ] && [ -x "$(dirname "$0")/span.py" ]; then
    "$(dirname "$0")/span.py" installed ipad ota_posted "$selected" start=$((t0 * 1000)) outcome=offer-failed \
      error="$offer_phase" >/dev/null 2>&1 || :
  fi
}
trap offer_exit EXIT
plan=$(scripts/native/testflight.sh --archive-only --dry-run) || exit
stamp=$(sed -n 's#^  archive: native/Build/Archives/\(.*\)\.xcarchive$#\1#p' <<<"$plan")
[ -n "$stamp" ] || {
  echo "ota: no stamp in testflight's plan:" >&2
  echo "$plan" >&2
  exit 1
}
mkdir -p native/Build/logs
tf_log=native/Build/logs/ota-testflight.log
echo "ota: archiving $stamp (just testflight --archive-only; $tf_log)"
just testflight --archive-only >"$tf_log" 2>&1 || {
  rc=$?
  tail -20 "$tf_log" >&2
  exit "$rc"
}
t1=$(date +%s)
archive=native/Build/Archives/$stamp.xcarchive
# Bead context-grabber-8eyz: nothing of the simulator's hot reload may reach a build that leaves the Mac.
scripts/native/hot.py check "$archive" || exit

out=native/Build/Export/$stamp-dev
rm -rf "$out"
mkdir -p "$out"
team=$(sed -n 's/^ *DEVELOPMENT_TEAM: *//p' native/project.yml | head -1)
cat >"$out/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key><string>debugging</string>
	<key>signingStyle</key><string>automatic</string>
	<key>teamID</key><string>$team</string>
	<key>thinning</key><string>&lt;none&gt;</string>
</dict>
</plist>
EOF
guard=native/Build/SourcePackages/checkouts/bug-kit/scripts/signing-guard.sh
echo "ota: exporting development-signed, provisioning with $(asc_key_mode) (native/Build/logs/ota-export.log)"
scripts/native/xcodebuild-log.sh ota-export "EXPORT SUCCEEDED" lockf "$HOME/tmp/agent/locks/xcode-signing.lock" "$guard" \
  xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out" -exportOptionsPlist "$out/ExportOptions.plist" \
  -allowProvisioningUpdates ${ASC_AUTH[@]+"${ASC_AUTH[@]}"} >/dev/null || exit
ipa=$out/GrabberNative.ipa
[ -f "$ipa" ] || {
  echo "ota: the export left no $ipa" >&2
  exit 1
}
t2=$(date +%s)
check_profiles "$ipa" || exit
scripts/native/hot.py check "$ipa" || exit

# What the package says it is, read back rather than assumed.
plist=$(mktemp) || exit
if ! unzip -p "$ipa" 'Payload/GrabberNative.app/Info.plist' >"$plist" ||
  ! version=$(plutil -extract CFBundleShortVersionString raw "$plist") ||
  ! build=$(plutil -extract CFBundleVersion raw "$plist") ||
  ! sha=$(plutil -extract GitSha raw "$plist") ||
  ! [[ "$sha" =~ ^[0-9a-f]+$ ]] ||
  [ "$(git rev-parse --verify "$sha^{commit}" 2>/dev/null)" != "$selected" ]; then
  echo "ota: can't verify that the package was built from $selected" >&2
  exit 1
fi
sum=$(shasum -a 256 "$ipa" | cut -c1-16) || exit
published="$dir/grabber-$sha.ipa"
stage="$dir/.grabber-$sha.ipa.$$.$RANDOM.part"
apostrophe="'"
escaped_apostrophe="'\"'\"'"
quoted_stage="'${stage//"$apostrophe"/$escaped_apostrophe}'"
quoted_published="'${published//"$apostrophe"/$escaped_apostrophe}'"
dest="$host:$published"
t3=$(date +%s)
offer_phase=unreachable
# Story 1976: a failed copy is tried again on the same package (never a second archive); an approval stops it at once.
tries=${OTA_COPY_TRIES:-3}
copy_limit=${OTA_REMOTE_TIMEOUT:-300}
for ((try = 1; ; try++)); do
  within "$copy_limit" scp -o BatchMode=yes -o ConnectTimeout=15 -- "$ipa" "$host:$stage" </dev/null &&
    within "$copy_limit" "${remote[@]}" "mv -f -- $quoted_stage $quoted_published" && break
  rc=$?
  why="exit $rc"
  [ "$rc" != 124 ] || why="timed out after $copy_limit s, exit 124"
  tail -3 "$remote_errs" | sed 's/^/ota:   /' >&2
  url=$(approval)
  within "${OTA_PROBE_TIMEOUT:-30}" "${remote[@]}" "rm -f -- $quoted_stage" >/dev/null || :
  [ -n "$url" ] || url=$(approval)
  if [ -n "$url" ]; then
    echo "ota: Tailscale SSH waits for an approval before $host takes the package: open $url on this Mac; the package is at $ipa" >&2
    exit 76
  fi
  if [ "$try" -ge "$tries" ]; then
    echo "ota: the copy to $dest failed $tries times ($why); the package is at $ipa" >&2
    exit "$rc"
  fi
  echo "ota: the copy to $dest failed ($why, try $try of $tries); trying again" >&2
  sleep $((${OTA_COPY_BACKOFF:-15} * try))
done
t4=$(date +%s)
times="archive and App Store export $((t1 - t0)) s, development export $((t2 - t1)) s, check $((t3 - t2)) s, copy $((t4 - t3)) s, total $((t4 - t0)) s"
echo "ota: $version ($build) $sha -> $dest (sha256 $sum)"
echo "ota: times: $times"
mkdir -p "$(dirname "$timings")" && echo "$(date '+%F %T') $version ($build) $sha: $times" >>"$timings"
# For the watcher: one line, space separated.
echo "ota-built: $version $build $sha $selected $sum $dest"
# Story 1511: the build offered to the iPad, so device-build-check accepts it once the iPad reports it.
offer_done=1
RECORD_DEPLOY_START_MS=$((t0 * 1000)) "$(dirname "$0")/record-deploy.sh" ipad "$selected" ota_posted >/dev/null || true
