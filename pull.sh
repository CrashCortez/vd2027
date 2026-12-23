#!/usr/bin/env bash
# DESC: Pull Latest vd2027 Changes from GitHub
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -d "${REPO_DIR}/.git" ]]; then
    echo "Error: ${REPO_DIR} is not a Git clone."
    exit 1
fi

if ! command -v git >/dev/null 2>&1; then
    echo "Error: git is not installed. Run: sudo apt-get install -y git"
    exit 1
fi

run_git() {
    if [[ $EUID -eq 0 && -n "${SUDO_USER:-}" ]]; then
        sudo -u "$SUDO_USER" git -c "safe.directory=${REPO_DIR}" -C "$REPO_DIR" "$@"
    else
        git -c "safe.directory=${REPO_DIR}" -C "$REPO_DIR" "$@"
    fi
}

echo "Fetching latest changes for ${REPO_DIR}..."
run_git fetch origin main
run_git reset --hard origin/main

find "$REPO_DIR" -type f -name '*.sh' -exec chmod +x {} +

if [[ -e /dev/vitavideo ]]; then
    echo "PS Vita detected — restarting vitadock.service..."
    systemctl restart vitadock.service 2>/dev/null || true
fi

echo "Done! Updated to commit $(run_git rev-parse --short HEAD)."
