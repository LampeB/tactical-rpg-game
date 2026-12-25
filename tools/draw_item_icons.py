#!/usr/bin/env python3
"""Draw the inventory pictures of the items as true pixel art.

Each item is a short recipe of vector strokes, 100 units per backpack cell. It is
rasterised large, then every art pixel (24 per cell) takes the palette colour most
present under it: all pixels are square, the same size, and from one palette. The cells
under the drawing must be those of the item's shape: the tool refuses a picture
that leaves them.

The weapons are here, the other items in item_icons_gear.py, the canvas in item_canvas.py.

Usage:
    python tools/draw_item_icons.py            # draw every picture
    python tools/draw_item_icons.py axe bow    # only these
    python tools/draw_item_icons.py --check    # only check them against the shapes

Needs Pillow and numpy.
"""

import argparse
import re
from pathlib import Path

from PIL import Image

from item_canvas import (
    Bands, Canvas, FROSTED_GRIP, GOLD, ICE, INK, IRON, OUTLINE, PIXELS, RUBY, SAPPHIRE, SILVER,
    STEEL, VENOM, WHITE, WOOD, bow, grip, haft, pommel, rgb, straight_blade, stud,
)
from item_icons_gear import GEAR

ROOT = Path(__file__).resolve().parent.parent
ICONS = ROOT / "assets/sprites/items"
ITEMS = ROOT / "data/items"
FOLDERS = ("weapons", "armor", "modifiers", "consumables")


# --- The weapons ---------------------------------------------------------------

def draw_sword(c):
    straight_blade(c, 50, 6, 136, 14)
    grip(c, "M50 146 V176", 14)
    c.shape("M18 132 H82 V146 H18Z", Bands(GOLD, 0, 132, 0, 146), True)
    c.shape("M50 131 L57 139 L50 147 L43 139Z", RUBY[1])
    pommel(c, 50, 184, 10)


def draw_broadsword(c):
    c.shape("M50 4 L70 34 L66 196 H34 L30 34Z", INK)
    c.shape("M50 8 L34 36 L38 196 H50Z", STEEL[0])
    c.shape("M50 8 L66 36 L62 196 H50Z", STEEL[2])
    c.shape("M50 40 L56 48 V196 H46 V48Z", STEEL[1])
    c.shape("M58 40 L66 36 L62 196 H58Z", STEEL[3])
    grip(c, "M50 216 V268", 15)
    c.shape("M10 194 L20 188 L50 198 L80 188 L90 194 L86 212 L62 214 L50 220 L38 214 L14 212Z",
        Bands(GOLD, 0, 190, 0, 216), True)
    c.shape("M50 197 L58 206 L50 215 L42 206Z", RUBY[1])
    c.shape("M50 266 L64 279 L50 293 L36 279Z", Bands(GOLD, 36, 268, 64, 292), True)
    c.shape("M50 274 L55 279 L50 284 L45 279Z", RUBY[0])


def draw_dagger(c):
    with c.moved(50, 50, 45), c.moved(-50, -48):
        straight_blade(c, 50, -8, 58, 11)
        grip(c, "M50 66 V92", 13)
        c.shape("M28 56 H72 V67 H28Z", Bands(GOLD, 0, 56, 0, 67), True)
        pommel(c, 50, 99, 8)


def draw_hooked_dagger(c):
    """Held blade down: the blade sweeps from the guard into the lower right cell."""
    outer = "C126 296 62 290 40 240 C27 210 26 160 28 112Z"
    c.shape("M28 112 H68 C66 170 80 222 188 264 " + outer, Bands(STEEL[1:], 40, 236, 90, 190), True)
    c.shape("M28 112 H40 C38 164 40 206 54 234 C78 276 130 282 188 264 " + outer, STEEL[0])
    c.line("M56 124 C56 176 72 220 122 250", STEEL[3], 4.2)
    grip(c, "M49 30 V96", 18)
    c.shape("M16 94 H82 V110 H16Z", Bands(GOLD, 0, 94, 0, 110), True)
    pommel(c, 49, 20, 13)
    c.disc(49, 20, 4, RUBY[1], False)


def draw_snake_fang(c):
    with c.moved(50, 50, 45), c.moved(-50, -48):
        c.shape("M66 -12 C70 22 68 44 62 60 H36 C34 34 44 8 66 -12Z", Bands(VENOM[:3], 38, 20, 68, 30), True)
        c.shape("M66 -12 C52 10 46 34 46 60 H36 C34 34 44 8 66 -12Z", VENOM[0])
        grip(c, "M50 66 V92", 13, (VENOM[2], VENOM[3], INK))
        c.shape("M26 52 L38 60 H62 L74 52 L70 68 H30Z", Bands(GOLD, 0, 54, 0, 68), True)
        pommel(c, 50, 99, 8)


def draw_mace(c):
    with c.moved(97, 103, 45), c.moved(-100, -92):
        haft(c, "M100 90 V204", 19)
        for turn in range(0, 360, 45):
            with c.moved(100, 50, turn):
                c.shape("M-15 -42 L0 -72 L15 -42Z", STEEL[1] if turn in (0, 270, 315, 225) else STEEL[2], True)
        c.disc(100, 50, 48, Bands(STEEL, 66, 16, 134, 88))
        c.shape("M76 22 H94 V31 H85 V44 H76Z", WHITE)
        c.shape("M82 96 H118 V112 H82Z", Bands(GOLD, 82, 0, 118, 0), True)
        grip(c, "M100 136 V194", 22)
        c.shape("M84 192 H116 V206 L108 214 H92 L84 206Z", Bands(GOLD, 84, 0, 116, 0), True)


def draw_axe(c):
    haft(c, "M70 12 C72 90 60 180 38 288", 16)
    c.shape("M72 30 C105.2 32 119 22 126.8 5 C175.8 25 175.8 70 126.8 91 C117 74 103.3 64 72 64Z",
        Bands(STEEL[1:], 0, 10, 0, 92), True)
    c.shape("M126.8 5 C175.8 25 175.8 70 126.8 91 C154.2 67 154.2 29 126.8 5Z", STEEL[0])
    c.line("M76 37 C107.2 38 117 32 126.8 20", STEEL[0], OUTLINE)
    c.shape("M64 28 L40 36 L34 48 L42 58 L64 68Z", Bands(STEEL[1:3], 0, 30, 0, 66), True)
    c.shape("M57 20 H80 V74 H57Z", Bands(IRON, 57, 0, 80, 0), True)
    stud(c, 64, 32)
    stud(c, 64, 54)
    grip(c, "M56 200 C52 225 48 245 43 268", 18)
    c.shape("M58 5 H80 V16 H58Z", GOLD[1])
    c.shape("M28 272 L50 277 L47 294 L25 289Z", Bands(GOLD, 26, 0, 50, 0), True)


def draw_bow(c):
    bow(c)


def draw_frostbow(c):
    with c.moved(48, 160, -24, squeeze=0.75), c.moved(-50, -150):
        bow(c, ICE[1:], FROSTED_GRIP, SILVER)


def draw_staff(c):
    haft(c, "M50 84 C54 170 46 280 50 388", 16)
    for side in (1, -1):
        horn = f"M50 104 C{50 + side * 10} 92 {50 + side * 34} 78 {50 + side * 30} 46 " \
            f"C{50 + side * 28} 30 {50 + side * 24} 22 {50 + side * 18} 14"
        c.line(horn, INK, 14)
        c.line(horn, WOOD[1] if side > 0 else WOOD[0], 8)
    c.shape("M50 12 L64 40 L50 78 L36 40Z", INK)
    c.shape("M50 14 L38 40 L50 74Z", SAPPHIRE[1])
    c.shape("M50 14 L62 40 L50 74Z", SAPPHIRE[2])
    c.shape("M50 14 L38 40 L50 44Z", SAPPHIRE[0])
    c.shape("M38 98 H62 V112 H38Z", Bands(GOLD, 38, 0, 62, 0), True)
    grip(c, "M51 190 C50 215 49 235 48 256", 19)
    c.shape("M38 160 H64 V170 H38Z", GOLD[1])
    c.shape("M36 270 H61 V280 H36Z", GOLD[1])
    c.shape("M38 376 H62 L50 399Z", Bands(IRON, 38, 0, 62, 0), True)


def draw_long_staff(c):
    haft(c, "M50 60 V384", 17)
    c.disc(50, 38, 30, Bands((RUBY[0], RUBY[1], RUBY[1], RUBY[2]), 28, 16, 72, 60))
    c.shape("M36 20 H48 V26 H42 V34 H36Z", WHITE)
    c.shape("M18 44 L30 62 H70 L82 44 L78 76 L64 90 H36 L22 76Z", Bands(IRON, 20, 0, 80, 0), True)
    stud(c, 46, 72)
    c.shape("M36 112 H64 V122 H36Z", IRON[0], True)
    grip(c, "M50 176 V268", 20)
    c.shape("M36 318 H64 V328 H36Z", IRON[0], True)
    c.shape("M37 370 H63 V384 L50 398 L37 384Z", Bands(IRON, 37, 0, 63, 0), True)


def draw_shield(c):
    c.shape("M28 12 L100 4 L172 12 V160 L100 196 L28 160Z", Bands(STEEL, 30, 0, 170, 0), True)
    c.shape("M46 28 L100 22 L154 28 V150 L100 176 L46 150Z", SAPPHIRE[2], True, 3)
    c.shape("M100 22 L154 28 V150 L100 176Z", IRON[2])
    c.shape("M91 23 H109 V74 H153 V92 H109 V170 L100 176 L91 170 V92 H47 V74 H91Z", Bands(GOLD, 0, 20, 0, 190))
    c.disc(100, 83, 20, Bands(GOLD, 84, 68, 116, 98))
    c.disc(100, 83, 9, RUBY[1])
    for x in (33, 159):
        for y in (26, 84, 144):
            stud(c, x, y)


# Picture file (without .png) -> drawing. The picture has the name of the item family.
PICTURES = {
    "sword": draw_sword,
    "sword_lshaped": draw_broadsword,
    "dagger": draw_dagger,
    "dagger_lshaped": draw_hooked_dagger,
    "dagger_snake_fang": draw_snake_fang,
    "mace": draw_mace,
    "axe": draw_axe,
    "bow": draw_bow,
    "bow_frostbow": draw_frostbow,
    "staff": draw_staff,
    "staff_long": draw_long_staff,
    "shield": draw_shield,
    **GEAR,
}


def cells_of(family):
    """The cells of the shape that the items of this family use."""
    names = [f"{folder}/{family}{end}.tres" for folder in FOLDERS
        for end in ("_common", "_uncommon", "", "_t1")]
    item = next((ITEMS / name for name in names if (ITEMS / name).exists()), None)
    if item is None:
        raise SystemExit(f"{family}: no item file")
    shape = re.search(r'path="res://(data/shapes/\w+\.tres)"', item.read_text(encoding="utf-8")).group(1)
    line = re.search(r"^cells = (.*)$", (ROOT / shape).read_text(encoding="utf-8"), re.M).group(1)
    return {(int(x), int(y)) for x, y in re.findall(r"Vector2i\((\d+), (\d+)\)", line)}


def draw(family):
    cells = cells_of(family)
    columns, rows = max(x for x, _ in cells) + 1, max(y for _, y in cells) + 1
    canvas = Canvas(columns, rows)
    PICTURES[family](canvas)
    art = canvas.to_pixel_art()
    for x in range(columns):
        for y in range(rows):
            cell = art[y * PIXELS:(y + 1) * PIXELS, x * PIXELS:(x + 1) * PIXELS]
            if (x, y) not in cells and cell[..., 3].any():
                raise SystemExit(f"{family}: the picture leaves its shape in cell {x}, {y}")
            if (x, y) in cells and not cell[..., 3].any():
                raise SystemExit(f"{family}: nothing drawn in cell {x}, {y}")
    if len(cells) < columns * rows:
        # The game trims a picture to what is drawn, then centres it. Nearly invisible
        # corners keep the whole frame, so that the drawing stays on its cells.
        for corner in ((0, 0), (-1, -1)):
            if art[corner][3] == 0:
                art[corner] = (*rgb(INK), 1)
    return Image.fromarray(art)


def main():
    parser = argparse.ArgumentParser(description="Draw the inventory pictures of the items.")
    parser.add_argument("names", nargs="*", metavar="item", help=", ".join(PICTURES))
    parser.add_argument("--check", action="store_true", help="only check the drawings against the shapes")
    options = parser.parse_args()
    if unknown := set(options.names) - set(PICTURES):
        parser.error(f"unknown item: {', '.join(sorted(unknown))}")
    for name in options.names or PICTURES:
        picture = draw(name)
        if not options.check:
            picture.save(ICONS / f"{name}.png")
        print(f"{name}: {picture.width}x{picture.height}")


if __name__ == "__main__":
    main()
