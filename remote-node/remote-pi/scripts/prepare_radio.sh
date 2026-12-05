#!/usr/bin/env bash
set -u

if [ "$#" -ne 5 ]; then
  echo "Usage: $0 <rig-model> <cat-port> <cat-baud> <dial-hz> <hamlib-mode>" >&2
  exit 2
fi

cat_cmd=(timeout 15 rigctl -m "$1" -r "$2" -s "$3")
if ! readback="$("${cat_cmd[@]}" f m)"; then
  echo "[BOOT] ERROR: Radio CAT configuration failed" >&2
  exit 1
fi

mapfile -t fields <<< "$readback"
if [[ ! ${fields[0]:-} =~ ^[1-9][0-9]*$ || ! ${fields[1]:-} =~ ^[A-Z][A-Z0-9-]*$ ]]; then
  echo "[BOOT] ERROR: Invalid QMX frequency or mode readback" >&2
  exit 1
fi
echo "[BOOT] QMX reported ${fields[0]} Hz, mode ${fields[1]}"
changes=()
[[ ${fields[0]} == "$4" ]] || changes+=(F "$4")
[[ ${fields[1]} == "$5" ]] || changes+=(M "$5" 0)
if (( ${#changes[@]} == 0 )); then
  echo "[BOOT] QMX frequency and mode already correct; skipped CAT writes"
  exit 0
fi
echo "[BOOT] QMX CAT changes: ${changes[*]}"
if ! readback="$("${cat_cmd[@]}" "${changes[@]}" f m)"; then
  echo "[BOOT] ERROR: QMX CAT update failed" >&2
  exit 1
fi
mapfile -t fields <<< "$readback"
if [[ "${fields[0]:-}" != "$4" || "${fields[1]:-}" != "$5" ]]; then
  printf '[BOOT] ERROR: Radio frequency or mode readback did not match: %q\n' "$readback" >&2
  exit 1
fi

echo "[BOOT] Verified radio at ${fields[0]} Hz in ${fields[1]} mode"
