#!/usr/bin/env zsh
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

D64_TARGETS=(
    "$SCRIPT_DIR/bin/dnave64_ntsc.d64"
    "$SCRIPT_DIR/bin/dnave64_pal.d64"
)

# Find c1541 executable
C1541_BIN="/opt/homebrew/bin/c1541"
if [ ! -f "$C1541_BIN" ]; then
    C1541_BIN="c1541"
fi

if ! command -v "$C1541_BIN" >/dev/null 2>&1 && [ ! -x "$C1541_BIN" ]; then
    echo "==> Error: c1541 utility not found."
    exit 1
fi

DELETED_ANY=0
for D64_TARGET in "${D64_TARGETS[@]}"; do
    if [ -f "$D64_TARGET" ]; then
        echo "==> Resetting/deleting highscores on $D64_TARGET..."
        "$C1541_BIN" -attach "$D64_TARGET" -delete "highscores" >/dev/null 2>&1 || true
        DELETED_ANY=1
    fi
done

if [[ "$DELETED_ANY" -eq 0 ]]; then
    echo "==> Note: No D64 disk images found. Nothing to delete."
    exit 0
fi

echo "==> Done. On next launch, high scores will reset to factory defaults."
