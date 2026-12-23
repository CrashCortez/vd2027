#!/usr/bin/env bash
set -euo pipefail
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
owner="${SUDO_USER:-pi}"
uid="$(id -u "$owner")"
chmod 755 "${repo_dir}/vitadock.sh"

