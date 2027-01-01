#!/usr/bin/env bash
# DESC: Kiosk Mode (Full Black TV Screen + Ctrl+Alt+W Wizard)
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo (or launch through sudo ./wizard.sh)."
    exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_USER="${SUDO_USER:-pi}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
STATE_DIR="${TARGET_HOME}/.config/vd2027-kiosk"
AUTOSTART_FILE="${TARGET_HOME}/.config/autostart/vd2027-kiosk.desktop"
LABWC_AUTOSTART="${TARGET_HOME}/.config/labwc/autostart"
LABWC_RC="${TARGET_HOME}/.config/labwc/rc.xml"
OPENBOX_RC="${TARGET_HOME}/.config/openbox/lxde-pi-rc.xml"
BACKTITLE="vd2027 — Kiosk Mode"

run_as_user() {
    sudo -u "$TARGET_USER" HOME="$TARGET_HOME" "$@"
}

backup_once() {
    local src="$1"
    local name="$2"
    if [[ -f "$src" && ! -f "${STATE_DIR}/${name}.bak" ]]; then
        run_as_user cp "$src" "${STATE_DIR}/${name}.bak"
    fi
}

CHOICE="$(whiptail --backtitle "$BACKTITLE" --title "Kiosk Mode" \
    --menu "Dedicated black TV dock screen (dismisses automatically when playback starts):" \
    14 74 2 \
    "1" "Enable Kiosk Mode (black screen, hide panel, Ctrl+Alt+W for Wizard)" \
    "2" "Disable Kiosk Mode and restore normal desktop" \
    3>&1 1>&2 2>&3)" || exit 0

run_as_user mkdir -p "$STATE_DIR"

case "$CHOICE" in
    1)
        cat > "${STATE_DIR}/kiosk-screen.sh" <<EOF
#!/usr/bin/env bash
set -u
export DISPLAY="\${DISPLAY:-:0}"

# Keep HDMI signal active so the TV never drops to No Signal
if command -v xset >/dev/null 2>&1; then
    xset s off -dpms s noblank 2>/dev/null || true
fi

# Hide X11 panel if running
pkill -x lxpanel 2>/dev/null || true

# Fullscreen black idle backdrop that closes immediately when cvlc, mpv, or vita-uvc-app runs
while true; do
    if ! pgrep -x 'vlc|cvlc|mpv|vita-uvc-app' >/dev/null 2>&1; then
        python3 - <<'PY'
import subprocess, tkinter as tk

root = tk.Tk()
root.title("vd2027-kiosk")
root.configure(bg="black", cursor="none")
root.attributes("-fullscreen", True)

def poll():
    running = subprocess.call(
        ["pgrep", "-x", "vlc|cvlc|mpv|vita-uvc-app"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    ) == 0
    if running:
        root.destroy()
        return
    root.after(250, poll)

root.bind("<Control-Alt-w>", lambda e: (subprocess.Popen(["lxterminal", "-e", "sudo", "${REPO_DIR}/wizard.sh"]), root.destroy()))
root.bind("<Control-Alt-W>", lambda e: (subprocess.Popen(["lxterminal", "-e", "sudo", "${REPO_DIR}/wizard.sh"]), root.destroy()))
root.bind("<Escape>", lambda e: root.destroy())
root.after(250, poll)
root.mainloop()
PY
    fi
    sleep 1
done
EOF
        chmod 755 "${STATE_DIR}/kiosk-screen.sh"
        chown "${TARGET_USER}:${TARGET_USER}" "${STATE_DIR}/kiosk-screen.sh"

        run_as_user mkdir -p "$(dirname "$AUTOSTART_FILE")"
        cat > "$AUTOSTART_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=vd2027 Kiosk Backdrop
Exec=${STATE_DIR}/kiosk-screen.sh
X-GNOME-Autostart-enabled=true
EOF
        chown "${TARGET_USER}:${TARGET_USER}" "$AUTOSTART_FILE"
        chmod 644 "$AUTOSTART_FILE"

        # Register labwc autostart entry if labwc config directory exists
        if [[ -d "${TARGET_HOME}/.config/labwc" ]]; then
            backup_once "$LABWC_AUTOSTART" "labwc-autostart"
            touch "$LABWC_AUTOSTART"
            if ! grep -q "vd2027-kiosk/kiosk-screen.sh" "$LABWC_AUTOSTART"; then
                echo "${STATE_DIR}/kiosk-screen.sh &" >> "$LABWC_AUTOSTART"
            fi
            chown "${TARGET_USER}:${TARGET_USER}" "$LABWC_AUTOSTART"
        fi

        # Add Ctrl+Alt+W shortcut for Openbox if config exists
        if [[ -f "$OPENBOX_RC" ]]; then
            backup_once "$OPENBOX_RC" "openbox-rc.xml"
            if ! grep -q "${REPO_DIR}/wizard.sh" "$OPENBOX_RC"; then
                sed -i "s|</keyboard>|  <keybind key=\"C-A-w\"><action name=\"Execute\"><command>lxterminal -e sudo ${REPO_DIR}/wizard.sh</command></action></keybind>\n  </keyboard>|" "$OPENBOX_RC"
                chown "${TARGET_USER}:${TARGET_USER}" "$OPENBOX_RC"
            fi
        fi

        echo "Kiosk Mode enabled."
        echo "Reboot (or log out and back in) to start the black TV screen."
        echo "Press Ctrl+Alt+W anytime to open wizard.sh, or Esc to show the desktop."
        ;;
    2)
        rm -f "$AUTOSTART_FILE"
        pkill -f "${STATE_DIR}/kiosk-screen.sh" 2>/dev/null || true
        if [[ -f "${STATE_DIR}/labwc-autostart.bak" ]]; then
            cp "${STATE_DIR}/labwc-autostart.bak" "$LABWC_AUTOSTART"
            chown "${TARGET_USER}:${TARGET_USER}" "$LABWC_AUTOSTART"
        elif [[ -f "$LABWC_AUTOSTART" ]]; then
            sed -i "\|${STATE_DIR}/kiosk-screen.sh|d" "$LABWC_AUTOSTART"
        fi
        if [[ -f "${STATE_DIR}/openbox-rc.xml.bak" ]]; then
            cp "${STATE_DIR}/openbox-rc.xml.bak" "$OPENBOX_RC"
            chown "${TARGET_USER}:${TARGET_USER}" "$OPENBOX_RC"
        fi
        echo "Kiosk Mode disabled. Reboot (or log out and back in) to restore the normal desktop."
        ;;
esac
