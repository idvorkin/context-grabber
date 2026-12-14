#!/usr/bin/env bash
# Story 1511 (bead context-grabber-yfsz): the network install of this checkout on Igor's paired devices through BugKit's
# deploy-all, with each device that took it recorded in the deploys ledger (record-deploy.sh, kind `network`), then the
# device's next session checked against it (device-build-check.py) so a build that isn't the one we installed is named.
# Usage: deploy.sh [--only ipad|phone|<device folder>[,…]] [any other deploy-all option]
#   ipad and phone stand for the folders BugKit's listener uses (ipad-…, iphone-…); a folder name passes as it is.
# DEPLOY_ALL: the BugKit script (default ~/gits/bug-kit/scripts/deploy-all.sh). DEPLOY_CHECK_WAIT: seconds to wait for
# the device's next session after the install (default 120; 0 skips the check). PULL_LOGS: the log puller
# (default scripts/native/pull-logs.sh).
set -uo pipefail
# Stories 1927-1929: with BEAD set and a collector, this run is a span "deploy" in the bead's trace (span.py passes the
# output and exit code through; nothing changes without BEAD).
if [ -n "${BEAD:-}" ] && [ -z "${SPAN_DEPLOY:-}" ] && [ -x "$(dirname "$0")/span.py" ]; then
  SPAN_DEPLOY=1 exec "$(dirname "$0")/span.py" "$BEAD" deploy -- "$0" "$@"
fi
here=$(cd "$(dirname "$0")" && pwd)
deploy_all=${DEPLOY_ALL:-$HOME/gits/bug-kit/scripts/deploy-all.sh}
pull_logs=${PULL_LOGS:-$here/pull-logs.sh}
wait_s=${DEPLOY_CHECK_WAIT:-120}
[ -x "$deploy_all" ] || { echo "deploy: no BugKit deploy-all at $deploy_all" >&2; exit 69; }

args=()
while [ $# -gt 0 ]; do
  case $1 in
    --only)
      [ $# -ge 2 ] || { echo "deploy: --only needs a device" >&2; exit 2; }
      only=""
      IFS=, read -ra names <<<"${2:-}"
      for n in ${names[@]+"${names[@]}"}; do
        case $n in
          ipad) n=$(ls -d ~/tmp/agent/bugs/context-grabber/ipad-* 2>/dev/null | head -1 | xargs -n1 basename 2>/dev/null); n=${n:-ipad-air-11-inch-m3} ;;
          phone | iphone) n=$(ls -d ~/tmp/agent/bugs/context-grabber/iphone-* 2>/dev/null | head -1 | xargs -n1 basename 2>/dev/null); n=${n:-iphone-17-pro} ;;
        esac
        only+=${only:+,}$n
      done
      args+=(--only "$only"); shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done

# Story 1973: the App Store Connect key (story 1900's three values) goes to deploy-all in the environment, where
# BugKit's signing guard (story 029) adds it to the build, so the install never needs Xcode's Apple ID. Only a usable
# key is passed; without one the build signs with the Apple ID as before. The values are never printed.
# shellcheck source=asc-key.sh
. "$here/asc-key.sh"
asc_key_load "${TESTFLIGHT_LOCAL:-$here/testflight.local}"
asc_key_flags
if [ ${#ASC_AUTH[@]} -gt 0 ]; then
  export ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH
else
  unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH
fi
echo "deploy: provisioning with $(asc_key_mode)"

# deploy-all builds the checkout BugKit's config names for the app (not necessarily this one), so that commit is recorded.
repo=${DEPLOY_REPO:-$(jq -r '.apps[] | select(.name == "context-grabber") | .repo' \
  "${BUG_KIT_CONFIG:-$HOME/.config/bug-kit/apps.json}" 2>/dev/null)}
repo=${repo/#\~/$HOME}; repo=${repo:-$here/../..}
sha=$(git -C "$repo" rev-parse HEAD) || { echo "deploy: can't read the commit of $repo" >&2; exit 1; }
[ "$repo" -ef "$here/../.." ] || echo "deploy: BugKit builds $repo at ${sha:0:8}, not this checkout"
out=$(mktemp "${TMPDIR:-/tmp}/cg-deploy.XXXXXX")
trap 'rm -f "$out"' EXIT
# Bead context-grabber-8eyz: deploy-all builds and installs in one go, so a build carrying hot reload is stopped by the
# project's own build phase (native/project.yml): the build fails, and deploy-all installs and uploads nothing.
# The install time is the deploy's start: deploy-all launches the app, starting its session, before it returns.
started=$(date -u +%Y-%m-%dT%H:%M:%SZ)
# ${args[@]+…}: macOS bash 3.2 under set -u calls an empty array unbound (bead context-grabber-hb5y).
"$deploy_all" context-grabber ${args[@]+"${args[@]}"} 2>&1 | tee "$out"
status=${PIPESTATUS[0]}

# Each device that reports "installed" (launched or not) is in the ledger; a dry run installs nothing.
devices=()
while IFS= read -r line; do
  name=${line#== }; name=${name%%:*}
  case $name in ipad-*) dev=ipad ;; iphone-*) dev=phone ;; *) continue ;; esac
  RECORD_DEPLOY_AT=$started "$here/record-deploy.sh" "$dev" "$sha" network
  devices+=("$dev")
done < <(grep -E '^== [^:]+: installed' "$out" | grep -v 'dry run')

[ ${#devices[@]} -gt 0 ] && [ "$wait_s" -gt 0 ] || exit "$status"
# The install launched the app, which starts a session naming its build; pull until each device's shows up.
echo "deploy: checking the build ${devices[*]} report (up to ${wait_s} s)"
# Bead context-grabber-9e5c: by uptime, so a Mac asleep doesn't use up the wait and leave a device unchecked.
# shellcheck source=uptime.sh
. "$here/uptime.sh"
now=$(uptime_s) || exit "$status"
deadline=$((now + wait_s))
while :; do
  pull_err=$(env -u DEVICE "$pull_logs" "${devices[@]}" 2>&1 >/dev/null)
  check=$("$here/device-build-check.py" "${devices[@]}"); code=$?
  if ! grep -q 'NO SESSION YET\|UNKNOWN\|MISMATCH' <<<"$check" || [ "$(uptime_s)" -ge "$deadline" ]; then break; fi
  sleep 15
done
echo "$check"
if [ -n "$pull_err" ] && grep -qv ': MATCH ' <<<"$check"; then
  echo "deploy: the last log pull said:" >&2
  printf '%s\n' "$pull_err" >&2
fi
[ "$code" -eq 1 ] && exit 1
exit "$status"
