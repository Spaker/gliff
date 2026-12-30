#!/usr/bin/env bash
# Takeover against a nested Hyprland: run inside a Hyprland session, after
# `cargo build --release -p gliff-server -p gliff-probe`. It never touches the
# outer session.
set -uo pipefail
cd "$(dirname "$0")/.."
T=$(mktemp -d); PIDS=(); NEST=""
cleanup() { for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null; done; }
trap cleanup EXIT
fail() { echo "FAIL: $*"; cat "$T/server.log" 2>/dev/null | tail -30; exit 1; }

echo 'hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_splash_rendering = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })' > "$T/hypr.lua"
# Stand-in lock: records what the screens looked like when it was asked.
cat > "$T/omarchy-system-lock" <<L
#!/bin/sh
hyprctl -j layers | grep -c gliff-privacy >> "$T/covers-at-lock"
L
chmod +x "$T/omarchy-system-lock"
before=$(ls "$XDG_RUNTIME_DIR/hypr")
PATH="$T:$PATH" HYPRLAND_INSTANCE_SIGNATURE= Hyprland -c "$T/hypr.lua" >"$T/hypr.log" 2>&1 & PIDS+=($!)
sleep 6
NEST=$(comm -13 <(sort <<<"$before") <(ls "$XDG_RUNTIME_DIR/hypr" | sort) | head -1)
[ -n "$NEST" ] && [ "$NEST" != "$HYPRLAND_INSTANCE_SIGNATURE" ] || fail "no nested Hyprland"
h() { hyprctl -i "$NEST" "$@"; }
real=$(h -j monitors | jq -r '.[0].name')
where() { h -j workspaces | jq -r '.[] | select(.id==1) | .monitor'; }
h dispatch 'hl.dsp.focus({ workspace = 1 })' >/dev/null 2>&1
NWD=$(sed -n 2p "$XDG_RUNTIME_DIR/hypr/$NEST/hyprland.lock")
WAYLAND_DISPLAY=$NWD foot >/dev/null 2>&1 & PIDS+=($!)
sleep 1

RUST_LOG=info target/release/gliff-server --takeover --instance "$NEST" --video cpu --listen 127.0.0.1:9077 2>"$T/server.log" & SP=$!; PIDS+=($SP)
sleep 1
target/release/gliff-probe --video cpu serve-test --connect 127.0.0.1:9077 --frames 100000 >"$T/probe.log" 2>&1 & CP=$!; PIDS+=($CP)
sleep 4
echo "during: workspace 1 on $(where) (was $real)"
[[ $(where) == gliff-* ]] || fail "workspace did not move"
covers=$(h -j layers | grep -c gliff-privacy)
echo "during: $covers black cover(s)"; [ "$covers" -ge 1 ] || fail "no cover"
grep -q "local input off" "$T/server.log" && echo "during: local input off" || fail "input still on"

kill -TERM "$SP"   # what the takeback service does
sleep 9
echo "after: covers at the moment of the lock: $(head -1 "$T/covers-at-lock" 2>/dev/null)"
[ "$(head -1 "$T/covers-at-lock" 2>/dev/null || echo 0)" -ge 1 ] || fail "lock did not come before uncovering"
[ "$(h -j layers | grep -c gliff-privacy)" = 0 ] || fail "cover left behind"
[ "$(where)" = "$real" ] || fail "workspace not returned ($(where))"
kill -0 "$SP" 2>/dev/null && fail "server still running"
echo "PASS"
