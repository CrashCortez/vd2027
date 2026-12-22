#!/usr/bin/env bash
set -euo pipefail
u="${SUDO_USER:-pi}"
apt-get update && apt-get install -y vlc alsa-utils
install -m 755 vitadock.sh /usr/local/bin/vitadock.sh
install -m 644 99-vitadock.rules /etc/udev/rules.d/99-vitadock.rules
