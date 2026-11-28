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

# Find c1541 disk utility executable
C1541_BIN="/opt/homebrew/bin/c1541"
if [ ! -f "$C1541_BIN" ]; then
    C1541_BIN="c1541"
fi

if ! command -v "$C1541_BIN" >/dev/null 2>&1 && [ ! -x "$C1541_BIN" ]; then
    echo "==> Error: c1541 utility not found. Cannot create D64 disk images."
    exit 1
fi

# Parse build arguments for video standard
DO_PAL=0
DO_NTSC=0

for arg in "$@"; do
    case "$arg" in
        --pal|-pal|pal)
            DO_PAL=1
            ;;
        --ntsc|-ntsc|ntsc)
            DO_NTSC=1
            ;;
        --all|-all|all|--both|both)
            DO_PAL=1
            DO_NTSC=1
            ;;
        -h|--help)
            echo "Usage: $0 [--pal | --ntsc | --all]"
            echo "  --pal, pal       Build PAL D64 edition (50 Hz)"
            echo "  --ntsc, ntsc     Build NTSC D64 edition (60 Hz)"
            echo "  --all, all       Build both PAL and NTSC D64 editions (default)"
            exit 0
            ;;
    esac
done

# If no specific standard was requested, build both by default
if [[ "$DO_PAL" -eq 0 && "$DO_NTSC" -eq 0 ]]; then
    DO_PAL=1
    DO_NTSC=1
fi

build_standard() {
    local STD="$1"        # "pal" or "ntsc"
    local STD_UPPER="${(U)STD}"
    local ACME_EXTRA_FLAGS=()

    if [[ "$STD" == "ntsc" ]]; then
        ACME_EXTRA_FLAGS=(-DNTSC_BUILD=1)
    fi

    echo ""
    echo "=============================================================================="
    echo "==> Building Drean NAVE 64 [$STD_UPPER Edition]..."
    echo "=============================================================================="

    local TEMP_PRG="bin/.tmp_dnave64_${STD}.prg"
    local D64="bin/dnave64_${STD}.d64"
    local VS="bin/dnave64_${STD}.vs"
    local LBL="bin/dnave64_${STD}.lbl"
    local DEFAULT_HISCORES_PRG="bin/.tmp_highscores_${STD}.prg"

    # 1. Assembling Executable (format cbm includes 2-byte $0801 load address header)
    echo "==> Assembling $STD_UPPER PRG..."
    "$ACME_BIN" --cpu 6502 -f cbm "${ACME_EXTRA_FLAGS[@]}" --labeldump "$VS" --vicelabels "$LBL" -o "$TEMP_PRG" src/main.asm

    # 2. Build D64 disk image with game PRG and default factory HIGHSCORES file
    echo "==> Generating default factory high scores for $STD_UPPER..."
    python3 tools/generate_default_highscores.py "$LBL" "$DEFAULT_HISCORES_PRG"

    echo "==> Creating $STD_UPPER D64 disk image ($D64)..."
    rm -f "$D64"
    "$C1541_BIN" -format "dnave64,dn" d64 "$D64" \
                -write "$TEMP_PRG" "dnave64" \
                -write "$DEFAULT_HISCORES_PRG" "highscores" >/dev/null

    # Clean up temporary PRG files so only .d64 remains as deliverable
    rm -f "$TEMP_PRG" "$DEFAULT_HISCORES_PRG"
    echo "==> $STD_UPPER Disk image created: $D64"
}

if [[ "$DO_PAL" -eq 1 ]]; then
    build_standard "pal"
fi

if [[ "$DO_NTSC" -eq 1 ]]; then
    build_standard "ntsc"
fi

echo ""
echo "=============================================================================="
echo "==> Build complete! Generated deliverables in bin/:"
if [[ "$DO_PAL" -eq 1 ]]; then
    echo "    - PAL (50 Hz):  bin/dnave64_pal.d64"
fi
if [[ "$DO_NTSC" -eq 1 ]]; then
    echo "    - NTSC (60 Hz): bin/dnave64_ntsc.d64"
fi
echo "=============================================================================="
