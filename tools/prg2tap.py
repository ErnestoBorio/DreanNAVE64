#!/usr/bin/env python3
"""
prg2tap.py - Commodore 64 PRG to Standard KERNAL TAP Converter
Target: Commodore 64 (50 Hz PAL)
Format: C64-TAPE-RAW Version 1

Converts a C64 PRG file into a raw .tap cassette tape image using standard
Commodore KERNAL tape encoding (two-pass redundant blocks, parity bits, and
checksums).
"""

import sys
import os

# Standard PAL C64 pulse lengths (in units of 8 CPU cycles)
# PAL CPU clock = 985,248 Hz (1 unit ≈ 8.12 µs)
PULSE_SHORT  = 0x30  # ~384 cycles / 8 = 48 ($30)
PULSE_MEDIUM = 0x42  # ~536 cycles / 8 = 67 ($42)
PULSE_LONG   = 0x56  # ~688 cycles / 8 = 86 ($56)


def encode_byte(b: int) -> list:
    """
    Encodes a single byte according to standard C64 KERNAL pulse-width modulation:
    1. Byte Marker: Long pulse followed by Medium pulse (L, M)
    2. 8 Data Bits (LSB to MSB):
       - Bit 0: Short then Medium (S, M)
       - Bit 1: Medium then Short (M, S)
    3. 1 Parity Bit (Odd parity):
       - Starts at 1, XORed with each bit. Parity bit itself encoded as a bit.
    """
    pulses = [PULSE_LONG, PULSE_MEDIUM]
    parity = 1
    for bit_idx in range(8):
        bit = (b >> bit_idx) & 1
        parity ^= bit
        if bit == 0:
            pulses.extend([PULSE_SHORT, PULSE_MEDIUM])
        else:
            pulses.extend([PULSE_MEDIUM, PULSE_SHORT])

    # Parity bit
    if parity == 0:
        pulses.extend([PULSE_SHORT, PULSE_MEDIUM])
    else:
        pulses.extend([PULSE_MEDIUM, PULSE_SHORT])

    return pulses


def encode_stream(data: bytes, pass_num: int, leader_count: int) -> list:
    """
    Encodes a block pass (Pass 1 or Pass 2):
    - Leader tone: leader_count SHORT pulses
    - Sync countdown: $89..$81 (Pass 1) or $09..$01 (Pass 2)
    - Data bytes
    - Check byte (XOR sum of data bytes)
    - End of Data marker: Long pulse followed by Short pulse (L, S)
    """
    pulses = [PULSE_SHORT] * leader_count

    # Sync countdown (9 bytes)
    if pass_num == 1:
        sync_seq = [0x89 - i for i in range(9)]
    else:
        sync_seq = [0x09 - i for i in range(9)]

    for sync_byte in sync_seq:
        pulses.extend(encode_byte(sync_byte))

    chk = 0
    for b in data:
        pulses.extend(encode_byte(b))
        chk ^= b

    # Check byte
    pulses.extend(encode_byte(chk))

    # End of stream trailer: Long pulse followed by Short pulse
    pulses.extend([PULSE_LONG, PULSE_SHORT])
    return pulses


def prg_to_tap(prg_bytes: bytes, title: str = "DREAN NAVE 64") -> bytes:
    if len(prg_bytes) < 3:
        raise ValueError("PRG file too short (must have at least 2-byte header + data)")

    start_addr = prg_bytes[0] | (prg_bytes[1] << 8)
    payload = prg_bytes[2:]
    end_addr = start_addr + len(payload)

    # 192-byte standard KERNAL header block
    # Byte 0: 0x01 (Relocatable PRG / standard)
    # Bytes 1-2: Start Address (little-endian)
    # Bytes 3-4: End Address + 1 (little-endian)
    # Bytes 5-20: 16-character filename (ASCII/PETSCII), padded with spaces ($20)
    # Bytes 21-191: Padded with spaces ($20)
    hdr = bytearray(192)
    hdr[0] = 0x01
    hdr[1] = start_addr & 0xFF
    hdr[2] = (start_addr >> 8) & 0xFF
    hdr[3] = end_addr & 0xFF
    hdr[4] = (end_addr >> 8) & 0xFF

    title_bytes = title.upper().encode("ascii", errors="replace")[:16].ljust(16, b" ")
    hdr[5:21] = title_bytes
    for i in range(21, 192):
        hdr[i] = 0x20

    pulses = []

    # 1. Header Block (Pass 1 & Pass 2)
    # Pass 1 leader: 10000 pulses (~1.2s tone)
    # Pass 2 leader: 1500 pulses
    pulses.extend(encode_stream(hdr, pass_num=1, leader_count=10000))
    pulses.extend(encode_stream(hdr, pass_num=2, leader_count=1500))

    # Gap between Header and Data: 2000 short pulses
    pulses.extend([PULSE_SHORT] * 2000)

    # 2. Data Block (Pass 1 & Pass 2)
    # Pass 1 leader: 2000 pulses
    # Pass 2 leader: 1500 pulses
    pulses.extend(encode_stream(payload, pass_num=1, leader_count=2000))
    pulses.extend(encode_stream(payload, pass_num=2, leader_count=1500))

    # Trailing pulses at end of tape
    pulses.extend([PULSE_SHORT] * 1000)

    # Build TAP v1 container:
    # 0x00-0x0B: "C64-TAPE-RAW" (12 bytes)
    # 0x0C: 0x01 (version 1)
    # 0x0D-0x0F: 0x00, 0x00, 0x00
    # 0x10-0x13: Data size (little-endian 32-bit uint)
    pulse_bytes = bytearray(pulses)
    size = len(pulse_bytes)

    tap_header = bytearray(b"C64-TAPE-RAW\x01\x00\x00\x00")
    tap_header.extend([
        size & 0xFF,
        (size >> 8) & 0xFF,
        (size >> 16) & 0xFF,
        (size >> 24) & 0xFF
    ])

    return bytes(tap_header + pulse_bytes)


def main():
    if len(sys.argv) < 3:
        print(f"Usage: {sys.argv[0]} <input.prg> <output.tap> [header_title]")
        sys.exit(1)

    in_path = sys.argv[1]
    out_path = sys.argv[2]
    title = sys.argv[3] if len(sys.argv) > 3 else "DREAN NAVE 64"

    if not os.path.exists(in_path):
        print(f"Error: Input PRG '{in_path}' does not exist.")
        sys.exit(1)

    with open(in_path, "rb") as f:
        prg_data = f.read()

    print(f"==> Converting '{in_path}' ({len(prg_data)} bytes) to TAP '{out_path}' (Title: '{title}')...")
    tap_data = prg_to_tap(prg_data, title)

    with open(out_path, "wb") as f:
        f.write(tap_data)

    print(f"==> Successfully generated TAP image: '{out_path}' ({len(tap_data)} bytes)")


if __name__ == "__main__":
    main()

