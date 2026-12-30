#!/usr/bin/env bash
# Install the "press a key to get your session back" service.
# Usage: sudo ./install-takeback.sh USER   (on the computer you connect TO)
set -euo pipefail
[ $# = 1 ] || { sed -n 2,3p "$0"; exit 1; }
install -m755 "$(dirname "$0")/gliff-takeback" /usr/local/bin/gliff-takeback
cat > /etc/systemd/system/gliff-takeback.service <<UNIT
[Unit]
Description=End a gliff takeover when someone presses a key here

[Service]
ExecStart=/usr/local/bin/gliff-takeback $1
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable gliff-takeback
systemctl restart gliff-takeback
systemctl is-active gliff-takeback
