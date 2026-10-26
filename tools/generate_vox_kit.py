"""
Generate the modular voxel environment kit (walls, floors, ceilings, props).

Separate from generate_vox_python.py on purpose: that file builds characters and
creatures, this one builds architecture.

Run: python tools/generate_vox_kit.py     # -> assets/voxels/kit/*.vox
Then: python tools/vox_to_mesh.py         # -> assets/voxels/kit_mesh/*.obj

Detail levels
-------------
DETAIL builds the wall up one feature at a time. An earlier version stacked
chamfers, bulges, corner wear and surface pitting all at once, and when the
result looked wrong there was no way to tell which effect caused it — two real
bugs (inverted corner erosion, bites punching through to the core) hid inside
that pile for three iterations.

Raise DETAIL one step at a time and look at the result before going further.

    0  flat    — masonry exists only as colour on a flat panel
    1  relief  — stones stand one voxel proud of the mortar, with knocked
                 corners, rounded silhouettes and recesses dug into their faces
    2  plaster — a render skin over the masonry band, broken away in large
                 patches so the stone shows through where it has fallen

Designing in centimetres
------------------------
Every dimension is written in real centimetres and converted by cm(), so RES
can change without the design meaning anything different.
"""
import colorsys
from collections import deque
import os
import random

from generate_vox_python import write_vox, filled_box

KIT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets", "voxels", "kit",
)

## Voxels per 10cm. 4 = 2.5cm voxels.
RES = 4

## How much of the feature stack to build. See the module docstring.
DETAIL = 2


def cm(value):
    """Centimetres to voxels at the current resolution (never below 1)."""
    return max(1, int(round(value / (10.0 / RES))))


# === Palette ===
#
# Stones index into a generated gradient rather than picking from a handful of
# discrete colours. Five fixed entries made each stone read as a different
# *material*; a gradient around one base hue reads as one rock with natural
# variation.

MORTAR, PLINTH, CORE = 0, 1, 2
SHADE_0 = 3
SHADE_COUNT = 32

## Render coat: a gradient from dry to damp, indexed by a damp field rather
## than at random.
##
## Lime render and lime mortar are the same material, so the coat sits next to
## the joint colour. Two earlier attempts at tonal variation failed — a shade
## per block gave a visible checkerboard, per-cell noise gave speckle — because
## both scattered colour with no reason behind it. Driving the shade from a
## continuous, physically motivated field cannot produce either artefact: damp
## spreads from where water actually gets in.
PLASTER_0 = SHADE_0 + SHADE_COUNT
PLASTER_COUNT = 12

## How far damp creeps out from a break, and how far it climbs or runs.
DAMP_REACH_CM = 45
DAMP_BAND_FRACTION = 0.15      # of wall height, for rising damp and top runs


def _build_palette():
    """Fixed entries, then a gradient of stone shades.

    Wide spread in value (that is what the eye reads as variation), narrow
    spread in hue and saturation (that is what keeps it one rock).
    """
    palette = [
        # Pale lime mortar. Dark joints were tried first and read well enough
        # on bare masonry, but light joints outlining dark stone is both the
        # classic look and far more legible — and once render enters the
        # picture the two must share a tone, being the same material.
        (0.47, 0.45, 0.42, 1.0),   # 0 mortar
        (0.23, 0.22, 0.21, 1.0),   # 1 plinth / cap
        (0.15, 0.15, 0.15, 1.0),   # 2 core (never seen)
    ]
    rng = random.Random(4242)
    for i in range(SHADE_COUNT):
        t = i / float(SHADE_COUNT - 1)
        v = 0.17 + t * 0.29
        h = 0.078 + (rng.random() - 0.5) * 0.045
        s = max(0.0, 0.075 + (rng.random() - 0.5) * 0.055)
        r, g, b = colorsys.hsv_to_rgb(h % 1.0, s, v)
        palette.append((r, g, b, 1.0))

    # Render, dry to damp. Index 0 is the clean coat, a shade lighter than the
    # mortar it is made of; the rest darken and warm slightly as they take up
    # water.
    #
    # The range is deliberately narrow. A first version dropped from 0.51 to
    # 0.29 in value and the stains stopped being nuance — they became dark
    # blotches competing with the breaks for attention, and made the wall look
    # cluttered. Staining should be something you notice second.
    for i in range(PLASTER_COUNT):
        t = i / float(PLASTER_COUNT - 1)
        v = 0.51 - t * 0.10
        s = 0.05 + t * 0.045
        r, g, b = colorsys.hsv_to_rgb(0.085, s, v)
        palette.append((r, g, b, 1.0))

    return palette


PALETTE = _build_palette()

# === Wall design, in centimetres ===

## The kit's unit is a cube whose side equals the ceiling height, so a wall
## runs floor to ceiling in one piece and no horizontal seam exists in the
## vertical direction. 4 m divides the 24 m room (ROOM_SIZE in
## room_instance.gd) into 6, and leaves enough air above eye height in first
## person — 3.2 m put the ceiling under a metre and a half above the view.
BLOCK_CM = 400

WALL_W_CM = BLOCK_CM
WALL_H_CM = BLOCK_CM
SLAB_T_CM = 20          # floor and ceiling thickness

CORE_D_CM = 25          # structural slab behind the facing
PLINTH_H_CM = 25
CAP_H_CM = 18

## Nominal mortar joint, in voxels rather than centimetres — at this grid the
## joint is a line one cell wide, and thinking of it in cm just rounds back to
## the same thing with less clarity. Irregular stone outlines widen it locally,
## which is what keeps it from reading as a ruled grid.
JOINT_VOX = 1

## How far a stone's outline may wander in from its nominal rectangle.
EDGE_WANDER_VOX = 2

# Mixed sizes within a course, weighted toward medium with a few large stones
# and a few small fillers — that mix is what makes rubble read as rubble.
STONE_WIDTHS_CM = [20, 30, 30, 40, 40, 50, 60, 75]
COURSE_HEIGHTS_CM = [22, 26, 26, 30, 34]


def _wear_at(rng, y0, y1, x0, x1, W, H):
    """A stone's wear, 0 (fresh) to 1 (badly eaten).

    Skewed toward fresh, then raised near the base and the wall's vertical
    edges — the places that actually take knocks and splash. Every effect reads
    its intensity from this instead of being switched on and off, so the wall
    varies continuously rather than splitting into two populations.

    Used for colour even at DETAIL 0; the geometric effects join in later.
    """
    wear = rng.random() ** 2.2
    mid_y = (y0 + y1) * 0.5
    base_zone = max(0.0, 1.0 - mid_y / (H * 0.35))
    mid_x = (x0 + x1) * 0.5
    edge_zone = max(0.0, 1.0 - min(mid_x, W - mid_x) / (W * 0.18))
    return min(1.0, wear + 0.30 * base_zone + 0.18 * edge_zone)


def _shade_for(rng, wear):
    """Index into the stone gradient; worn stones sit darker on it."""
    idx = int(rng.random() * (SHADE_COUNT - 1)) - int(wear * 7)
    return SHADE_0 + max(0, min(SHADE_COUNT - 1, idx))


def _knock_corner(cells, rng, cx, cy, dx, dy, reach):
    """Cut a tapering, slightly jittered bite out of one corner.

    Only the corner is touched: the edge stays perfectly straight past `reach`.
    """
    for i in range(reach):
        depth = reach - i + rng.choice([-1, 0, 0])
        for j in range(max(0, depth)):
            cells.discard((cx + dx * i, cy + dy * j))


def _stone_cells(rng, x0, y0, x1, y1):
    """The cells of one stone: a rectangle with knocked corners.

    Eroding whole edges (an earlier attempt) made every outline undulate and
    the wall read as frayed, almost moth-eaten. A quarried stone has fairly
    flat faces — it is the *corners* that get knocked off in handling and
    laying. Straight edges with damaged corners is both more accurate and far
    calmer to look at.
    """
    w, h = x1 - x0 + 1, y1 - y0 + 1

    # A minority of stones sit slightly off level. On a voxel grid a tilt is a
    # stepped shear: the whole stone rises or falls by a voxel or two across
    # its width. Small values only — the courses should still read as courses.
    slope = rng.choice([0, 0, 0, 0, 0, 1, -1, 1, -1, 2, -2]) if w >= 8 else 0

    # Shearing moves the far end up or down, so without compensation a tilted
    # stone overruns its course band, swallows the one-voxel joint and merges
    # into its neighbour. Shrink the stone by the shear amount so its tilted
    # extremes land exactly on the nominal top and bottom.
    sy0 = y0 - slope if slope < 0 else y0
    sy1 = y1 - slope if slope > 0 else y1
    if sy1 < sy0:
        sy0, sy1, slope = y0, y1, 0
    sh = sy1 - sy0 + 1

    def shear(i):
        return int(round(slope * i / float(max(1, w - 1))))

    cells = set()
    for i in range(w):
        dy = shear(i)
        for j in range(sh):
            cells.add((x0 + i, sy0 + j + dy))

    max_reach = min(EDGE_WANDER_VOX + 1, max(1, min(w, sh) // 3))
    # Corners follow the shear, otherwise the bite lands off the stone.
    corners = (
        (x0, sy0, 1, 1), (x1, sy0 + slope, -1, 1),
        (x0, sy1, 1, -1), (x1, sy1 + slope, -1, -1),
    )
    for cx, cy, dx, dy in corners:
        if rng.random() > 0.65:
            continue                      # leave some corners crisp
        _knock_corner(cells, rng, cx, cy, dx, dy, rng.randint(1, max_reach))

    return cells


def _dig_pocket(cells, rng, size):
    """Erode one organic patch, grown cell by cell from a seed on the boundary.

    Seeded on the boundary on purpose: a pocket opening onto an edge reads as
    the stone having flaked, whereas one in the middle of the face exposes the
    mortar behind and reads as a puncture.

    Grown rather than stamped, so the shape is never a recognisable rectangle.
    """
    boundary = [
        (x, y) for (x, y) in cells
        if not all((x + dx, y + dy) in cells
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    ]
    if not boundary:
        return

    seed = boundary[rng.randrange(len(boundary))]
    pocket = {seed}
    frontier = [seed]
    while len(pocket) < size and frontier:
        x, y = frontier.pop(rng.randrange(len(frontier)))
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if n in cells and n not in pocket and rng.random() < 0.55:
                pocket.add(n)
                frontier.append(n)
    cells -= pocket


def _round_outline(cells, rng, odds):
    """Shave convex corner cells so the silhouette is not perfectly angular.

    A convex corner has exactly two orthogonal neighbours and they are
    perpendicular. One pass only — iterating would eat the stone away.
    """
    victims = []
    for (x, y) in cells:
        n = [(dx, dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
             if (x + dx, y + dy) in cells]
        if len(n) == 2 and n[0][0] != n[1][0] and n[0][1] != n[1][1]:
            if rng.random() < odds:
                victims.append((x, y))
    cells -= set(victims)


def _grow_blob(cells, rng, seed, target, spread):
    """Grow a connected region from `seed`, bounded by `cells`.

    `spread` controls cohesion: low values give stringy tendrils, high values
    give rounder sheets. Growing is what keeps the shape from reading as a
    stamped stencil.
    """
    if seed not in cells:
        return set()
    blob = {seed}
    frontier = [seed]
    while len(blob) < target and frontier:
        x, y = frontier.pop(rng.randrange(len(frontier)))
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if n in cells and n not in blob and rng.random() < spread:
                blob.add(n)
                frontier.append(n)
    return blob


def _spall_plaster(cells, rng, W, y_lo, y_hi, sheets):
    """Break large sheets off the render.

    Plaster fails in sheets, not in speckles, so these are few and big. Seeds
    favour the base and the vertical edges — where water gets behind the coat
    and frost lifts it. A couple of islands are left stranded inside each
    scar, which is what a real break looks like.
    """
    span = max(1, y_hi - y_lo)
    gone = set()
    for sheet_i in range(sheets):
        if rng.random() < 0.65:
            sy = y_lo + int(abs(rng.gauss(0.0, span * 0.30)))
        else:
            sy = rng.randint(y_lo, y_hi)
        sy = max(y_lo, min(y_hi, sy))

        # Spread the sheets across the width instead of clustering them in the
        # middle: each one is assigned a band, cycling left / right / centre.
        band = sheet_i % 3
        if band == 0:
            sx = rng.randint(0, W // 3)
        elif band == 1:
            sx = rng.randint(2 * W // 3, W - 1)
        else:
            sx = rng.randint(W // 4, 3 * W // 4)

        sheet = _grow_blob(cells, rng, (sx, sy), rng.randint(180, 650), 0.72)
        if not sheet:
            continue

        # Leave a few clinging fragments rather than a clean bite.
        survivors = set()
        island_seeds = rng.sample(sorted(sheet), min(3, len(sheet)))
        for s in island_seeds:
            if rng.random() < 0.5:
                survivors |= _grow_blob(sheet, rng, s, rng.randint(2, 14), 0.5)

        cells -= (sheet - survivors)
        gone |= (sheet - survivors)

    # Small flakes only along the edges of the big scars, where the coat is
    # already lifting and the failure spreads. Scattered across the whole wall
    # they read as isolated pinpricks rather than as damage.
    rim = [
        c for c in cells
        if any((c[0] + dx, c[1] + dy) in gone
               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    ]
    for _ in range(rng.randint(4, 8)):
        if not rim:
            break
        seed = rim[rng.randrange(len(rim))]
        if seed not in cells:
            continue
        flake = _grow_blob(cells, rng, seed, rng.randint(4, 24), 0.6)
        cells -= flake
        gone |= flake

    return gone


def _stone_banding(rng, base, cells, _x0, _y0, _x1, _y1):
    """Shade each cell of a stone, banded rather than flat.

    All our wear so far is geometric — material removed. Banding adds
    alteration of the material itself: bedding planes in the rock, water
    running down a face, abrasion on an exposed top.

    Deliberately a handful of discrete bands and not a per-cell gradient: the
    greedy mesher merges by colour, and per-cell variation destroyed that when
    it was tried on the plaster dither (2,700 triangles became 10,600). Two or
    three bands each still merge into one quad.
    """
    # Spans are in gradient steps, and this gradient is fine: 32 shades over a
    # 0.29 value range puts ONE step at 0.9% luminance. A first version used
    # spans of 1-2 and was simply invisible — the feature applied correctly and
    # changed nothing you could see. These give 4-9%, which reads as banding
    # without turning into stripes.
    span = rng.choice([0, 8, 12, 12, 17])
    if span == 0:
        return {c: base for c in cells}

    # Distance from the stone's own outline, by breadth-first search.
    #
    # A first version ran the gradient bottom-to-top, which is one plausible
    # weathering story but not the strongest: it is the *edges* that take the
    # weather and hold dirt from the joint, while the middle of the face stays
    # sheltered. Radiating from the outline also follows each stone's own
    # irregular shape instead of ignoring it.
    dist = {}
    queue = deque()
    for c in cells:
        if any((c[0] + dx, c[1] + dy) not in cells
               for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            dist[c] = 0
            queue.append(c)
    while queue:
        cx, cy = queue.popleft()
        d = dist[(cx, cy)]
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (cx + dx, cy + dy)
            if n in cells and n not in dist:
                dist[n] = d + 1
                queue.append(n)

    far = float(max(dist.values())) if dist else 1.0
    if far <= 0.0:
        return {c: base for c in cells}

    # Usually grimy at the edges; occasionally the reverse, where the rim has
    # been abraded back to fresh stone.
    dark_edge = rng.random() < 0.75

    out = {}
    for c in cells:
        t = dist.get(c, 0) / far              # 0 at the outline, 1 at the core
        # Dither before quantising, exactly as the plaster damp field does.
        #
        # Without it a distance field inside a rectangle quantises into nested
        # rectangles — every stone wearing a picture frame. The same artefact
        # appeared on the plaster and was fixed the same way; it was an
        # oversight not to carry the fix across the first time.
        value = (1.0 - t if dark_edge else t) * span + rng.uniform(-0.9, 0.9)
        step = int(round(value))
        out[c] = max(SHADE_0, min(SHADE_0 + SHADE_COUNT - 1, base - step))
    return out


def _place_stone(voxels, rng, x0, y0, x1, y1, z_bed, wear):
    """Lay one stone on the mortar bed at z_bed.

    Stones sit ON the bed, never replacing it, so eroding one exposes mortar
    rather than the structural core.
    """
    colour = _shade_for(rng, wear)
    cells = _stone_cells(rng, x0, y0, x1, y1)

    if DETAIL == 0:
        # Flat: the stone is paint on the bed layer. No relief at all.
        for (x, y) in cells:
            voxels[(x, y, z_bed)] = colour
        return

    # DETAIL >= 1: the stone stands one voxel proud of the mortar bed.
    #
    # The raised layer gets its own wear, so the silhouette in relief is not a
    # carbon copy of the footprint below. Only a minority of stones are dug
    # into, and the odds follow the stone's wear value — a uniform treatment
    # applied to every stone is what made three earlier passes read as
    # manufactured rather than weathered.
    # The stone's full footprint is laid at bed level in its own colour first.
    # An eroded cell then exposes stone one voxel lower instead of the mortar
    # behind it — a recess in the block rather than a hole through it — and the
    # stone reads with two surface levels instead of one. Mortar stays visible
    # only where it belongs: in the joints between stones.
    shades = _stone_banding(rng, colour, cells, x0, y0, x1, y1)
    for (x, y) in cells:
        voxels[(x, y, z_bed)] = shades[(x, y)]

    face = set(cells)
    _round_outline(face, rng, 0.45)
    if rng.random() < 0.12 + 0.45 * wear:
        _dig_pocket(face, rng, rng.randint(3, 10))

    for (x, y) in face:
        voxels[(x, y, z_bed + 1)] = shades[(x, y)]


def build_wall_face(seed=11):
    """One wall face: coursed rubble masonry, generated in the XY plane.

    Produced once and placed on each side of a block by compose_block, which
    rotates the coordinates. Generating per side would make the four walls of
    one block look like four different materials.

    Returns {(x, y, z): colour_index} in Godot coordinates (Y up).
    """
    rng = random.Random(seed)
    v = {}

    W, H = cm(WALL_W_CM), cm(WALL_H_CM)
    core_d = cm(CORE_D_CM)
    bed_z = core_d                      # the mortar bed is the facing layer
    joint = JOINT_VOX
    plinth_top = cm(PLINTH_H_CM) - 1
    cap_h = cm(CAP_H_CM)

    filled_box(v, 0, 0, 0, W - 1, H - 1, core_d - 1, CORE)
    filled_box(v, 0, 0, bed_z, W - 1, H - 1, bed_z, MORTAR)

    # Lay courses upward until the next one would collide with the cap.
    y = plinth_top + 1 + joint
    last_top = plinth_top
    while True:
        course_h = cm(rng.choice(COURSE_HEIGHTS_CM))
        y_top = y + course_h - 1
        if y_top + joint + cap_h >= H:
            break

        x = -rng.randint(0, cm(40))
        while x < W:
            width = cm(rng.choice(STONE_WIDTHS_CM))
            x0, x1 = max(x, 0), min(x + width - 1, W - 1)
            if x1 - x0 >= cm(10):
                # Jitter each stone's top and bottom by a voxel so courses are
                # aligned but not ruled.
                sy0 = y + rng.choice([0, 0, 1])
                sy1 = y_top - rng.choice([0, 0, 1])
                if sy1 > sy0:
                    wear = _wear_at(rng, sy0, sy1, x0, x1, W, H)
                    _place_stone(v, rng, x0, sy0, x1, sy1, bed_z, wear)
            x += width + joint

        last_top = y_top
        y = y_top + 1 + joint

    # Plinth and cap, anchored to what was actually laid. Flush at DETAIL 0;
    # they start standing proud once relief exists.
    # Plinth and cap are masonry too, so they ride at the same relief as the
    # stones — leaving them on the bed would sink them into the wall.
    face_top = bed_z + (1 if DETAIL >= 1 else 0)
    cap_base = last_top + 1 + joint
    filled_box(v, 0, 0, bed_z, W - 1, plinth_top, face_top, PLINTH)
    filled_box(v, 0, cap_base, bed_z, W - 1, H - 1, face_top, PLINTH)

    if DETAIL >= 2:
        _apply_plaster(v, rng, W, plinth_top + 1, cap_base - 1, bed_z)

    return v


def _damp_field(coat, gone, rng, W, y_lo, y_hi):
    """Per-cell damp, 0 (dry) to 1 (soaked), from three physical sources.

    Replaces an earlier attempt that picked plaster tones at random per block
    and produced a visible checkerboard. Colour scattered for no reason always
    reads as an artefact; colour that follows where water actually gets in
    reads as staining.
    """
    reach = float(cm(DAMP_REACH_CM))
    band = max(1, int((y_hi - y_lo + 1) * DAMP_BAND_FRACTION))
    damp = {}

    # 1. Around the breaks. Water gets behind the coat at every exposed edge,
    #    so damp radiates out from the scars — a breadth-first distance field.
    dist = {}
    queue = deque()
    for c in gone:
        dist[c] = 0
        queue.append(c)
    while queue:
        cx, cy = queue.popleft()
        d = dist[(cx, cy)]
        if d >= reach:
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (cx + dx, cy + dy)
            if n in coat and n not in dist:
                dist[n] = d + 1
                queue.append(n)
    for c, d in dist.items():
        if c in coat:
            damp[c] = max(damp.get(c, 0.0), (1.0 - d / reach) ** 1.6)

    # 2. Rising damp. Capillary action up from the base, with a ragged line —
    #    a ruled horizontal edge would give the game away instantly.
    edge = {}
    cur = band
    for x in range(W):
        cur += rng.choice([-1, 0, 0, 1])
        edge[x] = max(2, min(band + band // 2, cur))
    for (x, y) in coat:
        h = edge.get(x, band)
        t = 1.0 - (y - y_lo) / float(h)
        if t > 0.0:
            damp[(x, y)] = max(damp.get((x, y), 0.0), 0.75 * t ** 1.5)

    # 3. Runs from the top, where water sheds off the cornice and streaks down
    #    a few channels rather than washing the whole face evenly.
    for _ in range(rng.randint(3, 6)):
        cx = rng.randint(0, W - 1)
        half = rng.randint(1, cm(12))
        length = rng.randint(band // 2, band)
        strength = rng.uniform(0.45, 0.95)
        for x in range(cx - half, cx + half + 1):
            # Each column of the run ends at its own height.
            col_len = max(1, length + rng.randint(-band // 4, band // 4))
            fade = 1.0 - abs(x - cx) / float(half + 1)
            for k in range(col_len):
                y = y_hi - k
                if (x, y) not in coat:
                    continue
                t = strength * fade * (1.0 - k / float(col_len))
                damp[(x, y)] = max(damp.get((x, y), 0.0), t)

    return damp


def _apply_plaster(v, rng, W, y_lo, y_hi, bed_z):
    """Skin the masonry band in render, then break sheets off it.

    Only the band between plinth and cap is coated: dressed stone at the base
    and the cornice is normally left bare, and the clean horizontal stops give
    the wall a composition instead of an even mush.
    """
    coat = {(x, y) for x in range(W) for y in range(y_lo, y_hi + 1)}
    gone = _spall_plaster(coat, rng, W, y_lo, y_hi, rng.randint(5, 8))
    damp = _damp_field(coat, gone, rng, W, y_lo, y_hi)

    for (x, y) in coat:
        # Dither before quantising. Without it the distance field's even
        # falloff lands on clean contour rings around every break — the wall
        # reads as a topographic map. Jittering the value by half a step
        # scatters the boundaries into an irregular transition instead.
        value = damp.get((x, y), 0.0) + rng.uniform(-0.5, 0.5) / (PLASTER_COUNT - 1)
        shade = PLASTER_0 + max(0, min(
            PLASTER_COUNT - 1,
            int(round(value * (PLASTER_COUNT - 1)))))
        # Render is applied wet and keys into the joints, so it fills the gaps
        # between stones rather than bridging over them as a floating sheet —
        # which would also leave a visible hollow at every break edge.
        if (x, y, bed_z + 1) not in v:
            v[(x, y, bed_z + 1)] = shade
        v[(x, y, bed_z + 2)] = shade


# === Floor and ceiling ===

def build_slab_face(colour_index):
    """A plain slab, one block wide and deep.

    Deliberately featureless for now: the point of this pass is to see whether
    blocks assemble into rooms correctly, and a detailed floor would make seam
    problems harder to spot, not easier.
    """
    S = cm(BLOCK_CM)
    T = cm(SLAB_T_CM)
    v = {}
    filled_box(v, 0, 0, 0, S - 1, T - 1, S - 1, colour_index)
    return v


# === Block composition ===
#
# Stage 2 of the pipeline: faces are authored once (stage 1) and assembled
# here into a cube, which is then baked as one mesh. Composing at build time
# is what gives both few authored assets and one draw call per block.

## Wall sides, in the order compose_block expects them.
NORTH, EAST, SOUTH, WEST = "N", "E", "S", "W"


def _place_wall(block, face, side, S):
    """Copy a wall face into the block, rotated onto `side`.

    The face is authored in the XY plane with its finished surface at high Z,
    so each side is a different remapping of (x, y, z).
    """
    for (x, y, z), colour in face.items():
        if side == SOUTH:            # low Z, finished surface facing +Z
            bx, bz = x, z
        elif side == NORTH:          # high Z, mirrored so it faces -Z
            bx, bz = x, S - 1 - z
        elif side == WEST:           # low X, facing +X
            bx, bz = z, x
        else:                        # EAST — high X, facing -X
            bx, bz = S - 1 - z, x
        if 0 <= bx < S and 0 <= bz < S:
            block[(bx, y, bz)] = colour


def compose_block(walls, floor, ceiling, seed=11):
    """Assemble one 4 m cube from pre-built faces.

    `walls` is a set of side letters. The same wall face is reused on every
    side, so the four walls of a block read as one material.
    """
    S = cm(BLOCK_CM)
    T = cm(SLAB_T_CM)
    block = {}

    if floor:
        for (x, y, z), c in build_slab_face(PLINTH).items():
            block[(x, y, z)] = c
    if ceiling:
        for (x, y, z), c in build_slab_face(PLINTH).items():
            block[(x, S - T + y, z)] = c

    if walls:
        face = build_wall_face(seed)
        for side in walls:
            _place_wall(block, face, side, S)

    return block


# === Registry ===

# A kit needs several castings of each piece so a room is not visibly one
# asset repeated. The seed is the only thing that differs between them.
## The 24 block topologies: six wall configurations, each with or without a
## floor and with or without a ceiling. The floor/ceiling variants are what
## allow vertical stacking — a block with no ceiling sits under one with no
## floor to make a double-height space.
##
## Rotations are free at placement, so six configurations cover all sixteen
## possible wall arrangements.
WALL_SETS = {
    "0":    set(),                          # interior
    "1":    {SOUTH},                        # edge
    "2adj": {SOUTH, EAST},                  # corner
    "2opp": {SOUTH, NORTH},                 # corridor
    "3":    {SOUTH, EAST, NORTH},           # dead end
    "4":    {SOUTH, EAST, NORTH, WEST},     # closet
}

SLAB_SETS = {
    "fc": (True, True),      # floor + ceiling, the standard block
    "f":  (True, False),     # floor only, bottom of a tall space
    "c":  (False, True),     # ceiling only, top of a tall space
    "":   (False, False),    # neither, mid-section of a tall space
}


def _make_piece(wall_key, slab_key):
    walls = WALL_SETS[wall_key]
    floor, ceiling = SLAB_SETS[slab_key]
    return lambda: compose_block(walls, floor, ceiling)


PIECES = {
    f"block_{wk}_{sk or 'none'}": _make_piece(wk, sk)
    for wk in WALL_SETS
    for sk in SLAB_SETS
}


def main():
    os.makedirs(KIT_DIR, exist_ok=True)
    for name, builder in PIECES.items():
        voxels = builder()

        # block_0_none is open space: no walls, no floor, no ceiling. It falls
        # out of the cartesian product and is a meaningful topology — the
        # dungeon simply places nothing there — but it has no geometry.
        if not voxels:
            print(f"  {name}: vide (espace ouvert), ignore")
            continue

        path = os.path.join(KIT_DIR, f"{name}.vox")
        write_vox(path, voxels, PALETTE)

        xs = [k[0] for k in voxels]
        ys = [k[1] for k in voxels]
        zs = [k[2] for k in voxels]
        print(f"  {name}: {len(voxels)} voxels, "
              f"{max(xs) - min(xs) + 1} x {max(ys) - min(ys) + 1} x {max(zs) - min(zs) + 1} "
              f"(RES={RES}, {10.0 / RES:.2f} cm/voxel, DETAIL={DETAIL})")

    print(f"\nDone. {len(PIECES)} kit piece(s) -> {KIT_DIR}")


if __name__ == "__main__":
    main()
