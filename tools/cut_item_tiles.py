#!/usr/bin/env python3
"""Cut the item pictures out of the brown tile (or plain frame) they were drawn on.

The game draws its own tile behind an item (scenes/inventory/ui/item_art.gd). A
picture that was only an empty tile becomes fully transparent: the game then
writes the item's name instead. Running it again changes nothing. The pictures made by
draw_item_icons.py have no tile and are left alone.

    python tools/cut_item_tiles.py [file ...]     (default: every item picture)
"""
import sys
from collections import deque
from pathlib import Path

from PIL import Image

ITEMS = Path(__file__).resolve().parent.parent / "assets/sprites/items"
TILE = (77, 50, 34)
TOLERANCE = 16
MAX_SIDE = 256
OLD_CELL = 64  # the pictures of draw_item_icons.py have 24 pixels per cell


def near(a, b):
    return all(abs(x - y) < TOLERANCE for x, y in zip(a[:3], b[:3]))


def cut(image):
    image = image.convert("RGBA")
    if max(image.size) > 2 * MAX_SIDE:
        image.thumbnail((MAX_SIDE, MAX_SIDE), Image.Resampling.LANCZOS)
    width, height = image.size
    pixels = image.load()
    border = [(x, y) for x in range(width) for y in (0, height - 1)]
    border += [(x, y) for y in range(height) for x in (0, width - 1)]
    backgrounds = [TILE]
    frame = pixels[0, 0]
    if frame[3] > 0 and all(near(pixels[p], frame) for p in border):
        backgrounds.append(frame)

    def is_background(color):
        return color[3] < 200 or any(near(color, b) for b in backgrounds)

    todo, seen = deque(border), set()
    while todo:
        x, y = todo.popleft()
        if (x, y) in seen or not (0 <= x < width and 0 <= y < height):
            continue
        seen.add((x, y))
        if is_background(pixels[x, y]):
            pixels[x, y] = (0, 0, 0, 0)
            todo.extend([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
    return drop_dust(image)


def drop_dust(image):
    """An empty tile leaves a few stray pixels: clear them."""
    drawn = sum(image.getchannel("A").histogram()[41:])
    if drawn < 0.02 * image.width * image.height:
        return Image.new("RGBA", image.size, (0, 0, 0, 0))
    return image


def main():
    files = [Path(a) for a in sys.argv[1:]] or sorted(ITEMS.glob("*.png"))
    changed = 0
    for path in files:
        before = Image.open(path)
        if before.height < 2 * OLD_CELL and before.height % OLD_CELL:
            continue
        after = cut(before)
        if before.size != after.size or before.convert("RGBA").tobytes() != after.tobytes():
            after.save(path)
            changed += 1
    print(f"{changed} of {len(files)} pictures changed")


if __name__ == "__main__":
    main()
