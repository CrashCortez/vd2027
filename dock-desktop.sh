#!/usr/bin/env bash
# DESC: Dock Desktop (Black Wallpaper, Start Bar & Black Idle)
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo (or launch through sudo ./wizard.sh)."
    exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_USER="${SUDO_USER:-pi}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
STATE_DIR="${TARGET_HOME}/.config/vd2027-dock"
DESKTOP_FILE="${TARGET_HOME}/.local/share/applications/vd2027-wizard.desktop"
AUTOSTART_FILE="${TARGET_HOME}/.config/autostart/vd2027-black-idle.desktop"
BLACK_IMG="${STATE_DIR}/vd2027-black.png"
BACKTITLE="vd2027 — Dock Desktop"

run_as_user() {
    sudo -u "$TARGET_USER" HOME="$TARGET_HOME" "$@"
}

make_black_png() {
    python3 - "$BLACK_IMG" <<'PY'
import struct, sys, zlib

out_path = sys.argv[1]
w, h = 64, 64
raw = b"".join(b"\x00" + b"\x00\x00\x00" * w for _ in range(h))

def chunk(tag, data):
    return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", zlib.crc32(tag + data) & 0xffffffff)

png = (
    b"\x89PNG\r\n\x1a\n"
    + chunk(b"IHDR", struct.pack("!IIBBBBB", w, h, 8, 2, 0, 0, 0))
    + chunk(b"IDAT", zlib.compress(raw))
    + chunk(b"IEND", b"")
)
with open(out_path, "wb") as f:
    f.write(png)
PY
    chown "${TARGET_USER}:${TARGET_USER}" "$BLACK_IMG"
}

backup_once() {
    local src="$1"
    local name="$2"
    if [[ -f "$src" && ! -f "${STATE_DIR}/${name}.bak" ]]; then
        run_as_user cp "$src" "${STATE_DIR}/${name}.bak"
    fi
}

install_menu_and_panel() {
    run_as_user mkdir -p "$(dirname "$DESKTOP_FILE")"
    cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=vd2027 Wizard
Comment=Configure Vitadock 2027
Exec=sudo ${REPO_DIR}/wizard.sh
Icon=utilities-terminal
Terminal=true
Categories=System;Settings;
EOF
    chown "${TARGET_USER}:${TARGET_USER}" "$DESKTOP_FILE"
    chmod 644 "$DESKTOP_FILE"

    # Pin to Wayland Raspberry Pi panel (wf-panel-pi) if configured
    local wf_ini="${TARGET_HOME}/.config/wf-panel-pi.ini"
    if [[ -f "$wf_ini" ]]; then
        backup_once "$wf_ini" "wf-panel-pi.ini"
        if ! grep -q "vd2027-wizard" "$wf_ini"; then
            if grep -q '^launchers=' "$wf_ini"; then
                sed -i -E 's/^(launchers=.*)$/\1 vd2027-wizard/' "$wf_ini"
            else
                printf '\n[panel]\nlaunchers=vd2027-wizard\n' >> "$wf_ini"
            fi
            chown "${TARGET_USER}:${TARGET_USER}" "$wf_ini"
        fi
    fi

    # Pin to X11 LXPanel if present
    local lx_cfg
    for lx_cfg in "${TARGET_HOME}"/.config/lxpanel/*/panels/panel; do
        [[ -f "$lx_cfg" ]] || continue
        backup_once "$lx_cfg" "lxpanel-panel"
        if ! grep -q "vd2027-wizard.desktop" "$lx_cfg"; then
            cat >> "$lx_cfg" <<EOF

Plugin {
  type=launchbar
  Config {
    Button {
      id=${DESKTOP_FILE}
    }
  }
}
EOF
            chown "${TARGET_USER}:${TARGET_USER}" "$lx_cfg"
        fi
    done
}

apply_wallpaper_and_idle() {
    local img_path="$1"
    local timeout_sec="$2"

    local pcman_cfg
    for pcman_cfg in "${TARGET_HOME}"/.config/pcmanfm/*/desktop-items-*.conf; do
        [[ -f "$pcman_cfg" ]] || continue
        backup_once "$pcman_cfg" "$(basename "$pcman_cfg")"
        sed -i -E "s|^wallpaper=.*|wallpaper=${img_path}|" "$pcman_cfg"
        sed -i -E "s|^wallpaper_mode=.*|wallpaper_mode=stretch|" "$pcman_cfg"
        sed -i -E "s|^desktop_bg=.*|desktop_bg=#000000|" "$pcman_cfg"
        chown "${TARGET_USER}:${TARGET_USER}" "$pcman_cfg"
    done

    # Helper that keeps HDMI awake and fades to a black screen when idle (exits on input or playback)
    cat > "${STATE_DIR}/black-idle.sh" <<EOF
#!/usr/bin/env bash
set -u
export DISPLAY="\${DISPLAY:-:0}"

# Disable DPMS monitor sleep so HDMI stays synced for instant Vita playback
if command -v xset >/dev/null 2>&1; then
    xset s off -dpms s noblank 2>/dev/null || true
fi

if command -v swayidle >/dev/null 2>&1 && [[ -n "\${WAYLAND_DISPLAY:-}" ]]; then
    exec swayidle -w \\
        timeout ${timeout_sec} 'pgrep -x "vlc|cvlc|mpv|vita-uvc-app" >/dev/null || python3 -c "import tkinter as tk; r=tk.Tk(); r.configure(bg=\"black\"); r.attributes(\"-fullscreen\", True); r.config(cursor=\"none\"); r.bind(\"<Any-KeyPress>\", lambda e: r.destroy()); r.bind(\"<Motion>\", lambda e: r.destroy()); r.bind(\"<Button>\", lambda e: r.destroy()); r.after(500, lambda poll=None: r.destroy() if __import__(\"subprocess\").call([\"pgrep\", \"-x\", \"vlc|cvlc|mpv|vita-uvc-app\"], stdout=-3, stderr=-3)==0 else r.after(500, poll)); r.mainloop()"'
fi

if command -v xscreensaver >/dev/null 2>&1; then
    sed -i -E "s/^mode:.*/mode:\\t\\tblank/" "\${HOME}/.xscreensaver" 2>/dev/null || true
    sed -i -E "s/^timeout:.*/timeout:\\t0:0$((timeout_sec / 60)):00/" "\${HOME}/.xscreensaver" 2>/dev/null || true
    sed -i -E "s/^dpmsEnabled:.*/dpmsEnabled:\\tFalse/" "\${HOME}/.xscreensaver" 2>/dev/null || true
fi
EOF
    chmod 755 "${STATE_DIR}/black-idle.sh"
    chown "${TARGET_USER}:${TARGET_USER}" "${STATE_DIR}/black-idle.sh"

    run_as_user mkdir -p "$(dirname "$AUTOSTART_FILE")"
    cat > "$AUTOSTART_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=vd2027 Black Idle Screen
Exec=${STATE_DIR}/black-idle.sh
X-GNOME-Autostart-enabled=true
EOF
    chown "${TARGET_USER}:${TARGET_USER}" "$AUTOSTART_FILE"
    chmod 644 "$AUTOSTART_FILE"
}

CHOICE="$(whiptail --backtitle "$BACKTITLE" --title "Dock Desktop Setup" \
    --menu "Configure desktop background, start bar shortcut, and black idle screen:" \
    15 74 3 \
    "1" "Apply Dock Desktop (pure black background + 2 min black idle)" \
    "2" "Apply Dock Desktop (custom image path + 2 min black idle)" \
    "3" "Revert Dock Desktop changes" \
    3>&1 1>&2 2>&3)" || exit 0

run_as_user mkdir -p "$STATE_DIR"

case "$CHOICE" in
    1)
        make_black_png
        install_menu_and_panel
        apply_wallpaper_and_idle "$BLACK_IMG" 120
        echo "Dock Desktop applied using pure black background (${BLACK_IMG})."
        echo "Log out and back in (or reboot) to refresh the panel and idle watcher."
        ;;
    2)
        CUSTOM_IMG="$(whiptail --backtitle "$BACKTITLE" --title "Custom Wallpaper" \
            --inputbox "Enter full path to a PNG/JPG image on the Pi:" 10 70 "" \
            3>&1 1>&2 2>&3)" || exit 0
        if [[ ! -f "$CUSTOM_IMG" ]]; then
            echo "Error: Image not found at ${CUSTOM_IMG}."
            exit 1
        fi
        install_menu_and_panel
        apply_wallpaper_and_idle "$CUSTOM_IMG" 120
        echo "Dock Desktop applied with wallpaper ${CUSTOM_IMG}."
        echo "Log out and back in (or reboot) to refresh the panel and idle watcher."
        ;;
    3)
        rm -f "$DESKTOP_FILE" "$AUTOSTART_FILE"
        [[ -f "${STATE_DIR}/wf-panel-pi.ini.bak" ]] && cp "${STATE_DIR}/wf-panel-pi.ini.bak" "${TARGET_HOME}/.config/wf-panel-pi.ini"
        for lx_cfg in "${TARGET_HOME}"/.config/lxpanel/*/panels/panel; do
            [[ -f "$lx_cfg" && -f "${STATE_DIR}/lxpanel-panel.bak" ]] && cp "${STATE_DIR}/lxpanel-panel.bak" "$lx_cfg"
        done
        for pcman_cfg in "${TARGET_HOME}"/.config/pcmanfm/*/desktop-items-*.conf; do
            bak="${STATE_DIR}/$(basename "$pcman_cfg").bak"
            [[ -f "$pcman_cfg" && -f "$bak" ]] && cp "$bak" "$pcman_cfg"
        done
        chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/.config" 2>/dev/null || true
        echo "Reverted Dock Desktop wallpaper, panel shortcut, and idle autostart."
        ;;
esac
