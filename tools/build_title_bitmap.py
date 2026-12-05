#!/usr/bin/env python3
"""
tools/build_title_bitmap.py - Pre-bakes the 320x200 C64 Hi-Res Title Screen Bitmap.

Reads:
- assets/DreanNAVE64.png (103x191 PNG logo)
- src/charset_data.asm (for 8x8 font glyphs, including char 102 copyright and char 103 copyleft)

Generates:
- assets/title_bitmap.bin (8000 bytes raw C64 bitmap data for VIC-II Hi-Res mode)
- bin/title_bitmap.bin (8000 bytes copy for build)
- bin/tate_title_preview.png (TATE rotated PNG preview)
"""

import os
import struct
import zlib

def load_png(filename):
    with open(filename, 'rb') as f:
        data = f.read()

    pos = 8
    idat = bytearray()
    w, h = 0, 0
    bit_depth, color_type = 0, 0
    plte = []
    trns = None
    while pos < len(data):
        length, ctype = struct.unpack('>I4s', data[pos:pos+8])
        if ctype == b'IHDR':
            w, h, bit_depth, color_type = struct.unpack('>IIBB', data[pos+8:pos+8+10])
        elif ctype == b'PLTE':
            raw_plte = data[pos+8:pos+8+length]
            plte = [raw_plte[i:i+3] for i in range(0, len(raw_plte), 3)]
        elif ctype == b'tRNS':
            trns = data[pos+8:pos+8+length]
        elif ctype == b'IDAT':
            idat.extend(data[pos+8:pos+8+length])
        pos += 8 + length + 4

    raw = zlib.decompress(idat)
    pixels = [[0] * w for _ in range(h)]

    if color_type == 3:  # Indexed color
        stride = 1 + w
        prev_row = [0] * w
        is_white = []
        for i, e in enumerate(plte):
            lum = (e[0] + e[1] + e[2]) / 3
            if trns and i < len(trns) and trns[i] == 0:
                is_white.append(0)
            else:
                is_white.append(1 if lum > 100 else 0)

        for y in range(h):
            filter_type = raw[y * stride]
            row_data = list(raw[y * stride + 1 : (y + 1) * stride])
            current_row = [0] * w
            for x in range(w):
                val = row_data[x]
                if filter_type == 0: recon = val
                elif filter_type == 1: recon = (val + (current_row[x-1] if x > 0 else 0)) & 0xff
                elif filter_type == 2: recon = (val + prev_row[x]) & 0xff
                elif filter_type == 3: recon = (val + ((current_row[x-1] if x > 0 else 0) + prev_row[x]) // 2) & 0xff
                elif filter_type == 4:
                    a = current_row[x-1] if x > 0 else 0
                    b = prev_row[x]
                    c = prev_row[x-1] if x > 0 else 0
                    p = a + b - c
                    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                    pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                    recon = (val + pr) & 0xff
                current_row[x] = recon
                pixels[y][x] = is_white[recon] if recon < len(is_white) else 0
            prev_row = current_row
    elif color_type == 0:  # Grayscale
        stride = 1 + (w + 7) // 8 if bit_depth == 1 else 1 + w
        for y in range(h):
            line = raw[y * stride + 1 : (y + 1) * stride]
            for x in range(w):
                if bit_depth == 1:
                    byte_idx = x // 8
                    bit_idx = 7 - (x % 8)
                    if line[byte_idx] & (1 << bit_idx):
                        pixels[y][x] = 1
                else:
                    if line[x] > 100:
                        pixels[y][x] = 1

    return w, h, pixels

def parse_charset(filename):
    charset = {}
    with open(filename, 'r') as f:
        lines = f.readlines()

    current_char = None
    for line in lines:
        line = line.strip()
        if line.startswith('; Char $'):
            p1 = line.find('(')
            p2 = line.find(')')
            if p1 != -1 and p2 != -1:
                current_char = int(line[p1+1:p2])
        elif line.startswith('!byte') and current_char is not None:
            parts = [int(p.strip().replace('$', '0x'), 16) for p in line[5:].split(',')]
            if len(parts) == 8:
                charset[current_char] = parts
                current_char = None
    return charset

def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    logo_path = os.path.join(repo_root, 'assets', 'DreanNAVE64.png')
    charset_path = os.path.join(repo_root, 'src', 'charset_data.asm')
    out_bin = os.path.join(repo_root, 'bin', 'title_bitmap.bin')

    logo_w, logo_h, logo_pixels = load_png(logo_path)
    charset = parse_charset(charset_path)

    # 320x200 pixel matrix (C64 standard coordinates: X=0..319, Y=0..199)
    # In TATE (90 deg CCW rotation):
    # - Top of vertical screen is high X (Columns 39..27)
    # - Bottom of vertical screen is low X (Columns 0..8)
    # - Left of vertical screen is low Y (Row 0..2)
    # - Right of vertical screen is high Y (Row 22..24)
    pixels = [[0] * 320 for _ in range(200)]

    # 1. Place Drean NAVE 64 logo at top of TATE screen
    # logo_w = 103, logo_h = 191
    # lx = 0..102: lx=102 is "Dream" at top of logo, lx=0 is bottom edge of letters / "64"
    # ly = 0..190: ly=0 is "N" (left side in TATE), ly=190 is "E" / "64" (right side in TATE)
    X_BASE = 216
    Y_OFFSET = 4
    for ly in range(logo_h):
        for lx in range(logo_w):
            if logo_pixels[ly][lx]:
                c64_x = X_BASE + lx
                c64_y = Y_OFFSET + ly
                if 0 <= c64_x < 320 and 0 <= c64_y < 200:
                    pixels[c64_y][c64_x] = 1

    # Helper to draw character glyph from charset at Column C (0..39), Row R (0..24)
    def draw_char(col_c, row_r, ch):
        glyph = charset.get(ch, [0]*8)
        for s in range(8):
            y = row_r * 8 + s
            b = glyph[s]
            for px in range(8):
                if b & (1 << (7 - px)):
                    x = col_c * 8 + px
                    if 0 <= x < 320 and 0 <= y < 200:
                        pixels[y][x] = 1

    def str_to_codes(s):
        codes = []
        for c in s:
            if c == ' ':
                codes.append(32)
            elif '0' <= c <= '9' or 'A' <= c <= 'Z':
                codes.append(ord(c))
            elif 'a' <= c <= 'z':
                codes.append(ord(c.upper()))
            else:
                codes.append(ord(c))
        return codes

    def draw_string(col_c, start_row, char_codes):
        for i, ch in enumerate(char_codes):
            draw_char(col_c, start_row + i, ch)

    # 2. "HIGH SCORE" at Column 25, Rows 7..16 (10 chars, centered: (25-10)//2 = 7)
    draw_string(25, 7, str_to_codes('HIGH SCORE'))

    # 3. Default "000" at Column 23, Rows 11..13 (3 chars, centered: (25-3)//2 = 11)
    # Note: 6502 runtime will stamp actual g_high_score into Column 23 upon entering title!
    draw_string(23, 11, str_to_codes('000'))

    # 4. "(C)2012 VIDEOGAMO INC" at Column 17, Rows 3..21 (19 chars: [102] + 18 chars, centered: (25-19)//2 = 3)
    c_line = [102] + str_to_codes('2012 VIDEOGAMO INC')
    draw_string(17, 3, c_line)

    # 5. "(D)2026 DREAN64" at Column 15, Rows 6..18 (13 chars: [103] + 12 chars, centered: (25-13)//2 = 6)
    d_line = [103] + str_to_codes('2026 DREAN64')
    draw_string(15, 6, d_line)

    # 6. "PRESS FIRE TO START" at Column 8, Rows 3..21 (19 chars, centered: (25-19)//2 = 3)
    draw_string(8, 3, str_to_codes('PRESS FIRE TO START'))

    # 7. "DREAN64.ITCH.IO" at Column 1, Rows 5..19 (15 chars, centered: (25-15)//2 = 5)
    draw_string(1, 5, str_to_codes('DREAN64.ITCH.IO'))

    # 8. Version label (e.g. "v1.2") in down-right corner using small 3x5 micro font
    version_file = os.path.join(repo_root, 'VERSION')
    version_str = '1.2'
    if os.path.isfile(version_file):
        with open(version_file, 'r') as vf:
            v_val = vf.read().strip()
            if v_val:
                version_str = v_val
    version_label = f'v{version_str}'

    micro_glyphs = {
        'v': [
            [0, 0, 0],
            [1, 0, 1],
            [1, 0, 1],
            [1, 0, 1],
            [0, 1, 0],
        ],
        '0': [
            [1, 1, 1],
            [1, 0, 1],
            [1, 0, 1],
            [1, 0, 1],
            [1, 1, 1],
        ],
        '1': [
            [0, 1, 0],
            [1, 1, 0],
            [0, 1, 0],
            [0, 1, 0],
            [1, 1, 1],
        ],
        '2': [
            [1, 1, 1],
            [0, 0, 1],
            [1, 1, 1],
            [1, 0, 0],
            [1, 1, 1],
        ],
        '3': [
            [1, 1, 1],
            [0, 0, 1],
            [1, 1, 1],
            [0, 0, 1],
            [1, 1, 1],
        ],
        '4': [
            [1, 0, 1],
            [1, 0, 1],
            [1, 1, 1],
            [0, 0, 1],
            [0, 0, 1],
        ],
        '5': [
            [1, 1, 1],
            [1, 0, 0],
            [1, 1, 1],
            [0, 0, 1],
            [1, 1, 1],
        ],
        '6': [
            [1, 1, 1],
            [1, 0, 0],
            [1, 1, 1],
            [1, 0, 1],
            [1, 1, 1],
        ],
        '7': [
            [1, 1, 1],
            [0, 0, 1],
            [0, 0, 1],
            [0, 1, 0],
            [0, 1, 0],
        ],
        '8': [
            [1, 1, 1],
            [1, 0, 1],
            [1, 1, 1],
            [1, 0, 1],
            [1, 1, 1],
        ],
        '9': [
            [1, 1, 1],
            [1, 0, 1],
            [1, 1, 1],
            [0, 0, 1],
            [1, 1, 1],
        ],
        '.': [
            [0],
            [0],
            [0],
            [0],
            [1],
        ],
    }

    char_spacing = 1
    total_w = 0
    for idx, ch in enumerate(version_label):
        g = micro_glyphs.get(ch, [[1, 1, 1]] * 5)
        total_w += len(g[0])
        if idx < len(version_label) - 1:
            total_w += char_spacing

    # In TATE view: Width = 200 (X_tate: 0..199), Height = 320 (Y_tate: 0..319)
    # Position in down-right corner:
    # Right margin = 6 pixels, Bottom margin = 8 pixels
    start_tx = 200 - 6 - total_w
    start_ty = 320 - 8 - 5

    curr_tx = start_tx
    for ch in version_label:
        g = micro_glyphs.get(ch, [[1, 1, 1]] * 5)
        gw = len(g[0])
        for row_idx, row in enumerate(g):
            for col_idx, bit in enumerate(row):
                if bit:
                    px_tx = curr_tx + col_idx
                    px_ty = start_ty + row_idx
                    c64_y = px_tx
                    c64_x = 319 - px_ty
                    if 0 <= c64_x < 320 and 0 <= c64_y < 200:
                        pixels[c64_y][c64_x] = 1
        curr_tx += gw + char_spacing

    # Convert 320x200 pixels to C64 Hi-Res Bitmap Format (8000 bytes)
    # Inside each cell: 8 scanlines (s=0..7), Bit 7 = leftmost pixel (x % 8 = 0)
    bitmap = bytearray(8000)
    for r in range(25):
        for c in range(40):
            cell_offset = (r * 40 + c) * 8
            for s in range(8):
                y = r * 8 + s
                byte_val = 0
                for px in range(8):
                    x = c * 8 + px
                    if pixels[y][x]:
                        byte_val |= (1 << (7 - px))
                bitmap[cell_offset + s] = byte_val

    # Write binary to both assets/ and bin/
    assets_bin = os.path.join(repo_root, 'assets', 'title_bitmap.bin')
    os.makedirs(os.path.dirname(assets_bin), exist_ok=True)
    with open(assets_bin, 'wb') as f:
        f.write(bitmap)
    print(f'Generated {assets_bin} ({len(bitmap)} bytes).')

    os.makedirs(os.path.dirname(out_bin), exist_ok=True)
    with open(out_bin, 'wb') as f:
        f.write(bitmap)
    print(f'Generated {out_bin} ({len(bitmap)} bytes).')

    # Also generate a TATE rotated PNG preview (200 wide x 320 high)
    def save_png(filename, w, h, img_rows):
        def chunk(ctype, cdata):
            crc = zlib.crc32(ctype + cdata) & 0xffffffff
            return struct.pack('>I', len(cdata)) + ctype + cdata + struct.pack('>I', crc)

        raw = bytearray()
        for row in img_rows:
            raw.append(0)  # Filter type 0 (None)
            raw.extend(row)
        compressed = zlib.compress(bytes(raw), 9)

        ihdr = struct.pack('>IIBBBBB', w, h, 8, 0, 0, 0, 0)
        png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', compressed) + chunk(b'IEND', b'')
        with open(filename, 'wb') as f:
            f.write(png)

    # In TATE view:
    # Width = 200 (C64 Y: 0..199), Height = 320 (C64 X: 319..0)
    tate_w, tate_h = 200, 320
    tate_rows = []
    for ty in range(tate_h):
        c64_x = 319 - ty
        row = bytearray(tate_w)
        for tx in range(tate_w):
            c64_y = tx
            if pixels[c64_y][c64_x]:
                row[tx] = 255
        tate_rows.append(row)

    preview_path = os.path.join(repo_root, 'bin', 'tate_title_preview.png')
    save_png(preview_path, tate_w, tate_h, tate_rows)
    print(f'Generated preview: {preview_path}')

if __name__ == '__main__':
    main()
