#!/usr/bin/env bash
# DESC: Install & Switch Launcher to vita-uvc-app
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo (or launch through sudo ./wizard.sh)."
    exit 1
fi

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${APP_DIR}/.." && pwd)"
BIN_PATH="${APP_DIR}/vita-uvc-app"
LAUNCH_SCRIPT="${REPO_DIR}/vitadock.sh"
BACKUP_SCRIPT="${APP_DIR}/vitadock.cvlc.bak.sh"
DL_URL="https://github.com"

apt-get update
apt-get install -y curl labwc pipewire seatd

echo "Downloading vita-uvc-app..."
curl -fsSL "$DL_URL" -o "$BIN_PATH"
chmod 755 "$BIN_PATH"

RES=$(whiptail --backtitle "vd2027 — vita-uvc-app" --title "Vita Output Resolution" \
    --menu "Select resolution (changeable live with F2):" 15 64 5 \
    "--vita-544" "960x544 (native default)" \
    "--vita-504" "896x504 (near 60 FPS)" \
    "--vita-488" "864x488 (60 FPS)" \
    "--vita-720" "1280x720 (Sharpscale @ 30 FPS)" \
    "--vita-272" "480x272 (PSP native)" \
    3>&1 1>&2 2>&3) || exit 0

FPS=$(whiptail --backtitle "vd2027 — vita-uvc-app" --title "FPS Limit" \
    --menu "Select FPS limit (changeable live with F3):" 12 56 2 \
    "--fps-30" "30 FPS (default, steadiest)" \
    "--fps-60" "60 FPS" \
    3>&1 1>&2 2>&3) || exit 0

FILTER=$(whiptail --backtitle "vd2027 — vita-uvc-app" --title "Scaling Filter" \
    --menu "Select scaling filter (changeable live with F1):" 12 56 2 \
    "--filter-nearest" "Nearest neighbor (sharp pixels)" \
    "--filter-bilinear" "Bilinear (smooth edges)" \
    3>&1 1>&2 2>&3) || exit 0

EXTRA_FLAGS=("--rgb-full" "--post-full")

if whiptail --backtitle "vd2027 — vita-uvc-app" --title "Pi 3B+ / MMAP Mode" \
    --yesno "Enable --pi3bp (uses MMAP instead of DMABUF)?\n\nRecommended for Raspberry Pi 3B+ and Pi Zero 2 W." 10 64; then
    EXTRA_FLAGS+=("--pi3bp")
fi

if whiptail --backtitle "vd2027 — vita-uvc-app" --title "USB Audio (pw-loopback)" \
    --yesno "Enable --audio?\n\nUses pw-loopback (built for VitaUSBStream; requires PipeWire)." 10 64; then
    EXTRA_FLAGS+=("--audio")
fi

if [[ -f "$LAUNCH_SCRIPT" && ! -f "$BACKUP_SCRIPT" ]]; then
    cp "$LAUNCH_SCRIPT" "$BACKUP_SCRIPT"
    chmod 755 "$BACKUP_SCRIPT"
fi

FLAG_STR="${RES} ${FPS} ${FILTER} ${EXTRA_FLAGS[*]}"

cat > "$LAUNCH_SCRIPT" <<EOF
#!/usr/bin/env bash
set -euo pipefail

if [[ -n "\${WAYLAND_DISPLAY:-}" || -n "\${DISPLAY:-}" ]]; then
    exec "${BIN_PATH}" ${FLAG_STR}
fi

exec /usr/bin/labwc -s "${BIN_PATH} ${FLAG_STR}"
EOF
chmod 755 "$LAUNCH_SCRIPT"

if command -v wpctl >/dev/null 2>&1 && [[ -n "${SUDO_USER:-}" ]]; then
    TARGET_UID="$(id -u "$SUDO_USER")"
    sudo -u "$SUDO_USER" XDG_RUNTIME_DIR="/run/user/${TARGET_UID}" \
        wpctl set-volume @DEFAULT_AUDIO_SINK@ 100% 2>/dev/null || true
fi

if [[ -e /dev/vitavideo ]]; then
    systemctl restart vitadock.service 2>/dev/null || true
fi

echo "Switched ./vitadock.sh to vita-uvc-app (${FLAG_STR})."
