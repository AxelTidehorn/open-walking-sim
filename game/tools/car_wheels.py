"""Finish a Meshy bake: cut wheel wells and store one reusable wheel at the origin."""
import math
import struct
from pathlib import Path

import numpy as np

# Rear and front axle z, hub x, rolling radius, tyre width (metres), spoke count.
AXLES = {
    "coupe":    (-1.20, 1.35, .741, .344, .222, 5),
    "estate00": (-1.25, 1.44, .836, .355, .228, 6),
    "estate90": (-1.18, 1.35, .750, .327, .202, 8),
    "hatch00":  (-1.21, 1.24, .777, .337, .202, 5),
    "sedan240": (-1.10, 1.39, .765, .354, .208, 10),
    "sedan90":  (-1.13, 1.29, .720, .326, .202, 6),
    "suv00":    (-1.35, 1.47, .774, .391, .244, 5),
}


def split(poly, normal, offset):
    """Split a convex polygon at a plane, preserving winding on both sides."""
    outside, inside = [], []
    a = poly[-1]
    da = a @ normal - offset
    for b in poly:
        db = b @ normal - offset
        if da * db < 0:
            cross = a + (b - a) * (da / (da - db))
            outside.append(cross)
            inside.append(cross)
        (outside if db > 0 else inside).append(b)
        a, da = b, db
    return outside, inside


def cut(tris, side, z, inner, radius, opening):
    # A polygonal arch with vertical sides down to the road. Keep whole triangles
    # outside the opening, splitting only those that actually cross the boundary.
    arc = np.linspace(0, math.pi, 15)
    planes = [([-side, 0, 0], -inner), ([0, 0, 1], z+opening), ([0, 0, -1], opening-z)]
    for a in (arc[:-1] + arc[1:]) / 2:
        y, u = math.sin(a), math.cos(a)
        planes.append(([0, y, u], radius*y + z*u + opening*math.cos(arc[1]/2)))
    normals, offsets = map(np.array, zip(*planes))
    keep = ((tris @ normals.T > offsets).all(axis=1)).any(axis=1)
    pieces = []
    for poly in tris[~keep]:
        for normal, offset in zip(normals, offsets):
            out, poly = split(poly, normal, offset)
            pieces.extend([out[0], out[i-1], out[i]] for i in range(2, len(out)))
            if len(poly) < 3:
                break
    if not pieces:
        return tris[keep]
    a, b, c = np.array(pieces).transpose(1, 0, 2)
    good = np.linalg.norm(np.cross(b-a, c-a), axis=1) > 1e-8
    return np.concatenate([tris[keep], np.array(pieces)[good]])


def band(dst, a, b):
    for i in range(1, len(a)):
        dst.extend([[a[i-1], a[i], b[i]], [a[i-1], b[i], b[i-1]]])


def liner(dst, side, z, inner, outer, radius, opening):
    # Dark backing and return inside the cut edge. The open bottom clears the road.
    def arch(x):
        return [(side*x, radius + opening*math.sin(a), z + opening*math.cos(a))
                for a in np.linspace(0, math.pi, 15)]
    back = arch(inner)
    band(dst, back, arch(outer))
    dst.extend([back[0], back[i-1], back[i]] for i in range(2, len(back)))


def wheel(radius, width, spokes):
    tyre, alloy = [], []
    half = width / 2

    def point(x, r, a):
        return x, radius*r*math.cos(a), radius*r*math.sin(a)

    def ring(x, r):
        return [point(x, r, a) for a in np.linspace(0, math.tau, 21)]

    band(tyre, ring(-half*.8, 1), ring(half*.8, 1))
    for side in (-1, 1):
        x = half * side
        band(tyre, ring(x*.8, 1), ring(x, .92))
        band(tyre, ring(x, .92), ring(x, .64))
        band(alloy, ring(x, .64), ring(x*.96, .56))
        face = ring(x*.96, .56)
        tyre.extend([face[0], face[i-1], face[i]] for i in range(2, len(face)-1))
        cap = ring(x*1.08, .20)
        alloy.extend([cap[0], cap[i-1], cap[i]] for i in range(2, len(cap)-1))
        for i in range(spokes):
            a = math.tau*i/spokes
            spread = 1.1/spokes
            band(alloy, [point(x*1.04, .15, a+s*.29) for s in (-1, 1)],
                 [point(x, .59, a+s*spread) for s in (-1, 1)])
    return tyre, alloy


def tidy(parts, model):
    # Local corrections to misclassified surfaces in the seven source bakes.
    def move(src, dst, mask):
        parts[dst] = np.concatenate([parts[dst], parts[src][mask]])
        parts[src] = parts[src][~mask]

    x, y, z = parts[2].mean(1).T
    if model == "suv00":  # blot in the rear window
        move(2, 1, (z < -2) & (y > 1.28) & (abs(x) < .24))
    elif model == "sedan90":  # fragmented strip on the rear doors
        move(2, 0, (abs(x) > .77) & (y > .54) & (y < .85) & (z > -1.32) & (z < 0))
    elif model == "coupe":  # mismatched vent and flecks by the windscreen
        vent = (abs(x) > .76) & (y > .62) & (y < .78) & (z > .65) & (z < 1)
        corner = (abs(x) > .71) & (z > 1.82) & (y > .51) & (y < .74)
        move(2, 0, vent | corner)
        x, y, z = parts[3].mean(1).T
        move(3, 0, ((z > .65) & (z < 1.07)) | ((abs(x) > .71) & (z > 1.82)))
    elif model == "estate00":  # restore the front door pull on the right
        pull = parts[2][(x < -.95) & (abs(z) < .14) & (abs(y-.91) < .04)]
        parts[2] = np.concatenate([parts[2], pull[:, ::-1] * [-1, 1, 1]])
    elif model == "sedan240":  # chrome triangles extending down the wings
        x, y, z = parts[3].mean(1).T
        move(3, 0, (abs(x) > .76) & (z > 1.85))
    elif model == "hatch00":  # replace the broken lenses with paired round lamps
        move(2, 0, (abs(x) > .79) & (y > .17) & (y < .45) & (abs(z) < .79))
        parts[2] = np.concatenate([parts[2], parts[6]])
        lenses = []
        for side in (-1, 1):
            for x in (.44, .635):
                face = [(side*(x+.088*math.cos(a)), .705+.088*math.sin(a), 1.905)
                        for a in np.linspace(0, math.tau, 13)]
                band(lenses, face, [(a, b, 1.847) for a, b, _ in face])
                lenses.extend([face[0], face[i-1], face[i]] for i in range(2, len(face)-1))
        parts[6] = np.array(lenses)


def finish(path):
    path = Path(path)
    if path.stem not in AXLES:
        return
    rear, front, track, radius, width, spokes = AXLES[path.stem]
    with path.open("rb") as f:
        parts = []
        for _ in range(7):
            count, = struct.unpack("<I", f.read(4))
            parts.append(np.fromfile(f, "<f4", count*3).reshape(-1, 3, 3))
        if f.read(1):
            raise ValueError("Expected a fresh seven-part bake")
    tidy(parts, path.stem)
    inner = track - width/2 - radius*.56  # clearance at full steering lock
    opening = radius + .056
    wells = []
    for z in (rear, front):
        for side in (-1, 1):
            for i in (0, 2, 3):
                parts[i] = cut(parts[i], side, z, inner, radius, opening)
            liner(wells, side, z, inner, track+width/2-.022, radius, opening)
    parts[2] = np.concatenate([parts[2], wells])
    with path.open("wb") as f:
        for tris in [*parts, *wheel(radius, width, spokes)]:
            f.write(struct.pack("<I", len(tris)*3))
            f.write(np.asarray(tris, dtype="<f4").tobytes())
        f.write(struct.pack("<4f", rear, front, track, radius))
