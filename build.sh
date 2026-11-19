#!/usr/bin/env zsh
set -e

# Find ACME assembler executable
ACME_BIN="/opt/homebrew/bin/acme"
if [ ! -f "$ACME_BIN" ]; then
    ACME_BIN="acme"
fi

echo "==> Using ACME Assembler: $ACME_BIN"

# Create output bin directory
mkdir -p bin

# Pre-bake title screen bitmap asset if source logo exists
if [ -f "tools/build_title_bitmap.py" ] && [ -f "assets/DreanNAVE64.png" ]; then
    echo "==> Pre-baking title bitmap asset..."
    python3 tools/build_title_bitmap.py
fi

# ------------------------------------------------------------------------------
# 1. DISK BUILD (with 1541 Disk I/O & High Scores Persistence)
# ------------------------------------------------------------------------------
echo "==> [1/2] Assembling Disk Version (bin/drean_nave_64_disk.prg)..."
"$ACME_BIN" --cpu 6502 --labeldump bin/drean_nave_64_disk.vs --vicelabels bin/vice_disk.lbl src/main.asm
cp -f bin/vice_disk.lbl bin/vice.lbl 2>/dev/null || true

DISK_PRG_FILE="bin/drean_nave_64_disk.prg"
echo "==> Disk PRG assembled: $DISK_PRG_FILE"

# Find c1541 disk utility executable
C1541_BIN="/opt/homebrew/bin/c1541"
if [ ! -f "$C1541_BIN" ]; then
    C1541_BIN="c1541"
fi

# Build D64 disk image with game PRG (fresh factory state without saved highscores)
DISK_D64_TARGET="bin/drean_nave_64_disk.d64"
TMP_HISCORE="/tmp/nave_hiscores_sync.prg"

rm -f "$TMP_HISCORE"

if command -v "$C1541_BIN" >/dev/null 2>&1 || [ -x "$C1541_BIN" ]; then
    echo "==> Creating fresh D64 disk image (resetting high scores to factory defaults): $DISK_D64_TARGET..."

    rm -f "$DISK_D64_TARGET"
    "$C1541_BIN" -format "drean nave 64,dn" d64 "$DISK_D64_TARGET" \
                -write "$DISK_PRG_FILE" "drean nave 64" >/dev/null

    echo "==> Disk image created: $DISK_D64_TARGET"
else
    echo "==> Note: c1541 utility not found. Skipping D64 creation."
fi

# ------------------------------------------------------------------------------
# 2. TAPE BUILD (Cassette Tape Version - Zero Disk I/O, Session High Scores in RAM)
# ------------------------------------------------------------------------------
echo "==> [2/2] Assembling Tape Version (bin/drean_nave_64_tape.prg)..."
"$ACME_BIN" --cpu 6502 -DTAPE_BUILD=1 --labeldump bin/drean_nave_64_tape.vs --vicelabels bin/vice_tape.lbl src/main.asm

TAPE_PRG_FILE="bin/drean_nave_64_tape.prg"
echo "==> Tape PRG assembled: $TAPE_PRG_FILE"

# Generate C64 TAP cassette tape image
TAPE_TAP_TARGET="bin/drean_nave_64_tape.tap"

if [ -f "tools/prg2tap.py" ]; then
    rm -f "$TAPE_TAP_TARGET"
    python3 tools/prg2tap.py "$TAPE_PRG_FILE" "$TAPE_TAP_TARGET" "DREAN NAVE 64"
    echo "==> Tape image created: $TAPE_TAP_TARGET"
else
    echo "==> Note: tools/prg2tap.py not found. Skipping TAP creation."
fi

echo "==> Dual build complete! Generated deliverables:"
echo "    - Disk: bin/drean_nave_64_disk.prg, bin/drean_nave_64_disk.d64"
echo "    - Tape: bin/drean_nave_64_tape.prg, bin/drean_nave_64_tape.tap"
