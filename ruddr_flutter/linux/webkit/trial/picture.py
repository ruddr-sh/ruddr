"""Makes a PNG of a screen that Xvfb kept, and says whether it holds the site
of integration_test/linux_pages.dart:

    picture.py <screen.xwd> <picture.png>

It exits 1 when one of the site's three colours isn't there, or no screen was
kept.
"""

import os
import struct
import sys
import zlib

SITE = {'link': (0x0A, 0x7D, 0x3C), 'button': (0xE8, 0xA4, 0x00), 'field': (0xC2, 0x18, 0x5B)}


def main(screen, picture):
    if not os.path.exists(screen):
        print('no picture')
        return 1
    with open(screen, 'rb') as file:
        kept = file.read()
    # XWD's header, as X11/XWDFile.h has it: its own size, then the screen's.
    header = struct.unpack('>25I', kept[:100])
    width, height, stride, colours = header[4], header[5], header[12], header[19]
    start = header[0] + colours * 12

    rows = []
    for y in range(height):
        # Each pixel is kept as blue, green, red and nothing.
        row = kept[start + y * stride:start + y * stride + width * 4]
        rgb = bytearray(width * 3)
        rgb[0::3], rgb[1::3], rgb[2::3] = row[2::4], row[1::4], row[0::4]
        rows.append(bytes(rgb))

    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))

    with open(picture, 'wb') as file:
        file.write(b'\x89PNG\r\n\x1a\n')
        file.write(chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)))
        file.write(chunk(b'IDAT', zlib.compress(b''.join(b'\0' + row for row in rows))))
        file.write(chunk(b'IEND', b''))

    # One pixel in seven is enough for areas this large.
    seen = [row[i:i + 3] for row in rows for i in range(0, len(row), 21)]
    shares = {
        name: 100 * sum(all(abs(a - b) < 6 for a, b in zip(pixel, colour)) for pixel in seen) / len(seen)
        for name, colour in SITE.items()
    }
    lost = [name for name, share in shares.items() if share < 0.1]
    if lost:
        print('lacks its ' + ', '.join(lost))
        return 1
    print('holds it: ' + ', '.join(f'{name} {share:.1f}%' for name, share in shares.items()))
    return 0


if __name__ == '__main__':
    sys.exit(main(*sys.argv[1:]))
