#!/usr/bin/env bash
# Tests the Digirig Zero profile (radios/digirig-zero.conf) and serial-line PTT
# (PTT_METHOD = rts) in deploy_igate.sh, against a fake sysfs tree, with no
# hardware and no root:
#
#   bash tests/test_zero_profile.sh
#
# Runs in a scratch copy of the gateway's files, so the repository's own
# igate.local.conf and run/ are never touched.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
pass=0 fail=0
is() {  # description actual expected
  if [[ "$2" == "$3" ]]; then pass=$((pass + 1)); echo "  ok    $1"
  else fail=$((fail + 1)); echo "  FAIL  $1"; echo "        got:      $2"; echo "        expected: $3"; fi
}
has() {  # description haystack needle
  if grep -qF -- "$3" <<<"$2"; then pass=$((pass + 1)); echo "  ok    $1"
  else fail=$((fail + 1)); echo "  FAIL  $1"; echo "        missing: $3"; echo "$2" | sed 's/^/        | /' | head -8; fi
}

R="$WORK/repo"
mkdir -p "$R" "$WORK/sys/class/sound/card1" "$WORK/empty/class/sound"
cp "$HERE"/deploy_igate.sh "$R"/
# A public copy ships the placeholder N0CALL, which deploy refuses; use the
# licensee's own call in the test copy.
sed 's/N0CALL/KD3CCO/g' "$HERE"/igate.conf > "$R"/igate.conf
cp -r "$HERE"/radios "$R"/
printf 'IGLOGIN_PASSCODE = 12345\n' > "$R/igate.secrets"
echo DigirigZero > "$WORK/sys/class/sound/card1/id"
grep -v '^main "\$@"$' "$R/deploy_igate.sh" > "$R/dl_src.sh"
run() {  # sysfs local-conf-lines... ; then a bash snippet on stdin
  local sys="$1"; shift
  printf '%s\n' "$@" > "$R/igate.local.conf"
  (cd "$R" && IGATE_SYSFS_ROOT="$sys" bash -c "source ./dl_src.sh; $(cat)" 2>&1)
}

echo "config listing"
out="$(cd "$R" && printf 'DEPLOY_MODE = bare-metal\nRADIO = digirig-zero\n' > igate.local.conf && IGATE_SYSFS_ROOT="$WORK/sys" ./deploy_igate.sh config 2>&1)"
has "the profile validates" "$out" "Config OK"
has "PTT is RTS on ttySC0" "$out" "PTT_DEVICE       = /dev/ttySC0 (RTS line, driven by Direwolf)"
has "no CAT" "$out" "CAT_DEVICE       = not used (CAT = none)"
has "the named port A device" "$out" "ADEVICE          = radioA"

echo "rendered direwolf.conf"
run "$WORK/sys" "DEPLOY_MODE = bare-metal" "RADIO = digirig-zero" <<<'load_and_resolve; validate_config; render_conf' >/dev/null
conf="$(cat "$R/run/direwolf.conf")"
has "ADEVICE radioA" "$conf" "ADEVICE   radioA"
has "PTT line" "$conf" "PTT /dev/ttySC0 RTS"
is "exactly one PTT line" "$(grep -c '^PTT' <<<"$conf")" "1"

echo "device lookups"
is "card found by ALSA_CARD_ID" \
  "$(run "$WORK/sys" "DEPLOY_MODE = bare-metal" "RADIO = digirig-zero" <<<'load_and_resolve; audio_card_number')" "1"
is "a missing UART is reported" \
  "$(run "$WORK/sys" "DEPLOY_MODE = bare-metal" "RADIO = digirig-zero" <<<'load_and_resolve; radio_devices_missing')" "/dev/ttySC0"
is "a missing card and UART are both reported" \
  "$(run "$WORK/empty" "DEPLOY_MODE = bare-metal" "RADIO = digirig-zero" <<<'load_and_resolve; radio_devices_missing')" \
  "sound-card-DigirigZero /dev/ttySC0"
out="$(run "$WORK/empty" "DEPLOY_MODE = bare-metal" "RADIO = digirig-zero" <<<'load_and_resolve; require_audio_device; echo STARTED')"
has "up refuses without the card" "$out" "DigirigZero, which is not present"
is "and does not go on" "$(grep -c STARTED <<<"$out")" "0"

echo "refusals"
out="$(run "$WORK/sys" "DEPLOY_MODE = bare-metal" "RADIO = digirig-zero" "PTT_DEVICE = /dev/snd/x" <<<'load_and_resolve; validate_config; echo VALID')"
has "PTT_DEVICE must be a tty" "$out" "needs PTT_DEVICE = /dev/ttyXXX"
is "and the config is not accepted" "$(grep -c VALID <<<"$out")" "0"
out="$(run "$WORK/sys" "DEPLOY_MODE = docker" "RADIO = digirig-zero" <<<'load_and_resolve; require_serial_ptt_device; echo STARTED')"
has "docker is refused" "$out" "runs bare metal only"
is "and does not go on" "$(grep -c STARTED <<<"$out")" "0"
out="$(run "$WORK/sys" "DEPLOY_MODE = bare-metal" "RADIO = digirig-zero" <<<'load_and_resolve; require_serial_ptt_device; echo STARTED')"
has "a missing UART is refused at up" "$out" "PTT_DEVICE = '/dev/ttySC0' does not exist"

echo "the Digirig Lite profile is unaffected"
run "$WORK/sys" "DEPLOY_MODE = bare-metal" "RADIO = digirig" <<<'load_and_resolve; validate_config; render_conf' >/dev/null
conf="$(cat "$R/run/direwolf.conf")"
has "still CM108 PTT" "$conf" "PTT CM108 3"
is "no RTS line" "$(grep -c 'RTS$' <<<"$conf")" "0"

echo
echo "${pass} passed, ${fail} failed"
(( fail == 0 )) && echo "ALL PASS"
exit $(( fail > 0 ))
