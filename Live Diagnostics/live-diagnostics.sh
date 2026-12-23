#!/usr/bin/env bash
# DESC: Live Diagnostics (Pauses VLC While Open)
set -euo pipefail

WAS_RUNNING=0
if systemctl is-active --quiet vitadock.service 2>/dev/null; then
    WAS_RUNNING=1
    systemctl stop vitadock.service 2>/dev/null || true
fi

# Make sure no stray cvlc/vlc window stays stacked above the terminal
pkill -f "cvlc.*vitavideo" 2>/dev/null || true

restore_dock() {
    if [[ "$WAS_RUNNING" -eq 1 && -e /dev/vitavideo ]]; then
        systemctl start vitadock.service 2>/dev/null || true
    fi
}
trap restore_dock EXIT INT TERM

VIDEO_STATUS="Disconnected"
if [[ -e /dev/vitavideo ]]; then
    VIDEO_STATUS="Connected ($(readlink -f /dev/vitavideo))"
fi

AUDIO_STATUS="Not detected (vitadock.sh fallback: hw:2,0)"
if command -v arecord >/dev/null 2>&1; then
    FOUND_AUDIO=$(arecord -l 2>/dev/null | grep -iE '^card [0-9]+:.*(vitastream|psvita|vita)' | head -n 1 || true)
    if [[ -n "$FOUND_AUDIO" ]]; then
        AUDIO_STATUS="$FOUND_AUDIO"
    fi
fi

SERVICE_STATE="inactive"
if [[ "$WAS_RUNNING" -eq 1 ]]; then
    SERVICE_STATE="active (paused while viewing)"
else
    SERVICE_STATE="$(systemctl is-active vitadock.service 2>/dev/null || echo inactive)"
fi

RECENT_LOGS="$(journalctl -u vitadock.service -n 10 --no-pager 2>/dev/null || echo 'No service logs available.')"

REPORT="Service : ${SERVICE_STATE}
Video   : ${VIDEO_STATUS}
Audio   : ${AUDIO_STATUS}

Recent vitadock.service logs:
${RECENT_LOGS}"

if command -v whiptail >/dev/null 2>&1; then
    whiptail --backtitle "vd2027 Diagnostics" --title "Live Diagnostics" \
        --scrolltext --msgbox "$REPORT" 22 76
else
    echo "$REPORT"
fi
