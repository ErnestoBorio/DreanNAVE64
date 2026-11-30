#!/usr/bin/env python3
"""
tools/pack_html.py - Packages the C64 .PRG executable into a standalone offline HTML game.
Uses portable-retro-games (https://github.com/aciderix/portable-retro-games).
Embeds the WebAssembly VICE core (vice_x64sc), touch controls, and base64 ROM into docs/index.html.
"""

import os
import sys
import glob
import subprocess

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKER_DIR = os.path.join(REPO_ROOT, "tools", "packer")
PACKER_SCRIPT = os.path.join(PACKER_DIR, "pack_game.py")
DOCS_DIR = os.path.join(REPO_ROOT, "docs")
OUT_HTML = os.path.join(DOCS_DIR, "index.html")

def find_prg():
    if len(sys.argv) > 1 and os.path.isfile(sys.argv[1]):
        return sys.argv[1]

    # Search candidates in bin/
    candidates = [
        os.path.join(REPO_ROOT, "bin", "dnave64_pal.prg"),
        os.path.join(REPO_ROOT, "bin", "dnave64_ntsc.prg"),
    ]
    for c in candidates:
        if os.path.isfile(c):
            return c

    # Search any versioned PRG in bin/
    versioned = sorted(glob.glob(os.path.join(REPO_ROOT, "bin", "dnave64_*.prg")), reverse=True)
    if versioned:
        return versioned[0]

    return None

def ensure_packer():
    if os.path.isfile(PACKER_SCRIPT):
        return True

    print("==> Packer not found at tools/packer/. Cloning portable-retro-games...")
    tmp_clone = "/tmp/portable-retro-games"
    if not os.path.isdir(tmp_clone):
        cmd = ["git", "clone", "--depth", "1", "https://github.com/aciderix/portable-retro-games.git", tmp_clone]
        res = subprocess.run(cmd)
        if res.returncode != 0:
            print("Error: Failed to clone portable-retro-games.")
            return False

    os.makedirs(os.path.join(PACKER_DIR, "cores"), exist_ok=True)
    src_universal = os.path.join(tmp_clone, "packers", "universal")
    import shutil
    shutil.copy2(os.path.join(src_universal, "pack_game.py"), PACKER_SCRIPT)

    core_files = [
        "vice_x64sc-wasm.data", "vice_x64sc-legacy-wasm.data",
        "emulator.min.css", "emulator.min.js", "GameManager.js",
        "gamepad.js", "nipplejs.js", "shaders.js", "socket.io.min.js",
        "storage.js", "extract7z.js", "extractzip.js", "libunrar.js", "libunrar.wasm"
    ]
    for f in core_files:
        src = os.path.join(src_universal, "cores", f)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(PACKER_DIR, "cores", f))

    return os.path.isfile(PACKER_SCRIPT)

def main():
    prg_path = find_prg()
    if not prg_path:
        print("Error: No PRG file found in bin/. Please run ./build.sh first.")
        sys.exit(1)

    if not ensure_packer():
        print("Error: portable-retro-games packer is not available.")
        sys.exit(1)

    os.makedirs(DOCS_DIR, exist_ok=True)

    print(f"==> Packaging {prg_path} into {OUT_HTML} using portable-retro-games...")
    cmd = [
        sys.executable,
        PACKER_SCRIPT,
        prg_path,
        "--system", "c64",
        "--title", "Drean NAVE 64",
        "--color", "#00f0ff",
        "--output", OUT_HTML
    ]

    res = subprocess.run(cmd)
    if res.returncode != 0:
        print(f"Error: Packing failed with exit code {res.returncode}")
        sys.exit(res.returncode)

    # Ensure startOnLoaded is true so the game starts automatically without needing to click the start button
    if os.path.isfile(OUT_HTML):
        with open(OUT_HTML, "r", encoding="utf-8") as f:
            html_content = f.read()
        if "window.EJS_startOnLoaded = false;" in html_content:
            html_content = html_content.replace(
                "window.EJS_startOnLoaded = false;",
                "window.EJS_startOnLoaded = true;"
            )
            with open(OUT_HTML, "w", encoding="utf-8") as f:
                f.write(html_content)

    # Ensure .nojekyll is present so GitHub Pages serves raw files without Jekyll processing
    nojekyll = os.path.join(DOCS_DIR, ".nojekyll")
    with open(nojekyll, "w") as f:
        pass

    print(f"\n✅ Successfully generated standalone HTML game in: {OUT_HTML}")

if __name__ == "__main__":
    main()
