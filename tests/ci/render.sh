#!/usr/bin/env bash
set -euo pipefail
# Run only in the disposable container, not against the user's session.
export XDG_RUNTIME_DIR
XDG_RUNTIME_DIR=$(mktemp -d)
chmod 700 "$XDG_RUNTIME_DIR"
export WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman
export QT_QUICK_BACKEND=software QT_QPA_PLATFORM=wayland
compositor_pid=''
cleanup() {
  [[ -z $compositor_pid ]] || kill "$compositor_pid" 2>/dev/null || true
  rm -rf -- "$XDG_RUNTIME_DIR"
}
trap cleanup EXIT
printf 'output * mode 1920x1080\nseat * hide_cursor 1000\n' > "$XDG_RUNTIME_DIR/sway.conf"
sway --unsupported-gpu --config "$XDG_RUNTIME_DIR/sway.conf" > "$XDG_RUNTIME_DIR/sway.log" 2>&1 &
compositor_pid=$!
for _ in $(seq 1 100); do
  for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
    [[ -S $socket ]] || continue
    export WAYLAND_DISPLAY="${socket##*/}"
    break 2
  done
  sleep 0.1
done
[[ -n ${WAYLAND_DISPLAY:-} ]] || { cat "$XDG_RUNTIME_DIR/sway.log"; exit 1; }
pacman -Q quickshell qt6-base qt6-declarative python-cryptography sway
PROTONAUTH_QML_TEST=1 node --test tests/startup.test.js
PROTONAUTH_QML_TEST=1 node --test tests/refresh-integration.test.js
PROTONAUTH_QML_TEST=1 node --test tests/privacy-reopen.test.js
PROTONAUTH_QML_TEST=1 node --test tests/motion.test.js
PROTONAUTH_QML_TEST=1 node --test tests/copy-only.test.js
PROTONAUTH_QML_TEST=1 node --test tests/clipboard-cancel.test.js
PROTONAUTH_QML_TEST=1 node --test tests/guided-setup.test.js
for density in comfortable compact; do
  PROTONAUTH_QML_TEST=1 PROTONAUTH_LAYOUT_DENSITY="$density" node --test tests/layout.test.js
  PROTONAUTH_QML_TEST=1 PROTONAUTH_LAYOUT_DENSITY="$density" PROTONAUTH_LAYOUT_COUNT=6 PROTONAUTH_LAYOUT_FONT=16 node --test tests/layout.test.js
done

# Edge counts use a fully isolated session and synthetic model rows.
for count in 1 1000; do
  PROTONAUTH_QML_TEST=1 PROTONAUTH_LAYOUT_COUNT="$count" node --test tests/layout.test.js
done
