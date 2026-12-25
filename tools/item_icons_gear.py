"""The pictures of the armour, gems, potion and forge tools that the alpha gives.

Same rules as the weapons: see draw_item_icons.py, which draws them.
"""

from math import cos, hypot, radians, sin

from item_canvas import (
    Bands, GOLD, INK, LEATHER, PIXELS, RUBY, SAPPHIRE, SCALE, STEEL, STRING, UNITS, WHITE, stud,
)

# five tones, light to dark
FIRE = ("#fff0a0", "#ffb03c", "#f26a24", "#c0341f", "#7a1c22")
FROST = ("#ffffff", "#c9f4ff", "#7fd0f4", "#3f8ed2", "#28559c")
BOLT = ("#fff9c4", "#ffe04a", "#f0ac22", "#b8701c", "#74421c")
TOXIC = ("#eaffa0", "#a6e04a", "#5fb03a", "#357a3a", "#1f4a34")
RED = ("#ffc0b0", "#ff6a5c", "#dc2f3f", "#9a1c3a", "#5a1230")
WIND = ("#e8fff2", "#9cf0cc", "#46cda4", "#218c84", "#175a62")
VIOLET = ("#f6dcff", "#cf94f6", "#9a56dc", "#6532a6", "#3c2070")
CLEAR = ("#ffffff", "#e2eaf4", "#b4c4d8", "#8090b0", "#525f86")
CRIMSON = ("#ff9a8a", "#e0384a", "#a01838", "#661032", "#360a22")
BLOOD = ("#ff8f7a", "#c8203a", "#861434", "#4e0e2a", "#2e0a1e")
WATER = ("#e0fbff", "#8ce0f0", "#40a8d0", "#24709e", "#1c4670")
GUMMY = ("#ffe0ee", "#ff9cc4", "#f2609c", "#c03878", "#7c2258")
CLOTH = ("#a9a2e6", "#6f68b8", "#4a4590", "#2f2b64")
HIDE = ("#d59a60", "#a4683f", "#74452f", "#4a2a26")
STRAP = ("#7a4a34", "#54302a", "#38201f")
MAIL = ("#dbe4ea", "#9daebd", "#66778d", "#3f4b63")
GLASS = ("#ffffff", "#c4dcea", "#7fa3bd")
CORK = ("#d9a066", "#a06a3c", "#6d4428")
STONE = ("#c9ccd2", "#979ba8", "#6b6e80", "#474a5e")


def poly(points):
    return "M" + " L".join(f"{x} {y}" for x, y in points) + "Z"


def cut(c, points, ramp, table=0.55, at=None):
    """A cut gem: one facet per side, lit from the upper left, around a flat table."""
    n = len(points)
    cx, cy = at or (sum(p[0] for p in points) / n, sum(p[1] for p in points) / n)
    inner = [(cx + (x - cx) * table, cy + (y - cy) * table) for x, y in points]
    c.shape(poly(points), ramp[2], True)
    for i in range(n):
        a, b, p, q = points[i], points[(i + 1) % n], inner[(i + 1) % n], inner[i]
        mx, my = (a[0] + b[0]) / 2 - cx, (a[1] + b[1]) / 2 - cy
        light = (mx * -0.6 + my * -0.8) / hypot(mx, my)
        tone = 1 if light > 0.55 else 2 if light > -0.1 else 3 if light > -0.75 else 4
        c.shape(poly([a, b, p, q]), ramp[tone])
    c.shape(poly(inner), Bands((ramp[1], ramp[2]), min(x for x, _ in inner), min(y for _, y in inner),
        max(x for x, _ in inner), max(y for _, y in inner)))


def around(cx, cy, r, n, start=0.0, ry=None):
    angles = [radians(start + 360 * i / n) for i in range(n)]
    return [(cx + r * cos(a), cy + (ry or r) * sin(a)) for a in angles]


def glint(c, x, y, colour=WHITE):
    c.shape(f"M{x} {y} H{x + 12.5} V{y + 4.2} H{x + 4.2} V{y + 12.5} H{x}Z", colour)


# --- The gems -------------------------------------------------------------------
def draw_fire_gem(c):
    c.shape("M54 6 C58 26 84 38 84 62 C84 82 70 94 50 94 C30 94 16 82 16 62 C16 48 24 42 28 28 C34 34 36 38 38 42 C46 34 54 24 54 6Z", FIRE[3], True)
    c.shape("M53 18 C56 34 76 44 76 62 C76 78 66 87 50 87 C34 87 23 78 23 62 C23 54 27 48 30 42 C34 48 36 50 40 53 C48 44 53 34 53 18Z", FIRE[2])
    c.shape("M52 44 C56 54 66 58 66 69 C66 80 59 85 50 85 C40 85 33 79 33 69 C33 63 37 60 40 60 C46 60 50 54 52 44Z", FIRE[1])
    c.shape("M50 62 L58 73 L50 83 L42 73Z", FIRE[0])


def draw_ice_gem(c):
    def spike(points, ridge):
        c.shape(poly(points), FROST[2], True)
        top, l, bl, br, r = points[0], points[1], points[2], points[3], points[4]
        c.shape(poly([top, l, bl, (ridge, bl[1]), (ridge, l[1] + 6)]), FROST[1])
        c.shape(poly([top, (ridge, l[1] + 6), (ridge, br[1]), br, r]), FROST[3])
    with c.moved(24, 92, -24), c.moved(-24, -92):
        spike([(28, 40), (18, 54), (18, 90), (40, 90), (40, 54)], 29)
    with c.moved(76, 92, 24), c.moved(-76, -92):
        spike([(72, 34), (60, 50), (60, 90), (82, 90), (82, 50)], 71)
    spike([(50, 6), (32, 28), (32, 92), (68, 92), (68, 28)], 50)
    c.shape("M37 32 H43 V62 H37Z", FROST[0])


def draw_thunder_gem(c):
    cut(c, [(50, 5), (90, 28), (90, 72), (50, 95), (10, 72), (10, 28)], BOLT, 0.72)
    c.shape("M58 18 L30 54 H46 L38 84 L70 44 H54Z", BOLT[4])
    c.shape("M57 23 L36 51 H51 L45 73 L63 47 H48Z", WHITE)


def draw_poison_gem(c):
    c.shape("M50 8 C76 8 90 26 90 48 C90 60 86 66 82 70 V82 C82 90 70 90 70 82 V78 C66 80 62 81 60 81 V90 C60 98 46 98 46 90 V81 "
        "C40 80 36 78 32 76 C32 84 20 84 20 76 V70 C14 64 10 58 10 48 C10 26 24 8 50 8Z", TOXIC[3], True)
    c.disc(50, 44, 33, Bands(TOXIC[1:4], 26, 20, 76, 70), False)
    c.disc(34, 50, 7, TOXIC[4], False)
    c.disc(60, 34, 8, TOXIC[0], False)
    c.disc(62, 58, 6, TOXIC[4], False)
    c.disc(40, 24, 4.5, TOXIC[0], False)


def draw_power_gem(c):
    cut(c, [(30, 8), (70, 8), (92, 30), (92, 70), (70, 92), (30, 92), (8, 70), (8, 30)], RED, 0.66)
    c.shape("M50 26 L74 50 V62 L50 38 L26 62 V50Z", RED[0])
    c.shape("M50 48 L70 68 V78 L50 58 L30 78 V68Z", RED[0])


def draw_swift_gem(c):
    with c.moved(56, 44, 45), c.moved(-50, -50):
        cut(c, [(50, 2), (72, 36), (68, 66), (50, 96), (32, 66), (28, 36)], WIND, 0.5)
    for x, y, l in ((8, 40, 18), (8, 70, 18), (42, 74, 18)):
        c.line(f"M{x} {y + l} L{x + l} {y}", INK, 11)
        c.line(f"M{x} {y + l} L{x + l} {y}", WIND[1], 5.4)
    glint(c, 56, 30)


def draw_mystic_gem(c):
    cut(c, around(50, 50, 45, 6, 0, 46), VIOLET, 0.8)
    c.shape("M50 16 L57 42 L82 50 L57 58 L50 84 L43 58 L18 50 L43 42Z", VIOLET[3])
    c.shape("M50 24 L55 45 L74 50 L55 55 L50 76 L45 55 L26 50 L45 45Z", VIOLET[0])


def draw_precision_gem(c):
    top = [(26, 14), (74, 14), (96, 40), (50, 94), (4, 40)]
    c.shape(poly(top), CLEAR[2], True)
    c.shape("M26 14 L4 40 H30Z", CLEAR[1])
    c.shape("M26 14 L50 14 L30 40Z", CLEAR[0])
    c.shape("M50 14 L70 40 H30Z", CLEAR[1])
    c.shape("M50 14 H74 L70 40Z", CLEAR[2])
    c.shape("M74 14 L96 40 H70Z", CLEAR[3])
    c.shape("M4 40 H30 L50 94Z", CLEAR[1])
    c.shape("M30 40 H70 L50 94Z", CLEAR[2])
    c.shape("M70 40 H96 L50 94Z", CLEAR[4])
    for turn in range(0, 360, 90):
        with c.moved(50, 46, turn):
            c.shape("M-6 -31 H6 V-7 H-6Z", INK)
            c.shape("M-2.1 -27 H2.1 V-10 H-2.1Z", RUBY[1])
    c.disc(50, 46, 21, INK, False)
    c.disc(50, 46, 17, RUBY[1], False)
    c.disc(50, 46, 12.5, CLEAR[1], False)
    c.shape("M46 42 H54 V50 H46Z", RUBY[1])


def draw_devastation_gem(c):
    star = []
    for i, r in enumerate((47, 25, 42, 24) * 4):
        a = radians(-90 + i * 22.5)
        star.append((50 + r * cos(a), 50 + r * sin(a)))
    c.shape(poly(star), CRIMSON[2], True)
    for i in range(0, 16, 2):
        c.shape(poly([star[i], star[(i + 1) % 16], (50, 50)]), CRIMSON[1] if i in (0, 10, 12, 14) else CRIMSON[3])
        c.shape(poly([star[i], star[i - 1], (50, 50)]), CRIMSON[1] if i in (12, 14) else CRIMSON[2])
    c.disc(50, 50, 17, CRIMSON[4], False)
    c.disc(50, 50, 11, FIRE[1], False)
    c.disc(50, 50, 6, FIRE[0], False)


def draw_vampiric_gem(c):
    for s in (1, -1):
        with c.moved(50, squeeze=s):
            c.shape("M8 40 C22 34 32 20 46 12 C44 26 48 40 44 58 L36 50 L30 64 L20 56 L8 70Z", Bands((VIOLET[3], VIOLET[4]), 0, 12, 0, 62), True)
    c.shape("M50 12 C56 32 76 46 76 66 C76 84 64 94 50 94 C36 94 24 84 24 66 C24 46 44 32 50 12Z", BLOOD[2], True)
    c.shape("M50 22 C54 40 68 50 68 66 C68 78 60 86 50 86 C40 86 32 78 32 66 C32 50 46 40 50 22Z", BLOOD[1])
    c.shape("M50 34 V84 C42 84 36 76 36 66 C36 54 46 46 50 34Z", RED[1])
    glint(c, 38, 60)


def draw_ripple_gem(c):
    for r, tone in ((44, 3), (35, 1), (28, 3), (20, 2), (13, 0)):
        c.disc(50, 50, r, WATER[tone], r == 44)
    c.disc(50, 50, 6, WATER[3], False)
    glint(c, 24, 24)


def draw_megummy_gem(c):
    light, mid, dark = GUMMY[1], GUMMY[2], GUMMY[3]
    for x in (28, 72):
        c.disc(x, 18, 11, mid)
        c.disc(x, 18, 5, dark, False)
    c.disc(30, 84, 13, dark)
    c.disc(70, 84, 13, dark)
    c.shape("M24 58 C24 46 76 46 76 58 C84 90 66 94 50 94 C34 94 16 90 24 58Z", mid, True)
    c.disc(50, 34, 27, Bands((light, mid), 34, 20, 66, 56))
    c.disc(22, 60, 11, light)
    c.disc(78, 60, 11, dark)
    c.disc(50, 72, 15, light, False)
    c.disc(50, 42, 9, GUMMY[0], False)
    for x in (36, 58):
        c.shape(f"M{x} 27 H{x + 7} V35 H{x}Z", INK)
    c.shape("M46 37 H54 V42 H46Z", INK)


# --- The potion and the tools of the forge --------------------------------------
def draw_potion(c):
    c.shape("M36 24 H64 V38 C80 44 90 54 90 68 C90 86 74 95 50 95 C26 95 10 86 10 68 C10 54 20 44 36 38Z", GLASS[2], True)
    c.shape("M40 26 H60 V42 C76 46 84 56 84 68 C84 82 70 89 50 89 C30 89 16 82 16 68 C16 56 24 46 40 42Z", GLASS[1])
    c.shape("M16 60 H84 C88 80 70 89 50 89 C30 89 12 80 16 60Z", Bands(RUBY[1:], 30, 60, 74, 92))
    c.shape("M16 58 H84 V65 H16Z", RUBY[0])
    c.disc(62, 74, 4.5, RUBY[0], False)
    c.disc(48, 80, 3, RUBY[0], False)
    c.shape("M22 54 H30 V74 H22Z", WHITE)
    c.shape("M32 28 H68 V37 H32Z", Bands(GLASS, 32, 0, 68, 0), True, 3)
    c.shape("M38 6 H62 V28 H38Z", Bands(CORK, 38, 0, 62, 0), True)


def draw_jewelers_orb(c):
    c.shape("M24 74 H76 L86 94 H14Z", Bands(GOLD, 14, 0, 86, 0), True)
    c.disc(50, 44, 38, Bands(VIOLET[:4], 26, 18, 78, 74))
    c.shape("M14 52 C34 66 66 66 86 52 L85 60 C66 74 34 74 15 60Z", GOLD[1])
    c.shape("M50 58 L58 65 L50 73 L42 65Z", SAPPHIRE[0])
    glint(c, 30, 20)


def draw_tailors_needle(c):
    c.line("M26 24 C2 40 8 78 34 78 C58 78 44 48 62 50 C82 52 74 80 92 88", INK, 13)
    c.line("M26 24 C2 40 8 78 34 78 C58 78 44 48 62 50 C82 52 74 80 92 88", RUBY[1], 5.6)
    c.shape("M16 16 C22 6 34 10 38 20 L94 94 L86 96 L20 38 C10 34 10 24 16 16Z", STEEL[1], True)
    c.shape("M16 17 C22 9 30 12 34 20 L90 92 L22 34 C14 30 12 24 16 17Z", STEEL[0])
    c.line("M22 20 L30 28", INK, 6)


def draw_whetstone(c):
    c.shape("M6 58 L58 14 L94 34 V52 L42 94 L6 76Z", STONE[2], True)
    c.shape("M6 58 L58 14 L94 34 L42 76Z", STONE[0])
    c.shape("M6 58 L42 76 V94 L6 76Z", STONE[1])
    c.shape("M42 76 L94 34 V52 L42 94Z", STONE[3])
    c.line("M30 56 L62 28", WHITE, 4.4)
    c.line("M44 62 L76 36", STONE[1], 4.4)
    c.shape("M54 66 L66 56 V74 L54 84Z", SAPPHIRE[1])


def draw_spatial_rune(c):
    c.shape("M24 10 L70 6 L90 30 L84 82 L58 95 L18 86 L9 40Z", STONE[3], True)
    c.shape("M27 15 L68 11 L83 32 L78 76 L56 88 L23 80 L15 42Z", STONE[2])
    c.shape("M27 15 L68 11 L72 18 L30 22 L20 42 L15 42Z", STONE[1])
    c.line("M50 24 L70 49 L50 74 L30 49 L50 24", WATER[3], 11, rounded=True)
    c.line("M50 24 L70 49 L50 74 L30 49 L50 24", WATER[1], 5, rounded=True)
    c.disc(50, 49, 6, WATER[0], False)


# --- The armour -----------------------------------------------------------------
def draw_cloth_helmet(c):
    c.shape("M50 5 C76 5 90 28 90 56 C92 74 88 86 84 95 H16 C12 86 8 74 10 56 C10 28 24 5 50 5Z", Bands(CLOTH[:3], 14, 10, 80, 60), True)
    c.shape("M50 24 C68 24 76 42 76 58 C76 76 66 90 50 94 C34 90 24 76 24 58 C24 42 32 24 50 24Z", GOLD[1], True, 3)
    c.shape("M50 31 C63 31 70 45 70 58 C70 73 62 84 50 88 C38 84 30 73 30 58 C30 45 37 31 50 31Z", INK)
    c.shape("M50 31 C63 31 70 45 70 58 L62 50 L50 42 L38 50 L30 58 C30 45 37 31 50 31Z", CLOTH[3])
    c.shape("M20 88 H40 L50 95 L60 88 H80 V96 H20Z", CLOTH[2])


def draw_leather_helmet(c):
    c.shape("M50 10 C76 10 90 30 90 56 V66 H10 V56 C10 30 24 10 50 10Z", Bands(HIDE[:3], 16, 14, 84, 50), True)
    c.shape("M10 62 H30 V88 L20 92 L10 80Z", Bands(HIDE[1:], 10, 0, 32, 0), True)
    c.shape("M90 62 H70 V88 L80 92 L90 80Z", Bands(HIDE[2:], 68, 0, 90, 0), True)
    c.shape("M43 9 H57 V60 H43Z", Bands(STRAP, 43, 0, 57, 0), True, 3)
    c.shape("M6 54 H94 V68 H6Z", Bands(STRAP, 0, 54, 0, 68), True)
    for x in (16, 46, 76):
        stud(c, x, 57)
    c.disc(50, 11, 6, GOLD[1])


def draw_cloth_chestplate(c):
    c.shape("M30 14 L8 40 L4 112 L22 116 L28 74 L22 192 H78 L72 74 L78 116 L96 112 L92 40 L70 14Z", CLOTH[1], True)
    c.shape("M30 14 L8 40 L4 112 L14 114 L22 52 L32 40Z", CLOTH[0])
    c.shape("M70 14 L92 40 L96 112 L86 114 L78 52 L68 40Z", CLOTH[2])
    c.shape("M56 50 H70 L78 192 H60Z", CLOTH[2])
    c.shape("M28 74 L34 60 L32 192 H22Z", CLOTH[0])
    c.line("M28 70 L25 114", INK, 4.2)
    c.line("M72 70 L75 114", INK, 4.2)
    c.shape("M30 12 L50 58 L70 12 L62 8 H38Z", INK)
    c.line("M31 14 L50 58 L69 14", GOLD[1], 7)
    c.shape("M46 60 H54 V190 H46Z", GOLD[1])
    c.shape("M26 92 H74 V106 H26Z", Bands(LEATHER, 0, 92, 0, 106), True, 3)
    c.shape("M42 88 H58 V110 H42Z", Bands(GOLD, 42, 88, 58, 110), True, 3)
    c.shape("M20 182 H80 V193 H20Z", GOLD[1])
    c.shape("M3 104 L23 108 L22 117 L3 113Z M3 104", GOLD[1])
    c.shape("M97 104 L77 108 L78 117 L97 113Z", GOLD[2])


def draw_leather_chestplate(c):
    c.shape("M26 12 L8 30 V60 L16 76 L12 186 L50 194 L88 186 L84 76 L92 60 V30 L74 12 L62 14 L50 40 L38 14Z", HIDE[1], True)
    c.shape("M26 12 L8 30 V60 L16 76 L12 186 L24 189 L28 70 L22 54 V34 L36 16Z", HIDE[0])
    c.shape("M74 12 L92 30 V60 L84 76 L88 186 L70 190 L70 70 L78 54 V34 L64 16Z", HIDE[2])
    c.line("M50 40 V192", INK, 6)
    for y in (56, 76, 96):
        c.line(f"M38 {y} L62 {y + 13}", STRING, 4.6)
        c.line(f"M62 {y} L38 {y + 13}", STRING, 4.6)
    c.shape("M12 122 H88 V138 H12Z", Bands(STRAP, 0, 122, 0, 138), True)
    c.shape("M40 118 H60 V142 H40Z", Bands(GOLD, 40, 118, 60, 142), True, 3)
    c.shape("M46 126 H54 V134 H46Z", INK)
    c.line("M12 166 L50 174 L88 166", HIDE[3], 4.4)
    for x, y in ((12, 40), (80, 40)):
        stud(c, x, y)


def draw_chain_chestplate(c):
    body = "M62 14 L22 34 L4 96 L36 108 L46 84 L42 192 H158 L154 84 L164 108 L196 96 L178 34 L138 14 L120 22 L100 38 L80 22Z"
    c.shape(body, MAIL[1], True)
    c.shape("M62 14 L22 34 L4 96 L22 102 L42 50 L64 36Z", MAIL[0])
    c.shape("M138 14 L178 34 L196 96 L178 102 L158 50 L136 36Z", MAIL[2])
    c.shape("M124 50 H150 L158 192 H124Z", MAIL[2])
    c.shape("M46 84 L58 50 L62 192 H42Z", MAIL[0])
    px = UNITS / PIXELS  # rows of rings, one art pixel wide
    for row in range(12, 45):
        for col in range(4, 45):
            x, y = col * px, row * px
            inside = 11 * px < x < 36.5 * px or y < 22 * px
            if row % 2 == 0 and (col + row) % 4 == 0 and inside and c.pixels[int((y + 2) * SCALE), int((x + 2) * SCALE), 3]:
                c.shape(f"M{x} {y} H{x + 2 * px} V{y + px} H{x}Z", MAIL[3])
    c.shape("M80 20 L100 38 L120 20 L130 28 L100 58 L70 28Z", Bands(STRAP, 70, 0, 130, 0), True)
    c.shape("M42 126 H158 V142 H42Z", Bands(LEATHER, 0, 126, 0, 142), True)
    c.shape("M86 120 H114 V148 H86Z", Bands(GOLD, 86, 120, 114, 148), True)
    c.shape("M95 129 H105 V139 H95Z", INK)
    c.shape("M40 182 H160 V194 H40Z", Bands(GOLD, 40, 0, 160, 0), True)
    for s in (1, -1):
        with c.moved(100, 0, squeeze=s):
            c.shape("M66 94 L94 84 L97 95 L70 105Z", GOLD[1] if s < 0 else GOLD[2], True)


def draw_cloth_gloves(c):
    """A hand wrapped in bands of cloth."""
    c.shape("M28 94 L26 62 L10 48 L16 36 L30 44 L30 16 L40 10 L46 14 L54 6 L62 12 L70 12 L76 20 L80 58 L74 94Z", CLOTH[1], True)
    c.shape("M28 94 L26 62 L10 48 L16 36 L30 44 L30 16 L40 10 V94Z", CLOTH[0])
    c.shape("M66 12 L70 12 L76 20 L80 58 L74 94 H62Z", CLOTH[2])
    for x, y in ((45, 14), (61, 14)):
        c.line(f"M{x} {y} V42", INK, 4.4)
    for y in (48, 60):
        c.line(f"M28 {y + 6} L79 {y - 4}", STRING, 5)
        c.line(f"M28 {y + 10.4} L79 {y + .4}", CLOTH[3], 4.2)
    c.shape("M22 78 H80 V95 H22Z", Bands(GOLD, 0, 78, 0, 95), True)


def draw_leather_gloves(c):
    """A bracer, laced along the arm."""
    c.shape("M12 14 L88 14 L78 186 H22Z", HIDE[1], True)
    c.shape("M12 14 H34 L36 186 H22Z", HIDE[0])
    c.shape("M66 14 H88 L78 186 H64Z", HIDE[2])
    c.shape("M42 34 H58 V166 H42Z", INK)
    for y in (42, 66, 90, 114, 138):
        c.line(f"M38 {y} L62 {y + 14}", STRING, 4.6)
        c.line(f"M62 {y} L38 {y + 14}", STRING, 4.6)
    c.shape("M8 8 H92 L90 28 H10Z", Bands(STRAP, 0, 8, 0, 28), True)
    c.shape("M18 172 H82 V192 H18Z", Bands(STRAP, 0, 172, 0, 192), True)
    for x in (18, 46, 74):
        stud(c, x, 14)
    for x in (26, 46, 66):
        stud(c, x, 178)


def legs(c, ramp, belt):
    c.shape("M16 10 H84 L94 188 H60 L50 76 L40 188 H6Z", ramp[1], True)
    c.shape("M16 10 H34 L24 188 H6Z", ramp[0])
    c.shape("M70 10 H84 L94 188 H78Z", ramp[2])
    c.shape("M50 76 L60 188 H68 L56 60Z", ramp[2])
    c.shape("M14 8 H86 V24 H14Z", Bands(belt, 0, 8, 0, 24), True)


def draw_cloth_legs(c):
    legs(c, CLOTH, LEATHER)
    c.shape("M40 5 H60 V27 H40Z", Bands(GOLD, 40, 5, 60, 27), True, 3)
    c.line("M50 28 V76", CLOTH[3], 4.4)
    c.shape("M4 172 H42 L40 194 H3Z", Bands(GOLD, 0, 172, 0, 194), True)
    c.shape("M58 172 H96 L97 194 H60Z", Bands(GOLD, 0, 172, 0, 194), True)
    c.line("M24 60 L18 160", CLOTH[2], 4.4)
    c.line("M74 60 L82 160", CLOTH[3], 4.4)


def draw_leather_legs(c):
    legs(c, HIDE, STRAP)
    c.shape("M40 5 H60 V27 H40Z", Bands(GOLD, 40, 5, 60, 27), True, 3)
    c.line("M50 28 V76", INK, 4.4)
    c.shape("M10 94 L42 94 L38 130 L25 138 L10 130Z", Bands(STRAP, 0, 90, 0, 140), True)
    c.shape("M90 94 L58 94 L62 130 L75 138 L90 130Z", Bands(STRAP, 0, 90, 0, 140), True)
    stud(c, 21, 104)
    stud(c, 71, 104)
    c.shape("M4 176 H42 L41 194 H3Z", Bands(STRAP, 0, 176, 0, 194), True)
    c.shape("M58 176 H96 L97 194 H59Z", Bands(STRAP, 0, 176, 0, 194), True)


def draw_cloth_boots(c):
    """A pair of sandals seen from above."""
    for s, x in ((1, 27), (-1, 73)):
        with c.moved(x, 0, squeeze=s):
            c.shape("M-4 6 C14 6 20 20 18 38 C16 52 18 62 16 78 C14 94 -14 94 -16 78 C-18 60 -20 48 -20 34 C-20 16 -14 6 -4 6Z", Bands(CORK, 0, 6, 0, 94), True)
            c.line("M-18 44 L0 18 L17 44", INK, 11)
            c.line("M-18 44 L0 18 L17 44", CLOTH[0], 6)
            c.line("M-16 66 H16", INK, 14)
            c.line("M-16 66 H16", CLOTH[1], 8)
            c.shape("M-4 62 H4 V70 H-4Z", GOLD[0])


def draw_leather_boots(c):
    """One tall boot, seen from the side."""
    c.shape("M22 14 H70 L68 116 C72 130 92 138 95 158 V178 H18 L22 116Z", HIDE[1], True)
    c.shape("M22 14 H38 L36 120 L34 170 H18 L22 116Z", HIDE[0])
    c.shape("M58 14 H70 L68 116 C72 130 92 138 95 158 V170 H74 C72 146 56 138 56 118Z", HIDE[2])
    c.shape("M12 174 H96 V190 H46 V184 H38 V193 H12Z", Bands(STRAP, 0, 174, 0, 193), True)
    c.shape("M14 8 H78 V36 L70 42 H22 L14 36Z", Bands(HIDE[:3], 14, 0, 78, 0), True)
    for y in (66, 104):
        c.shape(f"M18 {y} H72 V{y + 13} H18Z", Bands(STRAP, 0, y, 0, y + 13), True)
        c.shape(f"M40 {y - 3} H56 V{y + 16} H40Z", GOLD[1], True, 3)
    c.line("M24 160 H60 C66 160 70 156 74 150", HIDE[3], 4.4)


# Picture file (without .png) -> drawing.
GEAR = {
    "fire_gem": draw_fire_gem,
    "ice_gem": draw_ice_gem,
    "thunder_gem": draw_thunder_gem,
    "poison_gem": draw_poison_gem,
    "power_gem": draw_power_gem,
    "swift_gem": draw_swift_gem,
    "mystic_gem": draw_mystic_gem,
    "precision_gem": draw_precision_gem,
    "devastation_gem": draw_devastation_gem,
    "vampiric_gem": draw_vampiric_gem,
    "ripple_gem": draw_ripple_gem,
    "megummy_gem": draw_megummy_gem,
    "potion": draw_potion,
    "jewelers_orb": draw_jewelers_orb,
    "tailors_needle": draw_tailors_needle,
    "whetstone": draw_whetstone,
    "spatial_rune": draw_spatial_rune,
    "cloth_helmet": draw_cloth_helmet,
    "leather_helmet": draw_leather_helmet,
    "cloth_chestplate": draw_cloth_chestplate,
    "leather_chestplate": draw_leather_chestplate,
    "chain_chestplate": draw_chain_chestplate,
    "cloth_gloves": draw_cloth_gloves,
    "leather_gloves": draw_leather_gloves,
    "cloth_legs": draw_cloth_legs,
    "leather_legs": draw_leather_legs,
    "cloth_boots": draw_cloth_boots,
    "leather_boots": draw_leather_boots,
}
