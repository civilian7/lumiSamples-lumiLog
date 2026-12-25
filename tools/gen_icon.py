"""Draws src/lumiLog.ico: three lines of a log, each with its level's dot, each size on its own pixels.

python tools/gen_icon.py
"""
import struct
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageDraw

SLATE = (38, 50, 66, 255)
WHITE = (255, 255, 255, 255)
# the levels' colours, as the list shows them: info, warning, error
DOTS = ((76, 175, 110, 255), (240, 170, 50, 255), (232, 78, 70, 255))
# each line's length, as a part of the room for it
LENGTHS = (1.0, 0.62, 0.84)
SIZES = (16, 20, 24, 32, 40, 48, 64, 128, 256)
FINE = 8


def draw(size):
    image = Image.new('RGBA', (size * FINE, size * FINE), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    small = size < 32

    def box(left, top, right, bottom, color, radius=0.0):
        """in whole pixels; the radius too, but it may be a part of one"""
        pen.rounded_rectangle((left * FINE, top * FINE, right * FINE - 1, bottom * FINE - 1), radius * FINE, color)

    edge = 0 if small else round(0.06 * size)
    box(edge, edge, size - edge, size - edge, SLATE, 0.19 * size)

    # three rows in the middle: heights and gaps are whole pixels
    height = max(2, round(size * 0.125))
    gap = max(1, round(size * 0.095))
    top = (size - 3 * height - 2 * gap) // 2
    left = edge + max(2, round(size * 0.16))
    right = size - left
    dot = height
    space = max(1, round(size * 0.07))
    for row in range(3):
        y = top + row * (height + gap)
        box(left, y, left + dot, y + height, DOTS[row], height / 2)
        start = left + dot + space
        end = start + max(2, round((right - start) * LENGTHS[row]))
        box(start, y, end, y + height, WHITE, 0 if small else height * 0.3)
    return image.resize((size, size), Image.BOX)


def main():
    pictures = []
    for size in SIZES:
        data = BytesIO()
        draw(size).save(data, 'PNG')
        pictures.append(data.getvalue())
    offset = 6 + 16 * len(SIZES)
    head = struct.pack('<HHH', 0, 1, len(SIZES))
    for size, picture in zip(SIZES, pictures):
        head += struct.pack('<BBBBHHII', size % 256, size % 256, 0, 0, 1, 32, len(picture), offset)
        offset += len(picture)
    target = Path(__file__).resolve().parent.parent / 'src' / 'lumiLog.ico'
    target.write_bytes(head + b''.join(pictures))
    print(target, len(pictures), 'sizes')
    draw(256).save(Path(__file__).resolve().parent.parent / 'out' / 'scratch' / 'icon256.png')
    sheet = Image.new('RGBA', (16 + 24 + 32 + 48 + 50, 56), (240, 240, 240, 255))
    x = 8
    for size in (16, 24, 32, 48):
        sheet.paste(draw(size), (x, 4), draw(size))
        x += size + 8
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(
        Path(__file__).resolve().parent.parent / 'out' / 'scratch' / 'icon-small.png')


if __name__ == '__main__':
    main()
