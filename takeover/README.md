# Takeover mode

`gliff-server --takeover` works like a remote desktop login to your running
session: every workspace moves to a private screen sized to the client, the
computer's own screens go black, its keyboard and mouse are off, and it locks
before they come back. Pressing a key there ends the session (with the
`gliff-takeback` service).

Built from omacom/gliff 0.5.3 plus the open pull requests #127, #176 (server
side) and #58.

    cargo build --release -p gliff-server
    takeover/setup-host.sh CLIENT_SSH_HOST THIS_ADDRESS CLIENT_SUBNET

On the client, the packaged gliff is enough:

    gliff --headless --server-bin '/home/YOU/.local/lib/gliff-takeover/gliff-server --takeover' work

`takeover/test-nested.sh` checks it against a nested Hyprland.
