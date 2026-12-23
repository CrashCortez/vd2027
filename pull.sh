#!/usr/bin/env bash
# DESC: Pull Latest vd2027 Changes from GitHub
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ! -d "${REPO_DIR}/.git" ]]; then
    echo "Error: ${REPO_DIR} is not a Git clone."
    exit 1
fi

if ! command -v git >/dev/null 2>&1; then
    echo "Error: git is not installed. Run: sudo apt-get install -y git"
    exit 1
fi

echo "Checking ${REPO_DIR} for updates..."

# Run git as the folder owner when launched via sudo ./wizard.sh so .git permissions stay intact
if [[ $EUID -eq 0 && -n "${SUDO_USER:-}" ]]; then
    sudo -u "$SUDO_USER" git -C "$REPO_DIR" pull --ff-only
else
    git -C "$REPO_DIR" pull --ff-only
fi

find "$REPO_DIR" -type f -name '*.sh' -exec chmod +x {} +

if [[ -e /dev/vitavideo ]]; then
    echo "PS Vita detected — restarting vitadock.service..."
    systemctl restart vitadock.service 2>/dev/null || true
fi

echo "Done! Latest vd2027 files are ready."
