"""Even out a car's shading without moving a point: normals for the paint and the glass, appended to assets/<type>.car.

    python3 tools/car_smooth.py assets/*.car      (bake_car.py does it for a fresh bake; running it again gives the same file)

Meshy's panels are not quite flat: lit triangle by triangle, a door or a bonnet shows every one. Each triangle's normal is first averaged
with those of the neighbours that nearly agree with it, larger ones counting more, so a dented panel becomes flat or evenly curved; then
each corner takes the mean of the triangles round it on the same side of a crease. Edges sharper than CREASE stay edges.
"""
import struct
import sys
from pathlib import Path

import numpy as np

PARTS = 9  # B Gl K C Pl T H W R, then four floats of wheel places
SMOOTHED = (0, 1)  # B, Gl
ALIKE = 14.0  # degrees: how far apart two neighbours may lean and still be one panel with a dent
CREASE = 32.0  # degrees: a sharper edge is a real one
ROUNDS = 12
# Paint in the wrong place on a finished car: (box low, box high), and the part it belongs to (2: K) or None to take it away. Only
# triangles wholly inside the box move, and a second run finds none.
STRAYS = {"coupe": [((-.08, .70, 1.95), (.06, .78, 2.06), None),  # what was left of a badge on the bonnet: no badges (D-019)
                    ((-.70, .92, .70), (.45, .99, .86), 2)]}  # flecks of paint on the wipers


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def normals(tris):
    """One normal per corner, (n, 3, 3)."""
    n = len(tris)
    cross = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    area = np.linalg.norm(cross, axis=1) / 2
    longest = np.linalg.norm(tris - np.roll(tris, 1, axis=1), axis=2).max(axis=1)
    sliver = 2 * area < .006 * longest  # under 6 mm across: its own direction means nothing
    face = unit(cross)
    _, corner = np.unique(np.round(tris.reshape(-1, 3) * 500).astype(np.int64), axis=0, return_inverse=True)  # welded to 2 mm
    corner = corner.reshape(n, 3)
    at = {}
    for t, c in enumerate(corner):
        for v in set(c.tolist()):
            at.setdefault(v, []).append(t)
    near = [np.array(sorted({u for v in c.tolist() for u in at[v]})) for c in corner]
    for k in range(ROUNDS):
        away = [1 - face[near[t]] @ face[t] for t in range(n)]
        face = unit(np.array([(face[near[t]] * (area[near[t]] * (1. if sliver[t] and k < 3 else np.exp(-away[t] / (1 - np.cos(np.radians(ALIKE))))))[:, None]).sum(0) + face[t] * 1e-9 for t in range(n)]))
    out = np.empty((n, 3, 3))
    edge = unit(np.roll(tris, -1, axis=1) - tris)
    angle = np.arccos(np.clip(-(edge * np.roll(edge, 1, axis=1)).sum(2), -1, 1))
    for t, c in enumerate(corner):
        for i, v in enumerate(c):
            u = np.array(at[v])
            u = u[face[u] @ face[t] > np.cos(np.radians(CREASE))]
            w = np.array([angle[q][corner[q] == v].sum() for q in u]) * area[u]
            out[t, i] = (face[u] * w[:, None]).sum(0) if len(u) else face[t]
    return unit(np.where(np.linalg.norm(out, axis=2, keepdims=True) > 1e-12, out, face[:, None]))


def smooth(path):
    data = Path(path).read_bytes()
    at, parts = 0, []
    for _ in range(PARTS):
        n = struct.unpack_from("<I", data, at)[0]
        parts.append(np.frombuffer(data, "<f4", n * 3, at + 4).reshape(-1, 3, 3).astype(float))
        at += 4 + n * 12
    for low, high, part in STRAYS.get(Path(path).stem, []):
        stray = ((parts[0] >= low) & (parts[0] <= high)).all(axis=(1, 2))
        if part is not None:
            parts[part] = np.concatenate([parts[part], parts[0][stray]])
        parts[0] = parts[0][~stray]
        if stray.any():
            print(Path(path).stem, stray.sum(), "stray triangles of paint")
    lists = b"".join(struct.pack("<I", len(t) * 3) + t.astype("<f4").tobytes() for t in parts)
    Path(path).write_bytes(lists + data[at:at + 16] + b"".join(normals(parts[p]).astype("<f4").tobytes() for p in SMOOTHED))


if __name__ == "__main__":
    for name in sys.argv[1:]:
        smooth(name)
        print(name)
