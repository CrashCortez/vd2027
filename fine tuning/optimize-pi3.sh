#!/usr/bin/env bash
# DESC: Optimize Pi 3 & Under (GPU RAM & Revert)
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo (or launch through sudo ./wizard.sh)."
    exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LAUNCH_SCRIPT="${REPO_DIR}/vitadock.sh"

BOOT_CFG="/boot/firmware/config.txt"
if [[ ! -f "$BOOT_CFG" && -f "/boot/config.txt" ]]; then
    BOOT_CFG="/boot/config.txt"
fi

PI_MODEL="Unknown"
if [[ -r /proc/device-tree/model ]]; then
    PI_MODEL="$(tr -d '\0' < /proc/device-tree/model)"
fi

# Allow Pi 3, Pi 2, Pi 1, Pi Zero, Pi Zero W, Pi Zero 2 W, CM1, and CM3
if [[ ! "$PI_MODEL" =~ (Pi\ 3|Pi\ 2|Pi\ 1|Pi\ Model|Pi\ Zero|Compute\ Module\) ]]; then
    echo "Detected board: ${PI_MODEL}"
    echo "This optimizer is only for Raspberry Pi 3 and under (including Pi Zero / Zero 2 W)."
    exit 0
fi

TOTAL_RAM_MB="$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)"
CUR_GPU="OS default"
if [[ -f "$BOOT_CFG" ]]; then
    FOUND_GPU="$(grep -E '^[[:space:]]*gpu_mem=' "$BOOT_CFG" | tail -n 1 | cut -d'=' -f2 || true)"
    [[ -n "$FOUND_GPU" ]] && CUR_GPU="${FOUND_GPU} MB"
fi

CHOICE="$(whiptail --backtitle "vd2027 Optimizer" \
    --title "Pi 3 & Under Optimizer" \
    --menu "Board: ${PI_MODEL} (${TOTAL_RAM_MB} MB RAM)\nBoot config: ${BOOT_CFG}\nCurrent gpu_mem: ${CUR_GPU}" \
    16 74 3 \
    "1" "Apply Pi 3 & Under Defaults (gpu_mem=128 + 200ms cache)" \
    "2" "Set Conservative GPU Split (gpu_mem=64 for 512MB Zero/Pi 1)" \
    "3" "Revert gpu_mem to OS Default" \
    3>&1 1>&2 2>&3)" || exit 0

if [[ ! -f "$BOOT_CFG" ]]; then
    echo "Error: Could not find /boot/firmware/config.txt or /boot/config.txt."
    exit 1
fi

cp -n "$BOOT_CFG" "${BOOT_CFG}.vitadock.bak"
sed -i '/^[[:space:]]*gpu_mem=/d' "$BOOT_CFG"

case "$CHOICE" in
    1)
        echo "gpu_mem=128" >> "$BOOT_CFG"
        if [[ -f "$LAUNCH_SCRIPT" ]]; then
            sed -i -E 's/:live-caching=[0-9]+/:live-caching=200/g' "$LAUNCH_SCRIPT"
        fi
        echo "Applied gpu_mem=128 in ${BOOT_CFG} and set :live-caching=200 in vitadock.sh."
        ;;
    2)
        echo "gpu_mem=64" >> "$BOOT_CFG"
        if [[ -f "$LAUNCH_SCRIPT" ]]; then
            sed -i -E 's/:live-caching=[0-9]+/:live-caching=200/g' "$LAUNCH_SCRIPT"
        fi
        echo "Applied gpu_mem=64 in ${BOOT_CFG} and set :live-caching=200 in vitadock.sh."
        ;;
    3)
        echo "Removed custom gpu_mem override from ${BOOT_CFG} (restored OS default)."
        ;;
esac

if whiptail --backtitle "vd2027 Optimizer" --title "Reboot Required" \
    --yesno "Boot memory changes in ${BOOT_CFG} take effect after a reboot.\n\nReboot now?" 10 66; then
    reboot
fi
