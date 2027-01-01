#!/usr/bin/env bash
# DESC: USB Cable & Power Health Check
set -euo pipefail

DECODED_THROTTLE="vcgencmd not available"
if command -v vcgencmd >/dev/null 2>&1; then
    RAW_HEX="$(vcgencmd get_throttled 2>/dev/null | cut -d'=' -f2 || echo '0x0')"
    VAL=$((RAW_HEX))
    FLAGS=()
    (( VAL & 0x1 ))     && FLAGS+=("Under-voltage RIGHT NOW (<4.63V)")
    (( VAL & 0x2 ))     && FLAGS+=("ARM frequency capped right now")
    (( VAL & 0x4 ))     && FLAGS+=("Currently throttled")
    (( VAL & 0x8 ))     && FLAGS+=("Soft temp limit active")
    (( VAL & 0x10000 )) && FLAGS+=("Under-voltage occurred since boot")
    (( VAL & 0x20000 )) && FLAGS+=("ARM frequency cap occurred since boot")
    (( VAL & 0x40000 )) && FLAGS+=("Throttling occurred since boot")
    (( VAL & 0x80000 )) && FLAGS+=("Soft temp limit occurred since boot")

    if [[ ${#FLAGS[@]} -eq 0 ]]; then
        DECODED_THROTTLE="OK (${RAW_HEX} — no power or thermal issues)"
    else
        DECODED_THROTTLE="${RAW_HEX}: $(IFS='; '; echo "${FLAGS[*]}")"
    fi
fi

USB_LINE="Not found (check data cable & Vita streaming plugin)"
if command -v lsusb >/dev/null 2>&1; then
    FOUND_USB="$(lsusb 2>/dev/null | grep -i '054c:' || true)"
    [[ -n "$FOUND_USB" ]] && USB_LINE="$FOUND_USB"
fi

VIDEO_NODES="No /dev/video* nodes detected"
if command -v v4l2-ctl >/dev/null 2>&1; then
    FOUND_V4L="$(v4l2-ctl --list-devices 2>/dev/null || true)"
    [[ -n "$FOUND_V4L" ]] && VIDEO_NODES="$FOUND_V4L"
elif compgen -G "/dev/video*" >/dev/null; then
    VIDEO_NODES="$(ls -l /dev/vitavideo /dev/video* 2>/dev/null || true)"
fi

DMESG_LINES="$(dmesg -T 2>/dev/null | grep -iE 'under.?voltage|054c|uvc|usb [0-9-]+: reset|disconnect' | tail -n 15 || echo 'No matching kernel messages.')"

REPORT="Power / Throttle:
${DECODED_THROTTLE}

Sony USB Device (054c):
${USB_LINE}

Video Devices:
${VIDEO_NODES}

Recent USB / Power Kernel Events:
${DMESG_LINES}"

if command -v whiptail >/dev/null 2>&1; then
    whiptail --backtitle "vd2027 Diagnostics" --title "USB Cable & Power Health" \
        --scrolltext --msgbox "$REPORT" 24 78
else
    echo "$REPORT"
fi
