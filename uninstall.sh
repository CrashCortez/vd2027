#!/usr/bin/env bash
systemctl stop vitadock.service 2>/dev/null || true
rm -f /usr/local/bin/vitadock.sh /etc/udev/rules.d/99-vitadock.rules
rm -f /etc/systemd/system/vitadock.service
udevadm control --reload-rules
systemctl daemon-reload