#!/usr/bin/env zsh
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

NO_BUILD=0
STANDARD="ntsc"                # Default to NTSC
BUILD_FLAGS=()

for arg in "$@"; do
    case "$arg" in
        --no-build|--skip-build|-n)
            NO_BUILD=1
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
            echo "Usage: $0 [--pal | --ntsc] [-debug] [--no-build]"
            echo "  --pal, pal       Debug PAL D64 (50 Hz)"
            echo "  --ntsc, ntsc     Debug NTSC D64 (60 Hz, default)"
            echo "  -debug, --debug  Compile with -debug (God mode + DEBUG HUD)"
            echo "  --no-build, -n   Skip build step and launch existing files"
            exit 0
            ;;
    esac
done

D64_PATH="$SCRIPT_DIR/bin/dnave64_${STANDARD}.d64"
SYMBOLS_PATH="$SCRIPT_DIR/bin/dnave64_${STANDARD}.lbl"

if [[ "$NO_BUILD" -eq 1 ]]; then
    echo "==> Skipping build (launching existing files)..."
    if [[ ! -f "$D64_PATH" ]]; then
        echo "==> Note: No existing D64 disk image found ($D64_PATH). Running build.sh --$STANDARD first..."
        "$SCRIPT_DIR/build.sh" "--$STANDARD" "${BUILD_FLAGS[@]}"
    fi
else
    echo "==> Compiling latest C64 D64 disk image ($STANDARD)..."
    "$SCRIPT_DIR/build.sh" "--$STANDARD" "${BUILD_FLAGS[@]}"
fi

DEBUGGER_ARGS=()
if [[ -f "$SYMBOLS_PATH" ]]; then
    DEBUGGER_ARGS+=(-symbols "$SYMBOLS_PATH")
fi

DEBUGGER_ARGS+=(-d64 "$D64_PATH" -autorundisk)

# Locate Retro Debugger / C64 Debugger across environments
DEBUGGER_APP="${DEBUGGER_APP:-${RETRO_DEBUGGER_APP:-}}"

# 1. Check relative sibling repositories & standard application locations
if [[ -z "$DEBUGGER_APP" || ! -d "$DEBUGGER_APP" ]]; then
    for candidate in \
        "$SCRIPT_DIR/../Drean64/RetroDebugger/Retro Debugger.app" \
        "$SCRIPT_DIR/../RetroDebugger/Retro Debugger.app" \
        "$SCRIPT_DIR/../RetroDebugger/RetroDebugger.app" \
        "$SCRIPT_DIR/../C64Debugger/C64 Debugger.app" \
        "$SCRIPT_DIR/../C64Debugger/C64Debugger.app" \
        "/Applications/Retro Debugger.app" \
        "/Applications/RetroDebugger.app" \
        "/Applications/C64 Debugger.app" \
        "/Applications/C64Debugger.app" \
        "$HOME/Applications/Retro Debugger.app" \
        "$HOME/Applications/RetroDebugger.app" \
        "$HOME/Applications/C64 Debugger.app" \
        "$HOME/Applications/C64Debugger.app"; do
        if [[ -d "$candidate" ]]; then
            DEBUGGER_APP="$candidate"
            break
        fi
    done
fi

# 2. Check macOS Spotlight metadata if still not found
if [[ -z "$DEBUGGER_APP" || ! -d "$DEBUGGER_APP" ]] && command -v mdfind >/dev/null 2>&1; then
    for name in "Retro Debugger.app" "RetroDebugger.app" "C64 Debugger.app" "C64Debugger.app"; do
        found="$(mdfind "kMDItemFSName == '$name'" 2>/dev/null | head -n 1)"
        if [[ -n "$found" && -d "$found" ]]; then
            DEBUGGER_APP="$found"
            break
        fi
    done
fi

# 3. Check for standalone CLI executable in PATH
DEBUGGER_BIN="${RETRO_DEBUGGER_BIN:-}"
if [[ -z "$DEBUGGER_APP" && -z "$DEBUGGER_BIN" ]]; then
    for bin in "Retro Debugger" "RetroDebugger" "retrodebugger" "C64 Debugger" "C64Debugger" "c64debugger"; do
        if command -v "$bin" >/dev/null 2>&1; then
            DEBUGGER_BIN="$bin"
            break
        fi
    done
fi

# 4. Launch debugger
if [[ -n "$DEBUGGER_APP" && -d "$DEBUGGER_APP" ]]; then
    echo "==> Launching Retro Debugger with $D64_PATH..."
    DEBUGGER_EXE=""
    for exe_candidate in \
        "$DEBUGGER_APP/Contents/MacOS/Retro Debugger" \
        "$DEBUGGER_APP/Contents/MacOS/RetroDebugger" \
        "$DEBUGGER_APP/Contents/MacOS/C64 Debugger" \
        "$DEBUGGER_APP/Contents/MacOS/C64Debugger"; do
        if [[ -x "$exe_candidate" ]]; then
            DEBUGGER_EXE="$exe_candidate"
            break
        fi
    done

    # If already running, pass new disk via -pass hot-reload
    APP_NAME="$(basename "$DEBUGGER_APP" .app)"
    if pgrep -f "$APP_NAME" >/dev/null 2>&1 && [[ -n "$DEBUGGER_EXE" ]]; then
        "$DEBUGGER_EXE" -pass "${DEBUGGER_ARGS[@]}" &
        osascript -e "tell application \"$APP_NAME\" to activate" 2>/dev/null || true
    else
        open -a "$DEBUGGER_APP" --args "${DEBUGGER_ARGS[@]}"
    fi
elif [[ -n "$DEBUGGER_BIN" ]]; then
    echo "==> Launching $DEBUGGER_BIN with $D64_PATH..."
    "$DEBUGGER_BIN" "${DEBUGGER_ARGS[@]}"
else
    echo "==> Error: Retro Debugger / C64 Debugger not found."
    echo ""
    echo "Please install Retro Debugger (or C64 Debugger) into /Applications,"
    echo "place it in a sibling folder, or export DEBUGGER_APP:"
    echo "  export DEBUGGER_APP=\"/path/to/Retro Debugger.app\""
    exit 1
fi
