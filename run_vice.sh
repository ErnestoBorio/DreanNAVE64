#!/usr/bin/env zsh
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

NO_BUILD=0
STANDARD="ntsc"                # Default to NTSC
USE_PRG=0
BUILD_FLAGS=()

for arg in "$@"; do
    case "$arg" in
        --no-build|--skip-build|-n)
            NO_BUILD=1
            ;;
        --prg|-prg|-p)
            USE_PRG=1
            ;;
        --pal|-pal|pal)
            STANDARD="pal"
            ;;
        --ntsc|-ntsc|ntsc)
            STANDARD="ntsc"
            ;;
        -debug|--debug|debug)
            BUILD_FLAGS+=("-debug")
            ;;
        -h|--help)
            echo "Usage: $0 [--pal | --ntsc] [--prg] [-debug] [--no-build]"
            echo "  --pal, pal       Launch PAL in VICE (50 Hz)"
            echo "  --ntsc, ntsc     Launch NTSC in VICE (60 Hz, default)"
            echo "  --prg, -prg      Launch standalone PRG directly (without disk)"
            echo "  -debug, --debug  Compile & launch in debug mode (God mode + DEBUG HUD)"
            echo "  --no-build, -n   Skip build step and launch existing files"
            exit 0
            ;;
    esac
done

STD_UPPER="${(U)STANDARD}"
if [[ "$STANDARD" == "pal" ]]; then
    VICE_STD_FLAG="-pal"
else
    VICE_STD_FLAG="-ntsc"
fi

D64_PATH="$SCRIPT_DIR/bin/dnave64_${STANDARD}.d64"
PRG_PATH="$SCRIPT_DIR/bin/dnave64_${STANDARD}.prg"

if [[ "$NO_BUILD" -eq 1 ]]; then
    echo "==> Skipping build (launching existing $STD_UPPER build)..."
    if [[ "$USE_PRG" -eq 1 && ! -f "$PRG_PATH" ]]; then
        echo "==> Note: No existing PRG found ($PRG_PATH). Running build.sh --$STANDARD first..."
        "$SCRIPT_DIR/build.sh" "--$STANDARD" "${BUILD_FLAGS[@]}"
    elif [[ "$USE_PRG" -eq 0 && ! -f "$D64_PATH" ]]; then
        echo "==> Note: No existing D64 found ($D64_PATH). Running build.sh --$STANDARD first..."
        "$SCRIPT_DIR/build.sh" "--$STANDARD" "${BUILD_FLAGS[@]}"
    fi
else
    echo "==> Compiling latest $STD_UPPER C64 binaries and disk image..."
    "$SCRIPT_DIR/build.sh" "--$STANDARD" "${BUILD_FLAGS[@]}"
fi

if [[ "$USE_PRG" -eq 1 ]]; then
    DISK_ARGS=(-autostart "$PRG_PATH")
    MEDIA_LABEL="PRG ($PRG_PATH)"
else
    DISK_ARGS=(-8 "$D64_PATH" -autostart "$D64_PATH:dnave64")
    MEDIA_LABEL="Drive 8 ($D64_PATH)"
fi

# 1. Check if user specified a custom VICE path in environment
if [[ -n "$VICE_BIN" && -x "$VICE_BIN" ]]; then
    EXEC_CMD=("$VICE_BIN" "$VICE_STD_FLAG" -sound -sounddev coreaudio "${DISK_ARGS[@]}")
elif [[ -n "$VICE_APP" && -d "$VICE_APP" ]]; then
    EXEC_CMD=(open -a "$VICE_APP" --args "$VICE_STD_FLAG" -sound -sounddev coreaudio "${DISK_ARGS[@]}")
fi

# 2. Check for CLI executables in PATH and standard locations
if [[ -z "$EXEC_CMD" ]]; then
    for bin in x64sc x64; do
        if command -v "$bin" >/dev/null 2>&1; then
            EXEC_CMD=("$bin" "$VICE_STD_FLAG" -sound -sounddev coreaudio "${DISK_ARGS[@]}")
            break
        elif [[ -x "/opt/homebrew/bin/$bin" ]]; then
            EXEC_CMD=("/opt/homebrew/bin/$bin" "$VICE_STD_FLAG" -sound -sounddev coreaudio "${DISK_ARGS[@]}")
            break
        elif [[ -x "/usr/local/bin/$bin" ]]; then
            EXEC_CMD=("/usr/local/bin/$bin" "$VICE_STD_FLAG" -sound -sounddev coreaudio "${DISK_ARGS[@]}")
            break
        fi
    done
fi

# 3. Check for macOS Application bundles
if [[ -z "$EXEC_CMD" ]]; then
    for app in \
        "/Applications/VICE/x64sc.app" \
        "/Applications/x64sc.app" \
        "/Applications/VICE.app" \
        "/Applications/VICE/x64.app" \
        "/Applications/x64.app" \
        "$HOME/Applications/VICE/x64sc.app" \
        "$HOME/Applications/x64sc.app" \
        "$HOME/Applications/VICE.app" \
        "$HOME/Applications/VICE/x64.app" \
        "$HOME/Applications/x64.app"; do
        if [[ -d "$app" ]]; then
            EXEC_CMD=(open -a "$app" --args "$VICE_STD_FLAG" -sound -sounddev coreaudio "${DISK_ARGS[@]}")
            break
        fi
    done
fi

# 4. Check LaunchServices for registered app names
if [[ -z "$EXEC_CMD" ]]; then
    for name in x64sc x64 VICE; do
        if osascript -e "id of application \"$name\"" >/dev/null 2>&1; then
            EXEC_CMD=(open -a "$name" --args "$VICE_STD_FLAG" -sound -sounddev coreaudio "${DISK_ARGS[@]}")
            break
        fi
    done
fi

if [[ -z "$EXEC_CMD" ]]; then
    echo "==> Error: VICE emulator (x64sc, x64, or VICE.app) not found."
    echo ""
    echo "Please install VICE via Homebrew or manually:"
    echo "  brew install --cask vice"
    echo ""
    echo "Or specify the path directly:"
    echo "  export VICE_BIN=\"/path/to/x64sc\""
    echo "  export VICE_APP=\"/path/to/VICE.app\""
    exit 1
fi

echo "==> Launching VICE ($STD_UPPER) with $MEDIA_LABEL..."
"${EXEC_CMD[@]}"
