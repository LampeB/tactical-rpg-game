"""The canvas of the item pictures: strokes in, true pixel art out, and the shared parts.

See draw_item_icons.py, which draws the pictures.
"""

import re
from contextlib import contextmanager
from math import cos, hypot, radians, sin

import numpy as np
from PIL import Image, ImageDraw

UNITS = 100  # drawing units per cell
PIXELS = 24  # art pixels per cell
SAMPLES = 10  # raster samples per side of an art pixel
SCALE = PIXELS * SAMPLES / UNITS

# Ramps, light to dark. Names are the materials.
STEEL = ("#eef4f5", "#b4c4cf", "#7d90a5", "#4d5a75")
IRON = ("#8d95a6", "#5f6679", "#3d4256")
GOLD = ("#ffe38a", "#e0a23c", "#a3622a")
WOOD = ("#b57a48", "#8a5434", "#5e3628")
LEATHER = ("#a5563f", "#743541", "#4a2436")
RUBY = ("#ff8f7a", "#d62f3f", "#7f1a3c")
SAPPHIRE = ("#d8f6ff", "#6cc4f0", "#3a72c8")
ICE = ("#ffffff", "#bdf1ff", "#66bfea", "#2f6fb5")
FROSTED_GRIP = ("#5a6f92", "#3c4c78", "#2a2c50")
SILVER = ("#eef4f5", "#9fb3c8", "#5a6f92")
VENOM = ("#e6f7a0", "#a6d65a", "#5c9a3e", "#2f5f38")
INK = "#2a1626"
STRING = "#f1e6cf"
WHITE = "#ffffff"
OUTLINE = 4.2  # one art pixel
EDGE = 2.6  # ink drawn on the edge of a part; the last step adds one art pixel around the whole


def rgb(colour):
    return tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5))


class Bands:
    """A fill in flat bands of a ramp along the axis (x1, y1) to (x2, y2)."""

    def __init__(self, ramp, x1, y1, x2, y2):
        self.ramp, self.start, self.axis = ramp, (x1, y1), (x2 - x1, y2 - y1)


class Canvas:
    def __init__(self, columns, rows):
        self.size = (columns * PIXELS * SAMPLES, rows * PIXELS * SAMPLES)
        self.pixels = np.zeros((self.size[1], self.size[0], 4), np.uint8)
        self.matrix = np.eye(3)

    @contextmanager
    def moved(self, dx=0.0, dy=0.0, turn=0.0, squeeze=1.0, flip=False):
        """Inside, drawing is squeezed in width, turned (degrees), then moved."""
        before, c, s = self.matrix, cos(radians(turn)), sin(radians(turn))
        k = -1 if flip else 1
        self.matrix = before @ np.array([[c * squeeze, -s * k, dx], [s * squeeze, c * k, dy], [0, 0, 1]])
        yield
        self.matrix = before

    def _to_raster(self, points):
        p = np.c_[np.asarray(points, float), np.ones(len(points))] @ self.matrix.T
        return p[:, :2] * SCALE

    def _paint(self, mask, fill):
        hit = np.asarray(mask) > 0
        if isinstance(fill, Bands):
            y, x = np.nonzero(hit)
            back = np.linalg.inv(self.matrix)
            local = np.c_[x / SCALE, y / SCALE, np.ones(len(x))] @ back.T
            ax, ay = fill.axis
            t = ((local[:, 0] - fill.start[0]) * ax + (local[:, 1] - fill.start[1]) * ay) / (ax * ax + ay * ay)
            band = np.clip((t * len(fill.ramp)).astype(int), 0, len(fill.ramp) - 1)
            self.pixels[y, x, :3] = np.array([rgb(c) for c in fill.ramp])[band]
        else:
            self.pixels[hit, :3] = rgb(fill)
        self.pixels[hit, 3] = 255

    def shape(self, path, fill, outlined=False, outline=EDGE):
        points = flatten(path)
        mask = Image.new("L", self.size)
        ImageDraw.Draw(mask).polygon([tuple(p) for p in self._to_raster(points)], fill=255)
        self._paint(mask, fill)
        if outlined:
            self.line(points + points[:1], INK, outline, rounded=True)

    def line(self, path, colour, width, dash=None, rounded=False):
        points = flatten(path) if isinstance(path, str) else path
        mask = Image.new("L", self.size)
        draw = ImageDraw.Draw(mask)
        half = width * SCALE / 2.0
        for piece in dashes(points, dash) if dash else [points]:
            p = self._to_raster(piece)
            for i, (a, b) in enumerate(zip(p[:-1], p[1:])):
                length = hypot(*(b - a))
                if length == 0:
                    continue
                n = np.array([a[1] - b[1], b[0] - a[0]]) / length * half
                draw.polygon([tuple(q) for q in (a + n, b + n, b - n, a - n)], fill=255)
                if i > 0 or rounded:
                    draw.ellipse((*(a - half), *(a + half)), fill=255)
        self._paint(mask, colour)

    def disc(self, x, y, radius, fill, outlined=True):
        ring = [(x + radius * cos(radians(a)), y + radius * sin(radians(a))) for a in range(0, 360, 8)]
        self.shape("M" + " L".join(f"{a} {b}" for a, b in ring) + "Z", fill, outlined)

    def to_pixel_art(self):
        """One colour per art pixel, by majority, then a one-pixel outline."""
        w, h = self.size[0] // SAMPLES, self.size[1] // SAMPLES
        blocks = self.pixels.reshape(h, SAMPLES, w, SAMPLES, 4).transpose(0, 2, 1, 3, 4).reshape(h, w, -1, 4)
        art = np.zeros((h, w, 4), np.uint8)
        for y in range(h):
            for x in range(w):
                seen = blocks[y, x][blocks[y, x][:, 3] > 0]
                if len(seen) >= SAMPLES * SAMPLES / 2:
                    colours, counts = np.unique(seen, axis=0, return_counts=True)
                    art[y, x] = colours[counts.argmax()]
        solid = np.pad(art[..., 3] > 0, 1)
        near = solid[:-2, 1:-1] | solid[2:, 1:-1] | solid[1:-1, :-2] | solid[1:-1, 2:]
        art[near & ~solid[1:-1, 1:-1]] = (*rgb(INK), 255)
        return art


def flatten(path):
    """The points of an SVG path made of M, L, H, V, C and Z (absolute)."""
    points = []
    for command, numbers in re.findall(r"([MLHVCZ])([^MLHVCZ]*)", path):
        n = [float(v) for v in re.findall(r"-?\d*\.?\d+", numbers)]
        if command in "ML":
            points += list(zip(n[::2], n[1::2]))
        elif command == "H":
            points += [(v, points[-1][1]) for v in n]
        elif command == "V":
            points += [(points[-1][0], v) for v in n]
        elif command == "C":
            for i in range(0, len(n), 6):
                p0, (x1, y1, x2, y2, x3, y3) = points[-1], n[i:i + 6]
                for t in np.linspace(0, 1, 25)[1:]:
                    u = 1 - t
                    points.append(tuple(
                        u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d
                        for a, b, c, d in ((p0[0], x1, x2, x3), (p0[1], y1, y2, y3))))
    return points


def dashes(points, dash):
    """Cut a line into its drawn pieces: `dash` is (drawn, skipped)."""
    pieces, piece, drawn, left = [], [points[0]], True, dash[0]
    for a, b in zip(points[:-1], points[1:]):
        a, b = np.array(a, float), np.array(b, float)
        while (length := hypot(*(b - a))) > left:
            a = a + (b - a) / length * left
            if drawn:
                pieces.append(piece + [tuple(a)])
            drawn = not drawn
            piece, left = [tuple(a)], dash[0] if drawn else dash[1]
        left -= length
        piece.append(tuple(b))
    if drawn and len(piece) > 1:
        pieces.append(piece)
    return pieces


# --- Parts shared by several items --------------------------------------------

def haft(c, path, width=15, ramp=WOOD):
    c.line(path, ramp[2], width)
    with c.moved(-2.2):
        c.line(path, ramp[1], width - 5)
    with c.moved(-4.6):
        c.line(path, ramp[0], 4.4)


def grip(c, path, width=18, ramp=LEATHER):
    c.line(path, ramp[2], width)
    c.line(path, ramp[0], width, dash=(8.4, 4.2))
    with c.moved(5):
        c.line(path, ramp[1], width - 10, dash=(8.4, 4.2))


def straight_blade(c, x, tip, base, half):
    shoulder = tip + half * 1.6
    c.shape(f"M{x} {tip} L{x + half} {shoulder} V{base} H{x - half} V{shoulder}Z", STEEL[0], True)
    c.shape(f"M{x} {tip + 2} L{x + half - 1} {shoulder} V{base} H{x}Z", STEEL[2])
    c.shape(f"M{x - 3} {shoulder} H{x + 4} V{base} H{x - 3}Z", STEEL[1])


def pommel(c, x, y, radius=9, ramp=GOLD):
    c.disc(x, y, radius, Bands(ramp, x - radius, y - radius, x + radius, y + radius))


def stud(c, x, y, colour=GOLD[0], side=8):
    c.shape(f"M{x} {y} H{x + side} V{y + side} H{x}Z", colour)


def bow(c, wood=WOOD, wrap=LEATHER, rings=GOLD):
    c.line("M82 14 V286", STRING, 4.2)
    limb = "M84 8 C64 12 60 26 50 42 C32 72 22 108 22 152"
    for lower in (False, True):
        with c.moved(0, 300 if lower else 0, flip=lower):
            c.line(limb, INK, 24)
            c.line(limb, wood[2], 16)
            with c.moved(-3):
                c.line(limb, wood[1], 10)
            with c.moved(-5.5, -1):
                c.line(limb, wood[0], 4.6)
            c.shape("M44 36 L62 47 L55 59 L37 48Z", rings[1], True, 3)
            c.shape("M20 92 L39 98 L36 110 L16 104Z", rings[1], True, 3)
    c.line("M22 122 V178", INK, 28)
    grip(c, "M22 124 V176", 20, wrap)
