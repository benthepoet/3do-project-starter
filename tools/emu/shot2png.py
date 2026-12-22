"""Convert an oprun screen shot (320x240, big-endian 0RRRRRGGGGGBBBBB) to PNG.

usage: shot2png.py IN.rgb555 OUT.png
"""
import struct
import sys
import zlib

W, H = 320, 240


def chunk(kind, data):
    crc = zlib.crc32(kind + data)
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", crc)


def main():
    src, dst = sys.argv[1:]
    with open(src, "rb") as f:
        raw = f.read()
    if len(raw) != W * H * 2:
        sys.exit(f"{src}: {len(raw)} bytes, expected {W * H * 2}")
    pixels = struct.unpack(f">{W * H}H", raw)
    rows = bytearray()
    for y in range(H):
        rows.append(0)  # PNG filter: none
        for v in pixels[y * W:(y + 1) * W]:
            for shift in (10, 5, 0):
                c = (v >> shift) & 31
                rows.append(c << 3 | c >> 2)
    with open(dst, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(bytes(rows))))
        f.write(chunk(b"IEND", b""))


main()
