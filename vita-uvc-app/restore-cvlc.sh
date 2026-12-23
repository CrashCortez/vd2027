#!/usr/bin/env bash
# DESC: Switch Launcher Back to cvlc
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${APP_DIR}/.." && pwd)"
LAUNCH_SCRIPT="${REPO_DIR}/vitadock.sh"
BACKUP_SCRIPT="${APP_DIR}/vitadock.cvlc.bak.sh"

if [[ ! -f "$BACKUP_SCRIPT" ]]; then
    echo "No cvlc backup found at ${BACKUP_SCRIPT}."
    exit 1
fi

cp "$BACKUP_SCRIPT" "$LAUNCH_SCRIPT"
chmod 755 "$LAUNCH_SCRIPT"

if [[ -e /dev/vitavideo ]]; then
    systemctl restart vitadock.service 2>/dev/null || true
fi

echo "Restored cvlc launcher to ${LAUNCH_SCRIPT}."
