#!/usr/bin/env bash
# DESC: Launch Vitadock
set -euo pipefail

VIDEO_DEV="/dev/vitavideo"
AUDIO_DEV="hw:2,0"

# 1. Match directly by Sony USB vendor ID (054c)
for usbid in /proc/asound/card*/usbid; do
    [[ -r "$usbid" ]] || continue
    if grep -qi '^054c:' "$usbid"; then
        card_num="$(basename "$(dirname "$usbid")" | sed 's/^card//')"
        AUDIO_DEV="hw:${card_num},0"
        break
    fi
done

# 2. Fallback to arecord -l name match if usbid wasn't present
if [[ "$AUDIO_DEV" == "hw:2,0" ]] && command -v arecord >/dev/null 2>&1; then
    FOUND=$(arecord -l 2>/dev/null | grep -iE '^card [0-9]+:.*(vitastream|vitausb|vus|psvita|vita|usb audio)' | head -n 1 | \
        sed -nE 's/^card ([0-9]+):.*device ([0-9]+):.*/hw:\1,\2/p' || true)
    AUDIO_DEV="${FOUND:-$AUDIO_DEV}"
fi

exec cvlc \
    --fullscreen \
    --no-video-title-show \
    --no-osd \
    --rate=2.25 \
    --vout=gles2,any \
    --no-audio-time-stretch \
    "v4l2://${VIDEO_DEV}" \
    :v4l2-standard= \
    ":input-slave=alsa://${AUDIO_DEV}" \
    :live-caching=100
