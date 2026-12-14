#!/usr/bin/env bash
# Story 1627: a lane's simulator runs slim. simslim (https://github.com/MobAI-App/simslim, a Homebrew tap Igor installs
# by hand) turns off the background daemons a test run never needs. The state persists across reboots, so this only
# acts on a simulator that isn't in the asked-for profile yet.
# Story 1932 (bead context-grabber-w29m): each UI test group declares the services it needs (sim-needs.txt), and each
# set of services is a committed simslim profile (sim-profiles/<name>.json). This brings the simulator to exactly the
# union of the profiles it is given: `slim` keeps nothing, and is what a caller that declares nothing gets (bead
# context-grabber-c7wt; the needs check and the simulator rung catch one that needed more); `kit` is story 1627's
# keep-list (Siri, Health, iCloud, Photos, Widgets and com.apple.linkd).
# Measured 2026-12-10 on lane 1's iPad Pro 11-inch (M5), idle a minute after each switch: 4.61 GB footprint with the
# kit on, 2.87 GB fully slim. Slimming saves memory, not test time (story 1627's paired runs).
# A booted simulator switches in place (simslim enable/disable, a few seconds, no reboot); a reboot (simslim on) only
# when that doesn't reach the profile, as on a simulator never slimmed.
# Usage: sim-slim.sh <udid> [profile…]; with no profile, SIM_PROFILES (names, space- or comma-separated), else slim.
# Run it where that lane's simulator is yours (inside its build lane; sim-boot.sh calls it).
# Never fails the caller: no simslim, SIM_SLIM=0, an unknown profile or a failed slim each print one line and exit 0.
# A reboot slim waits for the boot again (bootstatus -b) and fails if the simulator isn't back up.
# SIMSLIM (default: simslim on PATH) is the binary, SIM_PROFILE_DIR the profiles' folder, for the self-test.
set -uo pipefail
udid=${1:?simulator udid}
shift
[ "${SIM_SLIM:-1}" = 0 ] && exit 0
bin=${SIMSLIM:-simslim}
command -v "$bin" >/dev/null 2>&1 || exit 0
dir=${SIM_PROFILE_DIR:-$(dirname "$0")/sim-profiles}
names=("$@")
[ ${#names[@]} -gt 0 ] || read -ra names <<<"$(tr ',' ' ' <<<"${SIM_PROFILES:-slim}")"
[ ${#names[@]} -gt 0 ] || names=(slim)
files=()
for n in "${names[@]}"; do
  [ -f "$dir/$n.json" ] || { echo "sim-slim: no profile '$n' in $dir; $udid is left as it is" >&2; exit 0; }
  files+=("$dir/$n.json")
done
label=$(printf '%s\n' "${names[@]}" | sort -u | paste -sd+ -)
# The union of the profiles, as one profile file for simslim (it checks the categories and daemons itself).
profile=$(mktemp "${TMPDIR:-/tmp}/sim-slim.XXXXXX")
trap 'rm -f "$profile"' EXIT
jq -s --arg name "$label" '{name: $name, description: "the union of \($name)",
  except: ([.[].except[]] | unique), keep: ([.[].keep[]] | unique)}' "${files[@]}" >"$profile" || {
  echo "sim-slim: couldn't read the profiles ${names[*]}; $udid is left as it is" >&2
  exit 0
}
# verify exits 0 when the simulator's disables already match this profile exactly.
"$bin" verify "$udid" --profile "$profile" >/dev/null 2>&1 && exit 0
start=$SECONDS
# In place: what the kit keeps and this profile doesn't goes off, what this profile keeps comes on. The kit is every
# service a profile here keeps (sim-needs.py check holds every profile inside it).
if xcrun simctl list devices booted 2>/dev/null | grep -qF "($udid)"; then
  off=$(jq -rs '(.[0].except - .[1].except) | sort | join(",")' "$dir/kit.json" "$profile")
  offd=$(jq -rs '(.[0].keep - .[1].keep) | sort | join(" ")' "$dir/kit.json" "$profile")
  on=$(jq -r '.except | join(",")' "$profile")
  ond=$(jq -r '.keep | join(" ")' "$profile")
  # shellcheck disable=SC2086  # the daemons are separate arguments
  if [ -n "$off$offd" ]; then "$bin" disable "$udid" $off $offd >/dev/null 2>&1; fi
  # shellcheck disable=SC2086
  if [ -n "$on$ond" ]; then "$bin" enable "$udid" $on $ond >/dev/null 2>&1; fi
  if "$bin" verify "$udid" --profile "$profile" >/dev/null 2>&1; then
    echo "sim-slim: switched $udid to $label in place in $((SECONDS - start)) s"
    exit 0
  fi
fi
if "$bin" on "$udid" --profile "$profile" >/dev/null 2>&1; then
  echo "sim-slim: slimmed $udid to $label (rebooted) in $((SECONDS - start)) s"
  "$(dirname "$0")/simctl-timed.sh" bootstatus "$udid" -b >/dev/null
  status=$?
  [ "$status" -eq 0 ] || { echo "the simulator $udid did not boot after its slim" >&2; exit "$status"; }
else
  echo "sim-slim: simslim couldn't slim $udid to $label; it runs as it was (simslim off $udid undoes a partial slim)" >&2
fi
exit 0
