#!/usr/bin/env python3
"""Print the colour of a screenshot at given points, in points (not pixels).

    python3 sample_pixels.py <screenshot.png> <scale> x,y [x,y ...]

Standard library only (zlib): reads the 8-bit RGB or RGBA, non-interlaced PNG that
`xcrun simctl io <udid> screenshot` writes. Each point is averaged over a 5 x 5 pixel
square around it, and the median is printed, so a stray anti-aliased pixel does not
decide the value. Used for #1186 to measure the keyboard backdrop, which the code leaves
transparent (README, "How the keyboard backdrop was measured").
"""
import struct
import sys
import zlib


def read_png(path):
    data = open(path, "rb").read()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "not a PNG"
    pos, idat, width = 8, b"", None
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            width, height, depth, colour, _, _, interlace = struct.unpack(">IIBBBBB", body)
            assert depth == 8 and interlace == 0 and colour in (2, 6), "unsupported PNG"
            channels = 3 if colour == 2 else 4
        elif kind == b"IDAT":
            idat += body
        pos += 12 + length
    raw = zlib.decompress(idat)
    stride = width * channels
    rows, prev = [], bytearray(stride)
    i = 0
    for _ in range(height):
        f = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - channels] if x >= channels else 0
            b = prev[x]
            c = prev[x - channels] if x >= channels else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(line))
        prev = line
    return width, height, channels, rows


def main():
    path, scale = sys.argv[1], float(sys.argv[2])
    width, height, channels, rows = read_png(path)
    for spec in sys.argv[3:]:
        px, py = (round(float(v) * scale) for v in spec.split(","))
        samples = []
        for y in range(py - 2, py + 3):
            for x in range(px - 2, px + 3):
                if 0 <= x < width and 0 <= y < height:
                    o = x * channels
                    samples.append(tuple(rows[y][o:o + 3]))
        med = tuple(sorted(s[k] for s in samples)[len(samples) // 2] for k in range(3))
        print(f"{spec}\t#{med[0]:02X}{med[1]:02X}{med[2]:02X}")


if __name__ == "__main__":
    main()
