#!/usr/bin/env bash
# Carbon Shell — Toggle Hyper-Tunnel Focus HUD (Super + Shift + H)

ACTION="${1:-toggle}"
case "$ACTION" in
    open)   SOCK_CMD="open-focus";  IPC_FN="open" ;;
    close)  SOCK_CMD="close-focus"; IPC_FN="close" ;;
    *)      SOCK_CMD="focus";       IPC_FN="toggle" ;;
esac

# Fastest zero-latency IPC path via Carbon Shell Unix socket
if [ -S "/tmp/carbon-shell.sock" ] && command -v socat >/dev/null 2>&1; then
    if printf '%s\n' "$SOCK_CMD" | socat -T0.25 - UNIX-CONNECT:/tmp/carbon-shell.sock >/dev/null 2>&1; then
        exit 0
    fi
fi

CONFIG_PATH="${HOME}/.local/share/quickshell/carbon"
QS_BIN="${HOME}/.local/bin/quickshell"
[ -x "$QS_BIN" ] || QS_BIN="$(command -v quickshell 2>/dev/null)"

if [ -n "$QS_BIN" ]; then
    "$QS_BIN" ipc --any-display -p "$CONFIG_PATH" call focus "$IPC_FN" 2>/dev/null && exit 0
fi

if [ -x "${HOME}/.config/carbon/scripts/carbon-ipc.sh" ]; then
    sh "${HOME}/.config/carbon/scripts/carbon-ipc.sh" "$SOCK_CMD" 2>/dev/null && exit 0
elif [ -x "${HOME}/.config/hypr/scripts/carbon-ipc.sh" ]; then
    sh "${HOME}/.config/hypr/scripts/carbon-ipc.sh" "$SOCK_CMD" 2>/dev/null && exit 0
fi

exit 0
