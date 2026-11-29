#!/bin/sh

if ! touch "$HOME/bearwave/.maintenance"; then
    message="Could not create the Bearwave maintenance hold."
    status=1
elif sudo -n systemctl stop bearwave-cycle.service; then
    message="The Bearwave cycle is stopped. The maintenance hold is on."
    status=0
else
    message="The maintenance hold is on, but the stop command failed."
    status=1
fi

printf '%s\n' "$message"
if command -v zenity >/dev/null 2>&1 && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    if [ "$status" -eq 0 ]; then
        zenity --info --title="Bearwave maintenance" --text="$message"
    else
        zenity --error --title="Bearwave maintenance" --text="$message"
    fi
fi
exit "$status"
