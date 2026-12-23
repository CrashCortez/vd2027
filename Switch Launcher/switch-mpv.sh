#!/usr/bin/env bash
# DESC: Switch Launcher to mpv
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo (or launch through sudo ./wizard.sh)."
    exit 1
fi

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${APP_DIR}/.." && pwd)"
LAUNCH_SCRIPT="${REPO_DIR}/vitadock.sh"
BACKUP_SCRIPT="${APP_DIR}/vitadock.cvlc.bak.sh"

if ! command -v mpv >/dev/null 2>&1; then
    apt-get update
    apt-get install -y mpv
fi

PROFILE=$(whiptail --backtitle "vd2027 — mpv" --title "mpv Scaling & Output" \
    --menu "Select scaling style for mpv:" 12 62 2 \
    "sharp" "Nearest-neighbor (crisp pixel edges)" \
    "smooth" "Bilinear (softer edges, lightest on Pi 3)" \
    3>&1 1>&2 2>&3) || exit 0

SCALE_FLAG="--scale=bilinear"
if [[ "$PROFILE" == "sharp" ]]; then
    SCALE_FLAG="--scale=nearest"
fi

if [[ -f "$LAUNCH_SCRIPT" && ! -f "$BACKUP_SCRIPT" ]]; then
    cp "$LAUNCH_SCRIPT" "$BACKUP_SCRIPT"
    chmod 755 "$BACKUP_SCRIPT"
fi

cat > "$LAUNCH_SCRIPT" <<EOF
#!/usr/bin/env bash
set -euo pipefail

VIDEO_DEV="/dev/vitavideo"
AUDIO_DEV="hw:2,0"

if command -v arecord >/dev/null 2>&1; then
    FOUND=\$(arecord -l 2>/dev/null | grep -iE '^card [0-9]+:.*(vitastream|psvita|vita)' | head -n 1 | \\
        sed -nE 's/^card ([0-9]+):.*device ([0-9]+):.*/hw:\\1,\\2/p' || true)
    AUDIO_DEV="\${FOUND:-\$AUDIO_DEV}"
fi

exec mpv \\
    --fs \\
    --no-osc \\
    --no-osd-bar \\
    --profile=low-latency \\
    --untimed \\
    --audio-file="av://alsa://\${AUDIO_DEV}" \\
    --audio-buffer=0.1 \\
    --speed=1.21 \\
    ${SCALE_FLAG} \\
    "av://v4l2:\${VIDEO_DEV}"
EOF
chmod 755 "$LAUNCH_SCRIPT"

if [[ -e /dev/vitavideo ]]; then
    systemctl restart vitadock.service 2>/dev/null || true
fi

echo "Switched ./vitadock.sh to mpv (${PROFILE})."
