#!/usr/bin/env bash
# DESC: Backup / Restore Personal vitadock.sh Settings
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LAUNCH_SCRIPT="${REPO_DIR}/vitadock.sh"
TARGET_USER="${SUDO_USER:-$(id -un)}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
SAVE_DIR="${TARGET_HOME}/.config/vd2027-user"
SAVED_FILE="${SAVE_DIR}/vitadock.sh.saved"
BACKTITLE="vd2027 — Personal Config Backup"

mkdir -p "$SAVE_DIR"
chown "${TARGET_USER}:${TARGET_USER}" "$SAVE_DIR" 2>/dev/null || true

STATUS="No saved copy yet"
if [[ -f "$SAVED_FILE" ]]; then
    STAMP="$(date -r "$SAVED_FILE" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo 'present')"
    STATUS="Saved copy from ${STAMP}"
fi

CHOICE="$(whiptail --backtitle "$BACKTITLE" --title "Personal vitadock.sh Backup" \
    --menu "${STATUS}\nLocation: ${SAVED_FILE}" \
    15 74 3 \
    "1" "Save current ./vitadock.sh (safe across pull.sh updates)" \
    "2" "Restore saved vitadock.sh into vd2027 and restart service" \
    "3" "View saved vitadock.sh" \
    3>&1 1>&2 2>&3)" || exit 0

case "$CHOICE" in
    1)
        if [[ ! -f "$LAUNCH_SCRIPT" ]]; then
            echo "Error: Could not find ${LAUNCH_SCRIPT}."
            exit 1
        fi
        cp "$LAUNCH_SCRIPT" "$SAVED_FILE"
        chmod 755 "$SAVED_FILE"
        chown "${TARGET_USER}:${TARGET_USER}" "$SAVED_FILE" 2>/dev/null || true
        echo "Saved ${LAUNCH_SCRIPT} -> ${SAVED_FILE}."
        ;;
    2)
        if [[ ! -f "$SAVED_FILE" ]]; then
            echo "No saved copy found at ${SAVED_FILE}. Run option 1 first."
            exit 1
        fi
        cp "$SAVED_FILE" "$LAUNCH_SCRIPT"
        chmod 755 "$LAUNCH_SCRIPT"
        if [[ -e /dev/vitavideo ]]; then
            systemctl restart vitadock.service 2>/dev/null || true
        fi
        echo "Restored ${SAVED_FILE} -> ${LAUNCH_SCRIPT}."
        ;;
    3)
        if [[ ! -f "$SAVED_FILE" ]]; then
            echo "No saved copy found at ${SAVED_FILE}."
            exit 1
        fi
        whiptail --backtitle "$BACKTITLE" --title "Saved vitadock.sh" \
            --scrolltext --msgbox "$(cat "$SAVED_FILE")" 22 76
        ;;
esac
