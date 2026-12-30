#!/usr/bin/env bash
# Make this computer reachable for `gliff` takeover from another one.
# Usage: takeover/setup-host.sh CLIENT_SSH_HOST VPN_CONNECTION VPN_SUBNET
# Run as your user on the computer you connect TO; it asks for sudo itself.
set -euo pipefail
[ $# = 3 ] || { sed -n 2,4p "$0"; exit 1; }
client=$1 vpn=$2 subnet=$3
cd "$(dirname "$0")/.."
server=$HOME/.local/lib/gliff-takeover/gliff-server
install -Dm755 target/release/gliff-server "$server"

nmcli connection modify "$vpn" connection.autoconnect yes
nmcli connection up "$vpn"
ip=$(nmcli -g ipv4.addresses connection show "$vpn" | cut -d/ -f1)

# The client's key, made there if it has none.
key=$(ssh "$client" 'mkdir -p ~/.ssh; [ -f ~/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N "" -f ~/.ssh/id_ed25519; cat ~/.ssh/id_ed25519.pub')
mkdir -p ~/.ssh && chmod 700 ~/.ssh
grep -qxF "$key" ~/.ssh/authorized_keys 2>/dev/null || echo "$key" >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys

# Keys only, and only from the VPN.
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\n' | sudo tee /etc/ssh/sshd_config.d/10-gliff.conf >/dev/null
sudo systemctl enable --now sshd
sudo ufw allow from "$subnet" to any port 22 proto tcp

sudo install -m755 takeover/gliff-takeback /usr/local/bin/gliff-takeback
sudo tee /etc/systemd/system/gliff-takeback.service >/dev/null <<UNIT
[Unit]
Description=End a gliff takeover when someone presses a key here

[Service]
ExecStart=/usr/local/bin/gliff-takeback $USER
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now gliff-takeback

# On the client: a host entry and a launcher.
hostkey=$(cut -d' ' -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)
name=$(hostname)
ssh "$client" bash -s <<REMOTE
set -eu
grep -q '^Host work\$' ~/.ssh/config 2>/dev/null || printf '\nHost work\n  HostName $ip\n  User $USER\n  HostKeyAlias $name\n' >> ~/.ssh/config
grep -q '^$name ' ~/.ssh/known_hosts 2>/dev/null || echo '$name $hostkey' >> ~/.ssh/known_hosts
mkdir -p ~/.local/share/applications
cat > ~/.local/share/applications/gliff-work.desktop <<APP
[Desktop Entry]
Type=Application
Name=Work computer
Exec=gliff --headless --server-bin "$server --takeover" work
Icon=gliff
APP
ssh -o BatchMode=yes work true && echo "OK: the client reaches this computer"
REMOTE
