#!/usr/bin/env bash
set -euo pipefail

VIDEO_DEV="/dev/vitavideo"
AUDIO_DEV="hw:2,0"

if command -v arecord >/dev/null 2>&1; then
    FOUND=$(arecord -l 2>/dev/null | grep -iE '^card [0-9]+:.*(vitastream|psvita|vita)' | head -n 1 | \
        sed -nE 's/^card ([0-9]+):.*device ([0-9]+):.*/hw:\1,\2/p' || true)
    AUDIO_DEV="${FOUND:-$AUDIO_DEV}"
fi

exec cvlc \
    --fullscreen \
    --no-video-title-show \
    --no-osd \
    --rate=1.95 \
    --clock-jitter=50 \
    --clock-synchro=50 \
    --vout=gles2 \
    "v4l2://${VIDEO_DEV}" \
    :v4l2-standard= \
    ":input-slave=alsa://${AUDIO_DEV}" \
    :live-caching=200
