#!/usr/bin/env bash
# Story 1915 (bead context-grabber-0um2): the real pull-logs.sh against a fake xcrun; no device is touched. Only the
# device named is read, an iPad's files land in ipad/, and logs and crashes come with no bug report yet.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home"
cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
# devicectl: a phone with no report yet, an iPad with one, a spare iPhone listed first. Unknown devices fail.
what="$2 $3 $4"
while [ $# -gt 0 ]; do
  case "$1" in --device) dev=$2 ;; --source) src=$2 ;; --destination) dst=$2 ;; --json-output) json=$2 ;; esac
  shift
done
echo "${dev:-list}" >>"$FAKE_CALLS"
if [ "$what" = "device info details" ]; then
  case "$dev" in
    "My Phone" | Spare) type=iPhone ;;
    "My iPad") type=iPad ;;
    *) echo "ERROR: The specified device was not found. (Name: $dev)" >&2; exit 1 ;;
  esac
  echo "{\"result\":{\"hardwareProperties\":{\"deviceType\":\"$type\"},\"properties\":{\"hardware\":{\"deviceType\":\"$type\"}}}}" >"$json"
  exit 0
fi
if [ "${what% *}" = "list devices" ]; then
  echo '{"result":{"devices":[{"identifier":"Spare","hardwareProperties":{"reality":"physical","deviceType":"iPhone"}},{"identifier":"My Phone","hardwareProperties":{"reality":"physical","deviceType":"iPhone"}},{"identifier":"My iPad","hardwareProperties":{"reality":"physical","deviceType":"iPad"}}]}}' >"$json"
  exit 0
fi
if [ "$dev" = Nobody ]; then echo "ERROR: The specified device was not found. (Name: $dev)" >&2; exit 1; fi
case "$dev $src ${FAKE_CRASHES:-}" in
  *" Documents/crashes none") echo "ERROR: error 7000 (0x1B58)" >&2; exit 1 ;;
  *" Documents/crashes broken") echo "ERROR: lost $dev (00000000-0000000000000001)" >&2; exit 1 ;;
esac
case "$dev $src" in
  "My iPad Documents/bugs.jsonl") echo '{"reported_at":"t","note":"from the iPad"}' >"$dst" ;;
  *" Documents/logs" | *" Documents/crashes" | "My iPad Documents/bugs")
    mkdir -p "$dst"
    echo "$dev" >"$dst/from-$(basename "$src")" ;;
  *)
    echo "ERROR: Failed to retrieve the file node (com.apple.dt.CoreDeviceError error 7000 (0x1B58))" >&2
    exit 1 ;;
esac
FAKE
chmod +x "$tmp/bin/xcrun"
logs="$tmp/home/tmp/agent/grabber-logs"
failed=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: wanted '$2', got '$3'"; cat "$tmp/out"; failed=1; fi; }
from() { cat "$logs/$1/$2/from-$2" 2>/dev/null; }
read_from() { grep -vx list "$tmp/calls" | LC_ALL=C sort -u | paste -sd, -; }
# PHONE_ID and IPAD_ID stand for the gitignored id files. bash 3.2 (macOS's) runs the script.
pull() {  # DEVICE, then pull-logs.sh's arguments
  local device=$1; shift
  : >"$tmp/calls"
  env -u DEVICE -u IPAD HOME="$tmp/home" PATH="$tmp/bin:$PATH" FAKE_CALLS="$tmp/calls" \
    PHONE_ID="${BAD_PHONE:-My Phone}" IPAD_ID="My iPad" ${device:+DEVICE="$device"} /bin/bash "$here/pull-logs.sh" "$@" >"$tmp/out" 2>&1
}

pull ""
check "with nothing named it finishes" 0 $?
check "with nothing named only the phone is read" "My Phone" "$(read_from)"
check "the phone's logs come with no report" "My Phone" "$(from phone logs)"
check "the phone's crashes come with no report" "My Phone" "$(from phone crashes)"
check "no other device's folder appears" "phone" "$(ls "$logs" | xargs)"

echo '{"reported_at":"old","note":"old phone report"}' >"$logs/phone/bugs.jsonl"
pull ""
check "an old report file isn't listed as this pull's" 0 "$(grep -c 'old phone report' "$tmp/out")"

cp -R "$logs/phone" "$tmp/phone-before"
pull "My iPad"
check "DEVICE naming the iPad finishes" 0 $?
check "only that iPad is read" "My iPad" "$(read_from)"
check "its logs land in ipad/" "My iPad" "$(from ipad logs)"
check "its report evidence lands in ipad/" "My iPad" "$(from ipad bugs)"
check "its report is listed" 1 "$(grep -c 'from the iPad' "$tmp/out")"
check "phone/ is left alone" "" "$(diff -r "$tmp/phone-before" "$logs/phone" 2>&1)"

rm -rf "$logs/ipad"
pull "" ipad
check "the word ipad reads the configured iPad" "My iPad" "$(read_from)"
pull "" phone ipad
check "both words read both" "My Phone,My iPad" "$(read_from)"
pull "Spare"
check "DEVICE naming a spare iPhone reads only it" "Spare" "$(read_from)"

pull "Nobody"
check "an unknown DEVICE fails" 1 "$([ $? -ne 0 ] && echo 1)"
check "and says why" 1 "$(grep -c 'not found' "$tmp/out")"
check "without the id" 0 "$(grep -c 'Nobody' "$tmp/out")"
rm -rf "$logs/phone"; mkdir -p "$logs/phone/logs" "$logs/phone/crashes"
touch "$logs/phone/logs/old" "$logs/phone/crashes/old"
pull ""
check "old logs and crashes aren't counted with the new" 1 "$(grep -c '== phone: 1 logs, 1 crash files' "$tmp/out")"
check "the new crash joins the old one" "from-crashes old" "$(ls "$logs/phone/crashes" | xargs)"
FAKE_CRASHES=none pull ""
check "a phone with no crash files finishes" 0 $?
check "and counts none of the Mac's old ones" 1 "$(grep -c '== phone: 1 logs, 0 crash files' "$tmp/out")"
FAKE_CRASHES=broken pull ""
check "a failed crashes copy fails" 1 $?
check "and counts none of the Mac's old ones either" 1 "$(grep -c '== phone: 1 logs, 0 crash files' "$tmp/out")"
check "and its error shows no id" 0 "$(grep -c '0000000000000001\|My Phone' "$tmp/out")"
check "old files stay on the Mac" 2 "$(ls "$logs/phone/logs/old" "$logs/phone/crashes/old" | wc -l | tr -d ' ')"
rm -rf "$logs/phone"; mkdir -p "$logs/phone/logs"; touch "$logs/phone/logs/old"
BAD_PHONE=Nobody pull ""
check "a phone that can't be reached fails" 1 "$([ $? -ne 0 ] && echo 1)"
check "it isn't called a phone with no report" 0 "$(grep -c 'no report yet' "$tmp/out")"
check "it is named as not reachable" 1 "$(grep -c '== phone: not reachable' "$tmp/out")"
check "old files on the Mac aren't counted" 0 "$(grep -c ' logs, ' "$tmp/out")"
pull "My iPad" ipad
check "DEVICE and a word together are a usage error" 64 $?
pull "" watch
check "an unknown word is a usage error" 64 $?
exit "$failed"
