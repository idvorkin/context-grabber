#!/usr/bin/env bash
# Story 1909: the device build's own hot-reload phase (native/project.yml), on real unsigned builds for a generic iOS
# device: a plain one passes, one linked for hot reload fails with "FAIL hot check", and a plain one is built again last,
# so these products are never left hot-linked. Its own derived data, never native/Build. Takes a build lane.
# Usage: scripts/native/test-hot-device-build.sh   (`just hot-device-check`; about one cold build and two warm ones)
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
[ -n "${BUILD_LANE:-}" ] || exec scripts/native/build-lane.sh run "$0" "$@"
derived=native/Build/hot-device-check logs=native/Build/hot-device-check/logs
mkdir -p "$logs"
fails=0
build() { # <name> <extra settings…>
  local name=$1
  shift
  xcodebuild -project native/GrabberNative.xcodeproj -scheme GrabberNative -configuration Debug \
    -destination generic/platform=iOS -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO "$@" build \
    2>&1 | sed -u -E 's/(X-Apple-GS-Token|DSESSIONID)([:=] *)[^ ;]+/\1\2<filtered>/g' >"$logs/$name.log"
  return "${PIPESTATUS[0]}"
}
just native-project || exit 1
if build plain && ! grep -q 'FAIL hot check' "$logs/plain.log"; then echo "ok   a plain device build passes"; else
  echo "FAIL a plain device build passes ($logs/plain.log)"; fails=1
fi
if ! build hot "OTHER_LDFLAGS=\$(inherited) -Xlinker -interposable" && grep -q 'FAIL hot check' "$logs/hot.log"; then
  echo "ok   a device build linked for hot reload fails:"; grep 'FAIL hot check' "$logs/hot.log" | sort -u | sed 's/^/     /'
else
  echo "FAIL a device build linked for hot reload fails ($logs/hot.log)"; fails=1
fi
if build again && ! grep -q 'FAIL hot check' "$logs/again.log"; then echo "ok   a plain build again leaves plain products"; else
  echo "FAIL a plain build again leaves plain products ($logs/again.log)"; fails=1
fi
exit "$fails"
