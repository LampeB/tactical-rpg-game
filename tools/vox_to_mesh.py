"""
Convert a voxel grid to an optimised triangle mesh (.obj + .mtl), offline.

Why offline
-----------
Greedy meshing was expensive in this project because vox_importer.gd ran it in
GDScript, at runtime, on every spawn. Run once at build time in Python it costs
nothing, and the engine then loads an ordinary mesh asset with UVs, materials
and lightmap support — none of which a runtime-built ArrayMesh gives us.

The merge itself is the standard greedy algorithm: for each of the six face
directions, slice the volume, build a 2D mask of visible faces, and merge
same-colour cells into the largest rectangles that fit.

Usage:
    python tools/vox_to_mesh.py                # converts the kit
    python tools/vox_to_mesh.py --compare      # also prints the naive count
"""
import os
import sys

## World units per voxel at RES=1. The kit's RES divides this, so a piece keeps
## its real-world size whatever grid resolution it was authored at.
BASE_VOXEL_SIZE = 0.1


def naive_face_count(voxels):
    """Faces a per-voxel mesher emits: one quad per exposed voxel face."""
    dirs = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
    total = 0
    for (x, y, z) in voxels:
        for dx, dy, dz in dirs:
            if (x + dx, y + dy, z + dz) not in voxels:
                total += 1
    return total


def greedy_quads(voxels):
    """Merge exposed voxel faces into the largest same-colour rectangles.

    Returns a list of (corners, colour_index) where corners is four (x, y, z)
    tuples in voxel units, wound counter-clockwise seen from outside.
    """
    if not voxels:
        return []

    keys = list(voxels.keys())
    lo = [min(k[i] for k in keys) for i in range(3)]
    hi = [max(k[i] for k in keys) for i in range(3)]
    dims = [hi[i] - lo[i] + 1 for i in range(3)]

    quads = []

    for d in range(3):
        u = (d + 1) % 3
        v = (d + 2) % 3

        for sign in (1, -1):
            for slice_i in range(dims[d]):
                # Mask of faces visible in this direction, on this slice.
                mask = {}
                for i in range(dims[u]):
                    for j in range(dims[v]):
                        pos = [0, 0, 0]
                        pos[d] = lo[d] + slice_i
                        pos[u] = lo[u] + i
                        pos[v] = lo[v] + j
                        colour = voxels.get(tuple(pos))
                        if colour is None:
                            continue
                        nb = list(pos)
                        nb[d] += sign
                        if tuple(nb) in voxels:
                            continue        # hidden by a neighbour
                        mask[(i, j)] = colour

                # Greedy rectangle merge over the mask.
                used = set()
                for j in range(dims[v]):
                    for i in range(dims[u]):
                        if (i, j) in used or (i, j) not in mask:
                            continue
                        colour = mask[(i, j)]

                        # Grow along u while the colour holds.
                        w = 1
                        while (i + w, j) in mask and (i + w, j) not in used \
                                and mask[(i + w, j)] == colour:
                            w += 1

                        # Grow along v while a whole row of width w holds.
                        h = 1
                        while True:
                            row_ok = True
                            for k in range(w):
                                cell = (i + k, j + h)
                                if cell not in mask or cell in used or mask[cell] != colour:
                                    row_ok = False
                                    break
                            if not row_ok:
                                break
                            h += 1

                        for jj in range(h):
                            for ii in range(w):
                                used.add((i + ii, j + jj))

                        quads.append(_corners(d, u, v, sign, lo, slice_i, i, j, w, h) + (colour,))

    return quads


def _corners(d, u, v, sign, lo, slice_i, i, j, w, h):
    """Build the four 3D corners of one merged rectangle."""
    # The face plane sits on the far side of the voxel when facing +.
    plane = lo[d] + slice_i + (1 if sign > 0 else 0)

    def pt(du, dv):
        p = [0, 0, 0]
        p[d] = plane
        p[u] = lo[u] + i + du
        p[v] = lo[v] + j + dv
        return tuple(p)

    corners = [pt(0, 0), pt(w, 0), pt(w, h), pt(0, h)]
    if sign < 0:
        corners.reverse()           # keep the normal pointing outward
    return (corners,)


def _quad_normal(corners):
    """Unit normal of an axis-aligned quad, as integers.

    Written explicitly into the .obj because Godot's importer otherwise
    generates its own and smooths them across the hard 90-degree edges — the
    voxels come out looking like rounded cushions instead of blocks. It does
    not show while everything is coplanar; it is glaring the moment there is
    any relief.
    """
    a, b, c = corners[0], corners[1], corners[2]
    u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
    n = (
        u[1] * v[2] - u[2] * v[1],
        u[2] * v[0] - u[0] * v[2],
        u[0] * v[1] - u[1] * v[0],
    )
    scale = max(abs(n[0]), abs(n[1]), abs(n[2])) or 1
    return (n[0] // scale, n[1] // scale, n[2] // scale)


def write_obj(path, quads, palette, voxel_size=BASE_VOXEL_SIZE):
    """Write .obj + .mtl. One material per palette entry actually used."""
    mtl_path = os.path.splitext(path)[0] + ".mtl"
    used_colours = sorted({q[1] for q in quads})

    with open(mtl_path, "w", encoding="utf-8") as f:
        for c in used_colours:
            r, g, b, _a = palette[c]
            f.write(f"newmtl voxmat_{c}\n")
            f.write(f"Kd {r:.4f} {g:.4f} {b:.4f}\n")
            f.write("Ks 0.0000 0.0000 0.0000\n")
            f.write("illum 1\n\n")

    # Deduplicate vertices so shared corners are written once.
    verts = {}
    order = []

    def vid(p):
        if p not in verts:
            verts[p] = len(order) + 1      # .obj indices are 1-based
            order.append(p)
        return verts[p]

    normals = {}
    norder = []

    def nid(n):
        if n not in normals:
            normals[n] = len(norder) + 1
            norder.append(n)
        return normals[n]

    by_colour = {}
    for corners, colour in quads:
        ids = [vid(p) for p in corners]
        by_colour.setdefault(colour, []).append((ids, nid(_quad_normal(corners))))

    with open(path, "w", encoding="utf-8") as f:
        f.write(f"mtllib {os.path.basename(mtl_path)}\n")
        for (x, y, z) in order:
            f.write(f"v {x * voxel_size:.4f} {y * voxel_size:.4f} {z * voxel_size:.4f}\n")
        for (nx, ny, nz) in norder:
            f.write(f"vn {nx:.1f} {ny:.1f} {nz:.1f}\n")
        for colour in sorted(by_colour):
            f.write(f"usemtl voxmat_{colour}\n")
            for ids, n in by_colour[colour]:
                a, b, c, dd = ids
                # Two triangles per quad, each carrying the quad's flat normal.
                f.write(f"f {a}//{n} {b}//{n} {c}//{n}\n")
                f.write(f"f {a}//{n} {c}//{n} {dd}//{n}\n")

    return len(order), sum(len(v) for v in by_colour.values())


def main():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from generate_vox_kit import PIECES, PALETTE, KIT_DIR, RES

    # A finer grid must not make the piece physically bigger.
    voxel_size = BASE_VOXEL_SIZE / RES

    out_dir = os.path.join(os.path.dirname(KIT_DIR), "kit_mesh")
    os.makedirs(out_dir, exist_ok=True)

    for name, builder in PIECES.items():
        voxels = builder()
        naive = naive_face_count(voxels)
        quads = greedy_quads(voxels)
        path = os.path.join(out_dir, f"{name}.obj")
        nverts, nquads = write_obj(path, quads, PALETTE, voxel_size)

        naive_tris = naive * 2
        greedy_tris = nquads * 2
        factor = naive_tris / greedy_tris if greedy_tris else 0

        print(f"\n{name}")
        print(f"  voxels            : {len(voxels)}")
        print(f"  naif   : {naive:>6} faces -> {naive_tris:>6} triangles")
        print(f"  greedy : {nquads:>6} quads -> {greedy_tris:>6} triangles   ({nverts} vertices)")
        print(f"  gain              : {factor:.0f}x moins de triangles")
        print(f"  -> {path}")


if __name__ == "__main__":
    main()
