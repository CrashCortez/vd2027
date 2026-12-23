#!/usr/bin/env bash
# DESC: Install Vitadock
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Use sudo: sudo ./setup.sh"; exit 1; }

REPO_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OWNER="${SUDO_USER:-pi}"
OWNER_ID="$(id -u "$OWNER")"

apt-get update
apt-get install -y vlc alsa-utils

chmod 755 "${REPO_PATH}/vitadock.sh" "${REPO_PATH}/uninstall.sh"

install -m 644 "${REPO_PATH}/99-vitadock.rules" /etc/udev/rules.d/99-vitadock.rules

sed -e "s|__USER__|${OWNER}|g" \
    -e "s|__UID__|${OWNER_ID}|g" \
    -e "s|__REPO_DIR__|${REPO_PATH}|g" \
    "${REPO_PATH}/vitadock.service" > /etc/systemd/system/vitadock.service
chmod 644 /etc/systemd/system/vitadock.service

udevadm control --reload-rules
udevadm trigger
systemctl daemon-reload

echo "Setup complete. ExecStart points to ${REPO_PATH}/vitadock.sh"
