#!/usr/bin/env bash
set -u

if [ "$#" -ne 5 ]; then
  echo "Usage: $0 <rig-model> <cat-port> <cat-baud> <dial-hz> <hamlib-mode>" >&2
  exit 2
fi

if ! readback="$(timeout 15 rigctl -m "$1" -r "$2" -s "$3" F "$4" M "$5" 0 f m)"; then
  echo "[BOOT] ERROR: Radio CAT configuration failed" >&2
  exit 1
fi

mapfile -t fields <<< "$readback"
if [[ "${fields[0]:-}" != "$4" || "${fields[1]:-}" != "$5" ]]; then
  printf '[BOOT] ERROR: Radio frequency or mode readback did not match: %q\n' "$readback" >&2
  exit 1
fi

echo "[BOOT] Verified radio at ${fields[0]} Hz in ${fields[1]} mode"
