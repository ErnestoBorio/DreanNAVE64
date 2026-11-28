#!/usr/bin/env python3
"""
generate_default_highscores.py
Generates a default C64 PRG file for the "HIGHSCORES" file placed onto D64 disk images.
The file format expected by hiscore_load / hiscore_save:
  - 2 bytes load address (little-endian): matches the address of top10_scores_lo in the assembled PRG
  - 10 bytes: top10_scores_lo (low bytes of the 10 scores)
  - 10 bytes: top10_scores_hi (high bytes of the 10 scores)
  - 30 bytes: top10_initials (10x 3-letter strings)
Total length: 52 bytes.
"""

import sys

def main():
    if len(sys.argv) < 3:
        print("Usage: generate_default_highscores.py <labels_file> <output_file>")
        sys.exit(1)

    labels_file = sys.argv[1]
    output_file = sys.argv[2]

    # Find address of top10_scores_lo in VICE labels file (.lbl)
    load_addr = None
    with open(labels_file, "r") as f:
        for line in f:
            line = line.strip()
            # Example label format: al C:77d5 .top10_scores_lo
            parts = line.split()
            if len(parts) >= 3 and parts[2] == ".top10_scores_lo":
                addr_hex = parts[1].split(":")[-1]
                load_addr = int(addr_hex, 16)
                break

    if load_addr is None:
        print(f"Error: .top10_scores_lo not found in {labels_file}")
        sys.exit(1)

    # Factory baseline top 10 scores and initials
    scores_lo = bytes([12, 11, 10, 7, 6, 5, 4, 3, 2, 1])
    scores_hi = bytes([0] * 10)
    initials = b"NAVHRSMXBCBMSIDC64ASSDRNSEXETC"

    header = bytes([load_addr & 0xFF, (load_addr >> 8) & 0xFF])
    payload = header + scores_lo + scores_hi + initials

    with open(output_file, "wb") as f:
        f.write(payload)

    print(f"Generated default highscores PRG: {output_file} (Load address: ${load_addr:04X}, Size: {len(payload)} bytes)")

if __name__ == "__main__":
    main()
