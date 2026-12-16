#!/usr/bin/env python3
"""
tools/pack_html.py - Packages the C64 .PRG executable into a standalone offline HTML game.
Uses portable-retro-games (https://github.com/aciderix/portable-retro-games).
Embeds the WebAssembly VICE core (vice_x64sc), touch controls, and base64 ROM into docs/index.html.
"""

import os
import re
import sys
import glob
import zlib
import base64
import struct
import subprocess
from urllib.parse import quote

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKER_DIR = os.path.join(REPO_ROOT, "tools", "packer")
PACKER_SCRIPT = os.path.join(PACKER_DIR, "pack_game.py")
SPRITES_ASM = os.path.join(REPO_ROOT, "src", "sprites_data.asm")
DOCS_DIR = os.path.join(REPO_ROOT, "docs")
OUT_HTML = os.path.join(DOCS_DIR, "index.html")


def load_small_ship_upward():
    """Parses Stage 1 player ship sprite (12x9) and rotates 90 deg CCW to point upward (9x12)."""
    with open(SPRITES_ASM, "r", encoding="utf-8") as f:
        text = f.read()

    match = re.search(r"g_sprite_player_ship_1:\s*(.*?)(?:\n\S|\Z)", text, re.S)
    if not match:
        raise ValueError("Could not find g_sprite_player_ship_1 in src/sprites_data.asm")

    vals = [int(x, 16) for x in re.findall(r"\$([0-9a-fA-F]{2})", match.group(1))]
    if len(vals) < 27:
        raise ValueError("Unexpected byte count for g_sprite_player_ship_1")

    grid = []
    for r in range(9):
        b0, b1, b2 = vals[r * 3 : (r + 1) * 3]
        bits = (b0 << 16) | (b1 << 8) | b2
        row = []
        for mc in range(6):
            color_idx = (bits >> (22 - mc * 2)) & 3
            row.extend([color_idx, color_idx])
        grid.append(row)

    h, w = len(grid), len(grid[0])
    # Rotate 90 deg CCW (TATE vertical orientation: +X becomes Up)
    return [[grid[c][w - 1 - r] for c in range(h)] for r in range(w)]


def encode_rgba_png(width, height, rows):
    """Encodes a 2D RGBA tuple matrix into PNG bytes using stdlib zlib."""
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        for r, g, b, a in rows[y]:
            raw.extend((r, g, b, a))

    def chunk(ctype, data):
        crc = zlib.crc32(ctype + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 9)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def build_ship_favicon_tags():
    """Builds inline SVG + 128x128 PNG favicon tags of the Stage 1 ship pointing upward."""
    ship = load_small_ship_upward()  # 12 rows x 9 cols
    # C64 Colodore colors matching player.asm (MC0=White, SPR0=Cyan, MC1=Medium Gray)
    svg_colors = {1: "#ffffff", 2: "#75cec8", 3: "#7b7b7b"}
    png_colors = {
        1: (255, 255, 255, 255),
        2: (117, 206, 200, 255),
        3: (123, 123, 123, 255),
    }

    rects = []
    for y, row in enumerate(ship):
        for x, val in enumerate(row):
            if val in svg_colors:
                rects.append(
                    f'<rect x="{x + 2.5:g}" y="{y + 1}" width="1" height="1" fill="{svg_colors[val]}"/>'
                )

    svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 14 14" shape-rendering="crispEdges">'
        '<rect width="14" height="14" rx="2" fill="#000000"/>'
        + "".join(rects)
        + "</svg>"
    )
    svg_uri = "data:image/svg+xml," + quote(svg, safe="")

    # 128x128 PNG fallback / touch icon (10x crisp pixel scaling, centered at (19, 4))
    size, scale, ox, oy = 128, 10, 19, 4
    radius = 18
    rows = []
    for py in range(size):
        line = []
        for px in range(size):
            # Rounded square mask (transparent outside corners)
            dx = max(0, radius - px, px - (size - 1 - radius))
            dy = max(0, radius - py, py - (size - 1 - radius))
            if dx * dx + dy * dy > radius * radius:
                line.append((0, 0, 0, 0))
            else:
                line.append((0, 0, 0, 255))
        rows.append(line)

    for sy, row in enumerate(ship):
        for sx, val in enumerate(row):
            if val not in png_colors:
                continue
            col = png_colors[val]
            for dy in range(scale):
                for dx in range(scale):
                    rows[oy + sy * scale + dy][ox + sx * scale + dx] = col

    png_b64 = base64.b64encode(encode_rgba_png(size, size, rows)).decode("ascii")
    png_uri = f"data:image/png;base64,{png_b64}"

    return (
        f'<link rel="icon" type="image/svg+xml" href="{svg_uri}">\n'
        f'<link rel="alternate icon" type="image/png" sizes="128x128" href="{png_uri}">\n'
        f'<link rel="apple-touch-icon" sizes="128x128" href="{png_uri}">'
    )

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

    # Post-process HTML: ensure startOnLoaded=true and inject upward Stage 1 ship favicon
    if os.path.isfile(OUT_HTML):
        with open(OUT_HTML, "r", encoding="utf-8") as f:
            html_content = f.read()

        if "window.EJS_startOnLoaded = false;" in html_content:
            html_content = html_content.replace(
                "window.EJS_startOnLoaded = false;",
                "window.EJS_startOnLoaded = true;"
            )

        favicon_tags = build_ship_favicon_tags()
        html_content = re.sub(
            r'<link rel="(?:icon|alternate icon|apple-touch-icon)"[^>]*>\n?',
            "",
            html_content,
        )
        html_content = html_content.replace(
            "</title>",
            f"</title>\n{favicon_tags}",
            1,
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
