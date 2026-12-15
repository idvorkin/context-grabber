#!/usr/bin/env bash
# Story 1909: each way a build reaches a device or leaves the Mac, run for real up to its stand-ins for Xcode, the device
# and the network, with a build linked for hot reload: it stops before the first install, export, copy or upload. A plain
# build goes through the same way, so a stop is the check's and not the fixture's.
set -uo pipefail
# Bead context-grabber-bt1g (D10): this check's fake installs never reach the real collector (empty is off).
export PIPELINE_TRACES=
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(cd "$(mktemp -d)" && pwd -P) || exit
trap 'rm -rf "$tmp"' EXIT
fails=0
out=$tmp/out calls=$tmp/calls
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; sed 's/^/     /' "$out"; fails=$((fails + 1)); }
did() { grep -qx "$1" "$calls"; }
stops() { # <name> <exit>
  if [ "$2" -ne 0 ] && grep -qF 'FAIL hot check' "$out" && [ ! -s "$calls" ]; then ok "$1: stopped, nothing delivered"; else
    sed 's/^/     did: /' "$calls"
    bad "$1: stopped, nothing delivered (exit $2)"
  fi
}
goes() { # <name> <exit> <call…>
  local name=$1 code=$2 call
  shift 2
  for call in "$@"; do did "$call" || { bad "$name: a plain build goes on to $call"; return; }; done
  [ "$code" -eq 0 ] && ok "$name: a plain build goes through" || bad "$name: a plain build goes through (exit $code)"
}

printf 'int f(int x){return x;} int h(int x){return f(x);} int main(void){return h(0);}\n' >"$tmp/app.c"
/usr/bin/xcrun clang -O0 "$tmp/app.c" -o "$tmp/plain" &&
  /usr/bin/xcrun clang -O0 -Xlinker -interposable "$tmp/app.c" -o "$tmp/hot" || exit 1
repo=$tmp/repo bin=$tmp/bin home=$tmp/home
guard=$repo/native/Build/SourcePackages/checkouts/bug-kit/scripts
mkdir -p "$repo/scripts/native" "$repo/native" "$bin" "$home/bugkit/scripts" "$home/key" "$guard" "$home/builds"
cp -f "$here"/{hot.py,testflight.sh,ota.sh,deploy.sh,asc-key.sh,uptime.sh} "$repo/scripts/native/"
cp -f "$here/../../justfile" "$repo/"
printf 'settings:\n  base:\n    DEVELOPMENT_TEAM: TEAM\n    MARKETING_VERSION: "2.0.0"\n' >"$repo/native/project.yml"
printf 'native/Build/\nscripts/native/*.local\n' >"$repo/.gitignore"
printf '#!/bin/sh\nexit 0\n' | tee "$bin/xcodebuild" "$bin/xcodegen" "$guard/signing-guard.sh" "$repo/scripts/native/record-deploy.sh" >/dev/null
printf '#!/bin/sh\necho DEVICE-1\n' >"$repo/scripts/native/phone-udid.sh"
printf '#!/bin/sh\necho published >>"$CALLS"\n' >"$home/bugkit/scripts/ota-upload.sh"
printf '#!/bin/sh\necho copied >>"$CALLS"\n' >"$bin/scp"
printf '#!/bin/sh\nexit 0\n' >"$bin/ssh"
printf '#!/bin/sh\ncat "$4"\n' >"$bin/security"
cat >"$bin/xcrun" <<'S'
#!/usr/bin/env bash
case $1 in
  devicectl) echo "${*:2:3}" | tr ' ' - >>"$CALLS" ;;
  altool) echo uploaded >>"$CALLS" ;;
  *) exec /usr/bin/xcrun "$@" ;;
esac
S
# Xcode's part: the archive, the export and the device build, of the app ARCHIVED or EXPORTED names.
cat >"$repo/scripts/native/xcodebuild-log.sh" <<'S'
#!/usr/bin/env bash
app() {
  mkdir -p "$1" && cp -f "$2" "$1/GrabberNative" && cp -f "$APP_FILES"/* "$1/"
}
[ "$1" != build-device ] || printf '%s\n' "$@" >"$CALLS.build-args"
name=$1 archive='' export=''
while [ $# -gt 1 ]; do
  case $1 in -archivePath) archive=$2 ;; -exportPath) export=$2 ;; esac
  shift
done
if [ "$name" = build-device ]; then app native/Build/Build/Products/Debug-iphoneos/GrabberNative.app "$ARCHIVED"
elif [ -z "$export" ]; then
  mkdir -p "$archive"
  [ "$ARCHIVED" = none ] || app "$archive/Products/Applications/GrabberNative.app" "$ARCHIVED"
else
  [ "$EXPORTED" = "$ARCHIVED" ] && echo exported >>"$CALLS"
  app "$export/Payload/GrabberNative.app" "$EXPORTED" && (cd "$export" && zip -qr GrabberNative.ipa Payload)
fi
S
chmod +x "$bin"/* "$guard"/* "$repo"/scripts/native/* "$home"/bugkit/scripts/*
git init -q -b main "$repo" && git -C "$repo" add -A && git -C "$repo" -c user.name=t -c user.email=t@t commit -qm one &&
  git clone -q --bare "$repo" "$tmp/origin.git" && git -C "$repo" remote add origin "$tmp/origin.git" || exit 1
echo 00008888-0123456789ABCDEF >"$repo/scripts/native/ipad-udid.local"
mkdir "$tmp/files"
cat >"$tmp/files/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>2.0.0</string><key>CFBundleVersion</key><string>1</string><key>GitSha</key><string>$(git -C "$repo" rev-parse --short HEAD)</string></dict></plist>
P
cat >"$tmp/files/embedded.mobileprovision" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>Name</key><string>p</string><key>ProvisionedDevices</key><array><string>00008888-0123456789ABCDEF</string></array><key>ExpirationDate</key><date>2027-11-20T00:00:00Z</date></dict></plist>
P
echo key >"$home/key/AuthKey_T.p8"
deliver() { # <archived> <exported> <command…>
  local archived=$1 exported=$2
  shift 2
  rm -rf "$repo/native/Build/Archives" "$repo/native/Build/Export" "$repo/native/Build/Build"
  : >"$calls"
  (cd "$repo" && env -u BUILD_NUMBER HOME="$home" BUG_KIT="$home/bugkit" PATH="$bin:$PATH" CALLS="$calls" \
    APP_FILES="$tmp/files" ARCHIVED="$archived" EXPORTED="$exported" TESTFLIGHT_LOCAL="$tmp/none" OTA_LOCKED=1 \
    OTA_HOST=me@box OTA_DIR="$home/builds" "$@") >"$out" 2>&1
}
key=(env ASC_KEY_ID=K ASC_ISSUER_ID=I ASC_KEY_PATH="$home/key/AuthKey_T.p8")
# Bead context-grabber-srvp: the upload comes, so its 300 s is a guard only a hang reaches, not a speed test (4ytu).
settled() { local n=0; until did published || [ $n -ge 3000 ]; do n=$((n + 1)); sleep 0.1; done; }

deliver "$tmp/hot" "$tmp/hot" just native-run-device
stops "the cable" $?
deliver "$tmp/plain" "" just native-run-device
code=$?
if grep -qFx 'over the air: publishing the build to /builds in the background' "$out"; then settled; fi
goes "the cable" $code device-install-app device-process-launch published
# Story 1973: with the App Store Connect key, the cable build carries it right after -allowProvisioningUpdates and never
# prints it; without one, no key flags. ($calls.build-args is the device build's arguments, from the stand-in above.)
grep -qx -- '-authenticationKeyPath' "$calls.build-args" && bad "the cable, no key: no key flags" || ok "the cable, no key: no key flags"
grep -qF "provisioning with Xcode's Apple ID" "$out" && ok "the cable, no key: says Xcode's Apple ID" || bad "the cable, no key: says Xcode's Apple ID"
deliver "$tmp/plain" "" "${key[@]}" just native-run-device
code=$?
if grep -qFx 'over the air: publishing the build to /builds in the background' "$out"; then settled; fi
want=$(printf '%s\n' -allowProvisioningUpdates -authenticationKeyPath "$home/key/AuthKey_T.p8" -authenticationKeyID K \
  -authenticationKeyIssuerID I -allowProvisioningDeviceRegistration)
if grep -A7 -x -- '-allowProvisioningUpdates' "$calls.build-args" | diff -q - <(echo "$want") >/dev/null && [ "$code" -eq 0 ]; then
  ok "the cable, with a key: the build carries it after -allowProvisioningUpdates"
else sed 's/^/     arg: /' "$calls.build-args"; bad "the cable, with a key: the build carries it after -allowProvisioningUpdates (exit $code)"; fi
grep -qF "provisioning with the App Store Connect key" "$out" && ok "the cable, with a key: says so" || bad "the cable, with a key: says so"
grep -qF "AuthKey_T" "$out" && bad "the cable, with a key: the key's path is never printed" || ok "the cable, with a key: the key's path is never printed"

for mode in --archive-only --export-only; do
  deliver "$tmp/hot" "$tmp/hot" scripts/native/testflight.sh "$mode"
  stops "testflight $mode, a hot archive" $?
done
deliver "$tmp/hot" "$tmp/hot" "${key[@]}" scripts/native/testflight.sh
stops "testflight, a hot archive" $?
deliver "$tmp/plain" "$tmp/hot" "${key[@]}" scripts/native/testflight.sh
stops "testflight, a hot package" $?
deliver none "$tmp/plain" "${key[@]}" scripts/native/testflight.sh
stops "testflight, an archive with no app" $?
deliver "$tmp/plain" "$tmp/plain" "${key[@]}" scripts/native/testflight.sh
goes testflight $? exported uploaded

# ota archives through `just testflight`; the second and third archives are put in place by a `just` that skips its check.
deliver "$tmp/hot" "$tmp/hot" scripts/native/ota.sh
code=$?; cat "$repo/native/Build/logs/ota-testflight.log" >>"$out"
stops "ota, a hot archive" $code
cat >"$bin/just-archived" <<'S'
#!/usr/bin/env bash
scripts/native/xcodebuild-log.sh testflight-archive x -archivePath "$(echo native/Build/Archives/"$(scripts/native/testflight.sh --archive-only --dry-run | sed -n 's#^  archive: native/Build/Archives/##p')")" archive
S
chmod +x "$bin/just-archived"; mkdir "$tmp/bin2"; mv "$bin/just-archived" "$tmp/bin2/just"
deliver "$tmp/hot" "$tmp/hot" env PATH="$tmp/bin2:$bin:$PATH" scripts/native/ota.sh
stops "ota, a hot archive that is already there" $?
deliver "$tmp/plain" "$tmp/hot" env PATH="$tmp/bin2:$bin:$PATH" scripts/native/ota.sh
stops "ota, a hot package" $?
deliver "$tmp/plain" "$tmp/plain" scripts/native/ota.sh
goes ota $? exported copied

# deploy: BugKit's deploy-all builds and installs in one go, so the stop is the project's build phase, taken here from the
# project XcodeGen makes of native/project.yml. This deploy-all keeps BugKit's order: a failed build installs nothing.
mkdir "$tmp/project"
phase=$tmp/phase
(cd "$here/../../native" && xcodegen --quiet --spec project.yml --project "$tmp/project" --project-root .) >"$out" 2>&1 &&
  plutil -convert json -o "$tmp/project.json" "$tmp/project/GrabberNative.xcodeproj/project.pbxproj" &&
  python3 - "$tmp/project.json" "$phase" <<'PY' || bad "the project is made from native/project.yml"
import json, sys
objects = json.load(open(sys.argv[1]))["objects"]
app = next(o for o in objects.values() if o["isa"] == "PBXNativeTarget" and o["name"] == "GrabberNative")
phases = [objects[p] for p in app["buildPhases"]]
last = phases[-1]
assert last["isa"] == "PBXShellScriptBuildPhase" and last["alwaysOutOfDate"] in (1, "1")
assert sum(p["isa"] == "PBXCopyFilesBuildPhase" for p in phases[:-1]) >= 2
open(sys.argv[2], "w").write(last["shellScript"])
PY
cat >"$tmp/deploy-all" <<'S'
#!/usr/bin/env bash
app=$BUILT/GrabberNative.app
rm -rf "$app" && mkdir -p "$app" && cp -f "$ARCHIVED" "$app/GrabberNative"
PLATFORM_NAME=iphoneos SRCROOT=$REPO/native TARGET_BUILD_DIR=$BUILT WRAPPER_NAME=GrabberNative.app /bin/sh "$PHASE" ||
  { echo "build failed: nothing installed"; exit 65; }
echo installed >>"$CALLS"
S
chmod +x "$tmp/deploy-all"
deploy=(env DEPLOY_ALL="$tmp/deploy-all" DEPLOY_REPO="$repo" DEPLOY_CHECK_WAIT=0 BUILT="$tmp/products" REPO="$repo" PHASE="$phase" scripts/native/deploy.sh)
deliver "$tmp/hot" "" "${deploy[@]}"
stops "deploy" $?
deliver "$tmp/plain" "" "${deploy[@]}"
goes deploy $? installed
PLATFORM_NAME=iphonesimulator SRCROOT=$repo/native TARGET_BUILD_DIR=$tmp/none WRAPPER_NAME=x.app /bin/sh "$phase" >"$out" 2>&1 &&
  ok "a simulator build isn't checked by the phase" || bad "a simulator build isn't checked by the phase"
[ "$fails" -eq 0 ] || { echo "$fails failed"; exit 1; }
