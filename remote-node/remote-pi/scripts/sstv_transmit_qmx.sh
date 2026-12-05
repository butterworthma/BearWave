#!/usr/bin/env bash
set -euo pipefail

# BearWave SSTV QMX transmit helper.
#
# This script is called by the remote-node Python application after a trap alarm
# has already been acknowledged over JS8Call. It keys the QMX, plays one encoded
# SSTV WAV file, and then releases PTT. Image transmission is best-effort; the
# JS8 alarm/ACK path remains the reliable part of the system.

if [ "${BEARWAVE_RADIO:-qdx}" != qmx ]; then
  echo "[SSTV_TX] ERROR: SSTV requires the QMX profile" >&2
  exit 1
fi

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <sstv-wav>" >&2
  exit 2
fi

WAV_PATH="$1"

# Strip a stray carriage return. This protects manual invocations pasted from
# Windows terminals and avoids a confusing "file not found" when the path is
# otherwise correct.
WAV_PATH="${WAV_PATH%$'\r'}"

# SSTV uses the QMX model. The device, speed, and audio card can be overridden.
RIG_MODEL=2057
RIG_DEVICE="${BEARWAVE_SSTV_RIG_DEVICE:-${BEARWAVE_CAT_PORT:-/dev/ttyACM0}}"
RIG_SPEED="${BEARWAVE_SSTV_RIG_SPEED:-${BEARWAVE_CAT_BAUD:-4800}}"
AUDIO_DEVICE="${BEARWAVE_SSTV_AUDIO_DEVICE:-plughw:CARD=Transceiver,DEV=0}"
PTT_SETTLE_S="${BEARWAVE_SSTV_PTT_SETTLE_S:-0.5}"
TX_GAIN="${BEARWAVE_SSTV_TX_GAIN:-1.0}"
PLAYBACK_WAV="${WAV_PATH}"
TMP_WAV=""

if [ ! -f "${WAV_PATH}" ]; then
  echo "[SSTV_TX] ERROR: WAV file not found: ${WAV_PATH}" >&2
  exit 1
fi

if ! command -v rigctl >/dev/null 2>&1; then
  echo "[SSTV_TX] ERROR: rigctl is not installed or not on PATH" >&2
  exit 1
fi

if ! command -v aplay >/dev/null 2>&1; then
  echo "[SSTV_TX] ERROR: aplay is not installed or not on PATH" >&2
  exit 1
fi

cat_cmd=(timeout 8 rigctl -m "$RIG_MODEL" -r "$RIG_DEVICE" -s "$RIG_SPEED")
set_mode() {
  local result
  result=$("${cat_cmd[@]}" M "$1" 0 m) || return 1
  if [[ ${result%%$'\n'*} != "$1" ]]; then
    echo "[SSTV_TX] Unexpected mode readback: $result" >&2
    return 1
  fi
  echo "[SSTV_TX] Verified QMX mode $1"
}

cleanup() {
  local rc=$? restored=0
  trap - EXIT
  trap '' INT TERM HUP
  for attempt in 1 2 3; do
    if "${cat_cmd[@]}" T 0 && [[ $("${cat_cmd[@]}" t) == 0 ]] && set_mode PKTLSB; then
      restored=1
      break
    fi
    sleep 1
  done
  if (( ! restored )); then
    echo "[SSTV_TX] ERROR: Could not verify PTT off and PKTLSB" >&2
    rc=1
  fi
  if [[ -n $TMP_WAV ]]; then rm -f -- "$TMP_WAV"; fi
  exit "$rc"
}

[[ $("${cat_cmd[@]}" t) == 0 ]] || { echo "[SSTV_TX] QMX is not confirmed in receive" >&2; exit 1; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

if [ "${TX_GAIN}" != "1" ] && [ "${TX_GAIN}" != "1.0" ]; then
  # Optional per-SSTV gain control. During bench testing the received SSTV level
  # was tuned independently from JS8Call, so gain is kept local to this helper.
  if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "[SSTV_TX] ERROR: ffmpeg is required when BEARWAVE_SSTV_TX_GAIN=${TX_GAIN}" >&2
    exit 1
  fi

  TMP_WAV="$(mktemp --suffix=.wav /tmp/bearwave-sstv-tx.XXXXXX)"
  echo "[SSTV_TX] Preparing attenuated playback copy gain=${TX_GAIN}: ${TMP_WAV}"
  ffmpeg -hide_banner -loglevel error -y -i "${WAV_PATH}" -af "volume=${TX_GAIN}" -ar 48000 -ac 1 "${TMP_WAV}"
  PLAYBACK_WAV="${TMP_WAV}"
fi

set_mode USB
# Use BearWave's existing pyserial environment for the QMX-specific source command.
"$(dirname "$0")/../.venv/bin/python" - "$RIG_DEVICE" "$RIG_SPEED" <<'PY'
import sys
import time
import serial

with serial.Serial(sys.argv[1], int(sys.argv[2]), timeout=2, write_timeout=2) as radio:
    radio.write(b"SS0;")
    radio.flush()
    time.sleep(0.25)
    radio.reset_input_buffer()
    radio.write(b"SS;")
    reply = radio.read_until(b";")
    if reply != b"SS0;":
        raise SystemExit(f"[SSTV_TX] Unexpected SSB input readback: {reply!r}")
    print("[SSTV_TX] Verified USB sound-card input")
PY

"${cat_cmd[@]}" T 1
sleep "$PTT_SETTLE_S"
echo "[SSTV_TX] Playing $PLAYBACK_WAV to $AUDIO_DEVICE"
aplay -D "$AUDIO_DEVICE" "$PLAYBACK_WAV"
