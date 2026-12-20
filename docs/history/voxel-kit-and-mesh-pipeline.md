# Voxel Kit & Mesh Pipeline

> **History.** The `.vox` kit, `tools/generate_vox_kit.py`, `tools/vox_to_mesh.py`,
> `VoxImporter` and `scenes/debug/vox_preview` were removed on 2026-12-20
> ([decision](../decisions/2026-12-20-voxelgen-only.md)). Links below may point
> to files that no longer exist.

> Migrated from Notion on 2026-12-19. Earlier history is in the Notion page and in Git.
> **Superseded for production** by the decision of 2026-12-19: VoxelGen
> (`LampeB/voxelgen`) becomes the single pipeline for every model, kit
> included, and replaces `tools/generate_vox_kit.py` / `tools/vox_to_mesh.py`
> as assets are migrated. The measurements, the kit architecture and the
> lessons below still apply and should carry over to VoxelGen.

How the modular environment kit was authored, converted and consumed (established 2026-10-24/26).

## The decision this rests on

Voxel **aesthetics** with **static, pre-baked geometry** — no terrain
modification, no destruction. Voxels are an *authoring* format, not a runtime
one, so there is no reason to carry a voxel grid into the engine. The old
pipeline parsed `.vox` at runtime and built an `ArrayMesh` per spawn
(`scripts/utils/vox_importer.gd`, legacy); the new one converts offline and
ships ordinary mesh assets.

## Measured: why the mesh pipeline won

One 3.2 m wall segment, same source data:

| | Runtime `.vox` | Offline mesh |
| --- | --- | --- |
| Triangles | 5,396 | **242** |
| File size | 18.1 KB | 8.4 KB |
| Greedy meshing | GDScript, every spawn | Python, once at build |
| Appearance | washed out | **better** |

22× fewer triangles, and it looks better: the `.obj` carries real per-colour
materials, where `vox_importer.gd` applies `vertex_color_use_as_albedo` on a
`StandardMaterial3D` whose default specular flattens the palette.

**Resolution is effectively free.** Greedy meshing merges coplanar faces: 1×
to 8× resolution on the same wall (10 cm down to 1.25 cm voxels, 4k to 2.1M
voxels) all gave **238 triangles**. Finer grids cost triangles only where they
carry new shape; the real cost is build time.

## The two scripts (legacy)

### `tools/generate_vox_kit.py`

Builds the kit and writes `.vox` to `assets/voxels/kit/`.

- `RES = 4` — voxels per 10 cm, so **2.5 cm voxels**
- `cm(value)` converts the design (written in real centimetres) so `RES` can change without changing the design
- `DETAIL` builds the wall up one feature at a time (see below)
- `PIECES` maps a name to a builder; variants differ only by seed

### `tools/vox_to_mesh.py`

Greedy-meshes the `.vox` and writes `.obj` + `.mtl` to `assets/voxels/kit_mesh/`:
per face direction, slice, build a 2D mask of visible faces, merge same-colour
cells into maximal rectangles. `BASE_VOXEL_SIZE / RES` keeps real-world size;
one material per palette entry used; **explicit normals**.

Run order: `python tools/generate_vox_kit.py` then `python tools/vox_to_mesh.py`.

## DETAIL levels

```text
0  flat    — masonry exists only as colour on a flat panel
1  relief  — stones stand one voxel proud of the mortar, with knocked
             corners, rounded silhouettes and recesses dug into their faces
2  plaster — a render skin over the masonry band, broken away in large
             patches so the stone shows through where it has fallen
```

An earlier version stacked chamfers, bulges, corner wear and pitting at once;
when it looked wrong there was no way to tell which effect caused it, and two
real bugs hid in that pile for three iterations. **Raise DETAIL one step at a
time and look at the result before going further.**

## Preview loop

`scenes/debug/vox_preview.tscn` (F6, or driven over `godot-mcp`):

- Reads `tools/vox_preview_target.json` — one line, so switching model needs no scene edit
- Accepts `.vox` (via `VoxImporter`) or any mesh Godot imports
- Neutral three-point lighting: the warm dungeon ambience hides form errors, which this scene exists to expose
- A 1.86 m character stood beside the model as a scale reference. That model
  is a copyrighted character and is being removed in alpha Phase 1; the
  reference must be replaced by a VoxelGen body
- Camera angles cycle on a timer (injected input was unreliable here)

## Scale reference

At 2.5 cm voxels, a 1.8 m human is **72 voxels** (the generated placeholders
are 18, a Minecraft player 32). At 18 voxels you get a silhouette; at 32 a
face in a few cubes; around 62 individual eyes, suggested fingers, distinct
armour pieces; past 100 the voxel look disappears.

Wall design in real units: 3.20 m square, 25 cm structural core, 5 cm mortar
joints (exaggerated for legibility; real 2 cm joints vanish on screen), stones
20–75 cm wide in courses 22–34 cm tall.

## Kit architecture: cubic blocks

Decided 2026-10-25: the kit is built from **4 m cubic blocks** carrying a
floor, a ceiling and zero to four walls.

**A block's side equals the ceiling height**, so a wall runs floor to ceiling
in one piece and every horizontal seam disappears.

**Why 4 m.** Game units are metres (`dungeon_player.gd`: `CAP_H := 1.8`) and
`room_instance.gd` sets `ROOM_SIZE := 24.0`, so a room is 24 m across,
thirteen times the player's height — which is why characters look tiny in
dungeon captures. The block side must divide 24: 4 m gives 6×6; 3.2 m does not
tile and, in the first-person view of the time (dropped on 2026-12-19 for
third person), put the ceiling under 1.5 m above the view.

**Six topologies** cover all sixteen wall combinations (rotation is free at
placement): 0 walls (interior), 1 (edge), 2 adjacent (corner), 2 opposite
(corridor), 3 (dead end), 4 (closet). Three castings each = **18 meshes per
dungeon type**, against ~300 for free-form modular pieces, with any room
outline still possible (even 7×4). Whole room shells were considered and
dropped: they froze room sizes for no saving.

**Remaining seams.** Floor and ceiling joins are everywhere but forgiving
(grazing angles, often dark). Wall-to-wall along a perimeter becomes a
one-dimensional problem that Wang tiles handle with few profiles. Vertical
seams vanish.

**Caution.** The `cell` in `dungeon_combat_cell_data.gd` and the `footprint`
in `room_instance.gd` are **whole 24 m rooms**, not blocks. The block is a
six-times-finer subdivision; state the relation between the two grids
explicitly or combat cell coordinates and patrol waypoints stop meaning the same thing.

## The three-stage pipeline (2026-10-26)

1. **Faces and props** — walls, floors, ceilings in several variants, plus
   decor props. The only authoring stage; the artistic effort goes here.
2. **Blocks** — faces assembled into 4 m cubic blocks, **each baked as a
   single mesh at build time** (one draw call, a closed volume for lightmap
   baking). Corner, corridor, ceiling-less blocks for stacking, etc.
3. **Dungeons** — the generator places blocks: procedural for random
   dungeons, **seeded** for fixed ones.

Two families of decor, split from stage 1: **static decor** (torch, crack,
rubble) is baked into the block at stage 2; **interactive or scripted
objects** (chest, lever, NPC) are placed at stage 3 so gameplay can address them.

Stage 2 output multiplies (≈ 72 baked blocks per dungeon type, ~20 MB), but it
is **output, not source**: the repository keeps the faces and the scripts and
regenerates blocks at build.

## Bugs found and fixed

- **Missing normals.** No `vn` lines, so Godot smoothed normals across hard
  90° edges and every voxel rendered as a cushion. Six axis normals fixed it at zero cost.
- **Inverted corner erosion.** The wear loop cut one layer at a stone's corner
  and `reach` layers toward its middle — the inverse of the intent.
- **Bites punching through.** Edge damage removed the mortar bed too,
  exposing the dark core. Stones now sit **on** the bed, so erosion reveals mortar, never core.
- **Invisible banding.** 32 shades over a 0.29 value range is 0.9% luminance
  per step, so spans of 1–2 steps changed nothing. Measure a variation's real
  amplitude before judging the render.

## The recurring design mistake

Five attempts failed the same way: **a regular, symmetric treatment applied
uniformly to every stone reads as manufacturing, not weathering** (perimeter
chamfers, centred pits, a raised boss, a rounding pass, a concentric edge
gradient). What works: effects whose intensity comes from a continuous
per-stone wear value (skewed toward fresh, raised near the base and the
wall's vertical edges), applied to a minority of stones, started from edges
and corners, dithered before quantising.

## The open tension: colour versus triangles

The greedy mesher merges by colour, so per-cell colour variation destroys merging:

| Wall state | Triangles |
| --- | --- |
| Flat, no colour variation | 488 |
| Relief, flat stone colours | 2,956 |
| + plaster damp dither | 10,636 |
| + stone gradient dither | 13,874 |

The way out is to **bake colour into a texture** and keep geometry at a few
hundred triangles — which also unlocks `LightmapGI` (it needs UV2 anyway).
VoxelGen's textured export (colours + AO in an atlas) does this.

## Related

- [Architecture Overview](../architecture.md) — current direction
- Voxel Terrain System (Notion page, not migrated) — superseded, kept in Notion for context
