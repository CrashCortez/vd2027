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
    --no-mouse-events \
    --clock-jitter=0 \
    --clock-synchro=0 \
    --drop-late-frames \
    --skip-frames \
    --no-audio-time-stretch \
    --aout=alsa \
    "v4l2://${VIDEO_DEV}" \
    :v4l2-standard= \
    :v4l2-width=960 \
    :v4l2-height=544 \
    :v4l2-fps=60 \
    ":input-slave=alsa://${AUDIO_DEV}" \
    :live-caching=100
