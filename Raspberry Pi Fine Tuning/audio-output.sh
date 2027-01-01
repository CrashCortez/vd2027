#!/usr/bin/env bash
# DESC: Switch Audio Output (HDMI / 3.5mm Jack / Bluetooth / Revert)
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo (or launch through sudo ./wizard.sh)."
    exit 1
fi

TARGET_USER="${SUDO_USER:-pi}"
TARGET_UID="$(id -u "$TARGET_USER")"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
STATE_DIR="${TARGET_HOME}/.config/vd2027-audio"
ASOUND_CONF="/etc/asound.conf"
BACKTITLE="vd2027 — Audio Output"

mkdir -p "$STATE_DIR"
chown "${TARGET_USER}:${TARGET_USER}" "$STATE_DIR"

run_as_user() {
    sudo -u "$TARGET_USER" \
        HOME="$TARGET_HOME" \
        XDG_RUNTIME_DIR="/run/user/${TARGET_UID}" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/${TARGET_UID}/bus" \
        "$@"
}

detect_backend() {
    if command -v wpctl >/dev/null 2>&1 && run_as_user wpctl status >/dev/null 2>&1; then
        echo "pipewire"
    elif command -v pactl >/dev/null 2>&1 && run_as_user pactl info >/dev/null 2>&1; then
        echo "pulse"
    else
        echo "alsa"
    fi
}

BACKEND="$(detect_backend)"

save_backup_once() {
    if [[ -f "${STATE_DIR}/backed_up" ]]; then
        return 0
    fi

    echo "$BACKEND" > "${STATE_DIR}/backend.bak"

    if [[ -f "$ASOUND_CONF" ]]; then
        cp "$ASOUND_CONF" "${STATE_DIR}/asound.conf.bak"
        echo "existed" > "${STATE_DIR}/asound.state"
    else
        echo "missing" > "${STATE_DIR}/asound.state"
    fi

    if [[ "$BACKEND" == "pipewire" ]]; then
        run_as_user wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null \

            | sed -nE 's/.*node\.name = "([^"]+)".*/\1/p' | head -n 1 > "${STATE_DIR}/default_sink.bak" || true
    elif [[ "$BACKEND" == "pulse" ]]; then
        run_as_user pactl get-default-sink 2>/dev/null > "${STATE_DIR}/default_sink.bak" || true
    fi

    touch "${STATE_DIR}/backed_up"
    chown -R "${TARGET_USER}:${TARGET_USER}" "$STATE_DIR"
}

find_sink_by_pattern() {
    local pattern="$1"
    if [[ "$BACKEND" == "pipewire" ]]; then
        run_as_user wpctl status -n 2>/dev/null \
            | awk '/Sinks:/,/Sources:/' \
            | grep -iE "$pattern" \
            | sed -nE 's/^[^0-9]*([0-9]+)\..*/\1/p' \

            | head -n 1 || true
    elif [[ "$BACKEND" == "pulse" ]]; then
        run_as_user pactl list short sinks 2>/dev/null \
            | grep -iE "$pattern" \
            | awk '{print $2}' \

            | head -n 1 || true
    fi
}

set_sink_target() {
    local target="$1"
    if [[ "$BACKEND" == "pipewire" ]]; then
        run_as_user wpctl set-default "$target"
        run_as_user wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 2>/dev/null || true
    elif [[ "$BACKEND" == "pulse" ]]; then
        run_as_user pactl set-default-sink "$target"
        run_as_user pactl set-sink-mute "$target" 0 2>/dev/null || true
    fi
}

write_alsa_card() {
    local pattern="$1"
    local card_num
    card_num="$(aplay -l 2>/dev/null | grep -iE "^card [0-9]+:.*(${pattern})" | head -n 1 | sed -nE 's/^card ([0-9]+):.*/\1/p' || true)"
    if [[ -z "$card_num" ]]; then
        echo "Could not find a matching ALSA playback device for: ${pattern}"
        aplay -l 2>/dev/null || true
        exit 1
    fi
    cat > "$ASOUND_CONF" <<EOF
pcm.!default {
    type asym
    playback.pcm "plughw:${card_num},0"
    capture.pcm "hw:2,0"
}
ctl.!default {
    type hw
    card ${card_num}
}
EOF
    echo "Set ALSA default playback to card ${card_num} (${ASOUND_CONF})."
}

restart_if_docked() {
    if [[ -e /dev/vitavideo ]]; then
        systemctl restart vitadock.service 2>/dev/null || true
    fi
}

CHOICE="$(whiptail --backtitle "$BACKTITLE" --title "Pi Audio Output (${BACKEND})" \
    --menu "Select where dock audio should play:" \
    15 70 4 \
    "1" "HDMI (TV / Monitor)" \
    "2" "3.5 mm Headphone Jack" \
    "3" "Bluetooth Speaker / Headphones" \
    "4" "Revert to Original Audio Default" \
    3>&1 1>&2 2>&3)" || exit 0

case "$CHOICE" in
    1)
        save_backup_once
        if [[ "$BACKEND" == "alsa" ]]; then
            write_alsa_card "hdmi|vc4hdmi"
        else
            SINK="$(find_sink_by_pattern 'hdmi|vc4-hdmi')"
            if [[ -z "$SINK" ]]; then
                echo "No HDMI sink found. Check that HDMI is plugged in and powered on."
                exit 1
            fi
            set_sink_target "$SINK"
            echo "Switched ${BACKEND} default output to HDMI (${SINK})."
        fi
        restart_if_docked
        ;;
    2)
        save_backup_once
        if [[ "$BACKEND" == "alsa" ]]; then
            write_alsa_card "headphones|bcm2835.*analog|analog"
        else
            SINK="$(find_sink_by_pattern 'analog|headphone|bcm2835.*stereo|3\.5')"
            if [[ -z "$SINK" ]]; then
                echo "No 3.5 mm headphone sink found on this board."
                exit 1
            fi
            set_sink_target "$SINK"
            echo "Switched ${BACKEND} default output to 3.5 mm jack (${SINK})."
        fi
        restart_if_docked
        ;;
    3)
        save_backup_once
        if [[ "$BACKEND" == "alsa" ]]; then
            echo "Bluetooth audio requires PipeWire or PulseAudio (bluez_output / bluez_sink)."
            exit 1
        fi
        BT_SINK="$(find_sink_by_pattern 'bluez_output|bluez_sink')"
        if [[ -z "$BT_SINK" ]] && command -v bluetoothctl >/dev/null 2>&1; then
            MAC="$(bluetoothctl devices Paired 2>/dev/null | awk '{print $2}' | head -n 1 || true)"
            if [[ -n "$MAC" ]]; then
                echo "Connecting paired Bluetooth device ${MAC}..."
                bluetoothctl connect "$MAC" >/dev/null 2>&1 || true
                sleep 2
                BT_SINK="$(find_sink_by_pattern 'bluez_output|bluez_sink')"
            fi
        fi
        if [[ -z "$BT_SINK" ]]; then
            echo "No connected Bluetooth audio device found. Pair it once with bluetoothctl, then re-run."
            exit 1
        fi
        set_sink_target "$BT_SINK"
        echo "Switched ${BACKEND} default output to Bluetooth (${BT_SINK})."
        restart_if_docked
        ;;
    4)
        if [[ ! -f "${STATE_DIR}/backed_up" ]]; then
            echo "No backup found yet — nothing to revert."
            exit 0
        fi
        if [[ -f "${STATE_DIR}/asound.state" && "$(cat "${STATE_DIR}/asound.state")" == "existed" && -f "${STATE_DIR}/asound.conf.bak" ]]; then
            cp "${STATE_DIR}/asound.conf.bak" "$ASOUND_CONF"
        elif [[ -f "${STATE_DIR}/asound.state" && "$(cat "${STATE_DIR}/asound.state")" == "missing" ]]; then
            rm -f "$ASOUND_CONF"
        fi
        if [[ -s "${STATE_DIR}/default_sink.bak" ]]; then
            ORIG_NAME="$(cat "${STATE_DIR}/default_sink.bak")"
            ORIG_TARGET="$(find_sink_by_pattern "$ORIG_NAME")"
            [[ -n "$ORIG_TARGET" ]] && set_sink_target "$ORIG_TARGET"
        fi
        rm -f "${STATE_DIR}/backed_up"
        restart_if_docked
        echo "Reverted audio output back to your original default."
        ;;
esac
