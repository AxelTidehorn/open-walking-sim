"""Jönköpings stadspark, local metres before Y-up export."""

import json, sys
from pathlib import Path
from math import cos, sin, pi, atan2, hypot
import shapely as sh
import trimesh as tm

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root.parent / "waterfront"))
from places import (
    b,
    box,
    beam,
    post,
    face,
    lump,
    tree,
    group,
    save,
    paint,
    r,
    masonry,
    stonebox,
)

from schools import sign
from places import reeds

data = json.loads((root / "map.json").read_text())
ways = data["ways"]
paint("logs", (78, 62, 54), True)
paint("sun", (108, 86, 71), True)
paint("barn", (148, 60, 44), True)
paint("sod", (108, 114, 48), False, 0.68)
paint("pond", (66, 72, 56), False, 0, 0.19)
paint("green", (51, 101, 70), True)
masonry("pantile", [153, 87, 56], 9, 7, 0.54)
masonry("clay", [147, 86, 67], 8, 24, 1.42)
district = tm.Scene()


def export(name, i, angle, center=None):
    p = sh.Polygon(ways[str(i)])
    x, y = center or p.centroid.coords[0]
    mat = tm.transformations.rotation_matrix(angle, [0, 0, 1])
    mat[:3, 3] = [x, y, 0]
    for node in b.scene.graph.nodes_geometry:
        a, k = b.scene.graph[node]
        district.add_geometry(
            b.scene.geometry[k].copy(), node_name=name + "_" + node, transform=mat @ a
        )
    save(name)


def surface(p, m, z):
    for tri in sh.get_parts(sh.constrained_delaunay_triangles(p)):
        if tri.area > 1e-5:
            face(
                m,
                [
                    (x, y, z)
                    for x, y in list(sh.orient_polygons(tri).exterior.coords)[:3]
                ],
                3,
            )


sides = (-1, 1)


def yard(w, d, access=2):
    surface(sh.box(-w, -d, w, d).buffer(1.3), "grass", -0.032)
    if access:
        surface(
            sh.LineString([(0, -d - 1.2), (0, -d * 0.36)]).buffer(access / 2),
            "rut",
            -0.012,
        )
    for i in range(90):
        x, y = r(-w, w), r(-d, d)
        if abs(x) < w * 0.72:
            continue
        lump("sage" if i % 3 else "leaf", x, y, -0.04, 0.18, 0.12, r(0.07, 0.22))
    group("Ground")


def roof(x, y, w, d, e, h, mat, across=False, trim="logs"):
    def pt(u, v, z):
        return (x + v, y + u, z) if across else (x + u, y + v, z)

    a = w / 2
    for s in sides:
        beam(
            mat,
            pt(0, 0, e + h),
            pt(s * (a + 0.28), 0, e - 0.28 * h / a),
            d + 0.58,
            0.18,
        )
        beam(
            trim,
            pt(s * (a + 0.25), -d / 2 - 0.31, e - 0.28 * h / a),
            pt(s * (a + 0.25), d / 2 + 0.31, e - 0.28 * h / a),
            0.13,
            0.19,
        )
        v = s * d / 2
        tri = [pt(-a, v, e), pt(a, v, e), pt(0, v, e + h)]
        face(
            "clay" if mat == "iron" else trim,
            tri[::-1] if (s > 0) != across else tri,
            2,
        )
        for t in sides:
            beam(
                trim,
                pt(0, v + s * 0.31, e + h + 0.04),
                pt(t * (a + 0.36), v + s * 0.31, e - 0.36 * h / a),
                0.095,
                0.22,
            )
        if mat == "sod":
            for i in range(int(d * 17)):
                u = r(0.1, a + 0.17)
                lump(
                    "lichen" if i % 3 else "sage",
                    *pt(s * u, r(-d / 2, d / 2), e + h * (1 - u / a) + 0.09),
                    0.17,
                    0.16,
                    0.085
                )
        if mat == "pantile":
            for i in range(41):
                v = d * (i / 40 - 0.5)
                beam(
                    "tile",
                    pt(0, v, e + h + 0.11),
                    pt(s * (a + 0.28), v, e - 0.28 * h / a + 0.11),
                    0.072,
                    0.048,
                )
    beam(
        trim,
        pt(0, -d / 2 - 0.37, e + h + 0.11),
        pt(0, d / 2 + 0.37, e + h + 0.11),
        0.14,
        0.12,
    )


def cabin(x, w, d, z, e, h, red=False, mat="sod"):
    if z > 0.5:
        for s in sides:
            box("logs", x, s * (d / 2 - 0.32), z - 0.10, w + 0.05, 0.32, 0.22)
            box("logs", x + s * (w / 2 - 0.35), 0, z - 0.21, 0.29, d, 0.24)
    m = "red" if red else "logs"
    box(m, x, 0, (z + e) / 2, w - 0.1, d - 0.1, e - z)
    n = round((e - z) / 0.212)
    dz = (e - z) / n
    for s in sides:
        for i in range(n):
            col = (
                ("damp" if red else "iron")
                if i == 0
                else (("barn" if red else "sun") if r(0, 1) < 0.25 else m)
            )
            mid = z + (i + 0.5) * dz
            box(col, x, s * (d / 2 - 0.05), mid, w + 0.28 * (i % 2), 0.15, dz - 0.012)
            box(
                col,
                x + s * (w / 2 - 0.05),
                0,
                mid,
                0.15,
                d + 0.28 * ((i + 1) % 2),
                dz - 0.012,
            )
            if i % 2:
                box(
                    "wood" if not red else "damp",
                    x + r(-0.42, 0.42) * w,
                    s * (d / 2 + 0.026),
                    mid,
                    r(0.08, 0.51),
                    0.008,
                    0.014,
                )
        for f in sides:
            if z < 0.5:
                for j in range(4):
                    lump(
                        "stone",
                        x + f * (w / 2 - 0.25) * j / 3,
                        s * (d / 2 - 0.19),
                        0.1,
                        0.42,
                        0.3,
                        z,
                    )
            else:
                box(
                    "logs",
                    x + f * (w / 2 - 0.35),
                    s * (d / 2 - 0.32),
                    z / 2,
                    0.32,
                    0.32,
                    z,
                )
            if red and w > 6:
                box(
                    "barn",
                    x + f * (w / 2 - 0.07),
                    s * (d / 2 - 0.07),
                    (e + z) / 2,
                    0.23,
                    0.24,
                    e - z + 0.04,
                )
    roof(x, 0, d, w, e, h, mat, True, m)


def hatch(x, y, z, w, h, m="iron", bars=False):
    box("soot", x, y, z, w + 0.14, 0.12, h + 0.14)
    for j in range(9):
        box(m, x + w * ((j + 0.5) / 9 - 0.5), y - 0.079, z, w / 9 - 0.008, 0.056, h)
    if bars:
        for j in [-1, 0, 1]:
            box("iron", x + w * j / 3, y - 0.13, z, 0.031, 0.053, h)
        box("iron", x, y - 0.13, z, w, 0.05, 0.034)
    else:
        for s in sides:
            box("soot", x, y - 0.14, z + h * s * 0.4, w, 0.048, 0.077)
        beam(
            "soot",
            (x - w * 0.46, y - 0.14, z - h * 0.38),
            (x + w * 0.46, y - 0.14, z + h * 0.38),
            0.052,
            0.09,
        )


def cottage():
    yard(14, 7)
    for x, w, d, e, h in [
        (-6.5, 5.6, 4.6, 3.55, 1.98),
        (0, 7.4, 4.45, 2.13, 1.22),
        (6.5, 5.6, 6.32, 3.55, 2.05),
    ]:
        cabin(x, w, d, 0.29, e, h)
        hatch(x, -d / 2 - 0.05, 1.66, 0.92, 0.72, "glass", True)
        if x:
            hatch(x - 1.71, -d / 2 - 0.06, 1.32, 1.14, 1.94)
            box("stone", x - 1.71, -d / 2 - 0.38, 0.14, 1.52, 0.62, 0.27)
    for x in [-3.02, 3.02]:
        box("lime", x, -0.34, 4.26, 0.78, 0.85, 3.46)
        box("stone", x, -0.34, 6, 0.94, 0.98, 0.14)
        box("iron", x, -0.34, 6.08, 0.57, 0.53, 0.05)
    for i in range(38):
        x = r(-3.64, 3.64)
        if abs(x) > 1:
            lump("leaf", x, r(-3, -2.36), 0.24, 0.42, 0.42, r(0.22, 0.68))
    group("Sjoaryd")
    export("Ryggasstugan", 1116626386, atan2(12.08, 4.92))


def stores():
    yard(8, 8)
    cabin(0, 8.14, 7.76, 0.92, 6.15, 2.41, True, "pantile")
    for s in sides:
        hatch(s * 2.39, -3.95, 2.32, 0.93, 0.92, "glass", True)
        for y in [-1.97, 1.97]:
            for z in [2.26, 4.84]:
                box("iron", s * 4.12, y, z, 0.11, 0.93, 1)
                for j in [-1, 0, 1]:
                    box("soot", s * 4.2, y + j * 0.27, z, 0.06, 0.06, 1)
        hatch(s * 0.56, -3.96, 2.13, 1.1, 2.28)
    hatch(0, -3.95, 4.75, 1.9, 2.65)
    for i in range(20):
        box(
            "wood",
            0,
            -4.04 - i * 0.145,
            0.91 - i * 0.045,
            2.32,
            0.14,
            0.088,
            roll=0.295,
        )
    for s in sides:
        beam("logs", (s * 0.96, -3.9, 0.8), (s * 0.96, -6.84, 0), 0.14)
    group("RampAndStore")
    export("Trossboden", 184344020, atan2(-3.72, 6.83))
    yard(8, 8)
    cabin(0, 7.64, 7.56, 0.36, 5.8, 2.74, True, "wood")
    for x in [-2.4, 2.4]:
        hatch(x, -3.83, 4.65, 0.72, 0.69, "glass", True)
    for s in sides:
        for z in [4.1, 6.6]:
            box("iron", s * 3.89, 0, z, 0.12, 0.87, 0.54)
        hatch(s * 0.74, -3.85, 1.65, 1.24, 2.38)
        for y in [-6, -4]:
            box("logs", s * 2, y, 1.54, 0.18, 0.18, 2.83)
            beam("logs", (s * 2, y, 2.21), (s * 1.35, y, 2.91), 0.11)
        box("pine", s * 2, -5, 1.21, 0.11, 2, 0.1)
    box("logs", 0, -4.97, 0.23, 4.45, 2.56, 0.46)
    roof(0, -5, 4.22, 2.45, 2.93, 1.54, "wood")
    for i in range(2):
        box("wood", 0, -6.4 - i * 0.32, 0.23 - i * 0.15, 4.12, 0.33, 0.15)
    group("PorchAndGranary")
    export("Sockenmagasinet", 184344021, atan2(-4.15, 6.41) + pi / 2)
    yard(6, 5, 0)
    for s in sides:
        box("logs", 0, s * 1.64, 0.77, 4.85, 0.3, 0.28)
    cabin(0, 4.86, 4.52, 0.91, 3.23, 1.67, True, "wood")
    hatch(0, -2.33, 1.98, 1.12, 1.96, "barn")
    for x in [-4.3, -2.6]:
        for s in sides:
            beam("wood", (x, -3.4 + s * 0.77, 0), (x, -3.4 - s * 0.24, 0.78), 0.12)
        box("logs", x, -3.4, 0.33, 0.1, 2, 0.12)
    for y, z, d in [(-3.4, 0.82, 0.83), (-4.26, 0.44, 0.33), (-2.54, 0.44, 0.33)]:
        box("wood", -3.45, y, z, 2.56, d, 0.09)
    group("RaisedStoreAndTable")
    export("Loftboden", 1116626385, atan2(-1.79, 4.52))


def mill():
    yard(9, 8, 0)
    cabin(0, 6.3, 4.78, 0.24, 2.85, 1.35)
    hatch(1.71, -2.45, 1.3, 1.16, 2)

    def wheel(x, i, rad):
        a = i * pi / 12
        return (x, -0.33 + rad * cos(a), 1.49 + rad * sin(a))

    for s in sides:
        x = -4.14 + s * 0.48
        for i in range(24):
            beam("logs", wheel(x, i, 1.31), wheel(x, i + 1, 1.31), 0.14, 0.16)
            if i % 3 == 0:
                beam("pine", wheel(x, i, 0), wheel(x, i, 1.32), 0.15)
            if s > 0:
                box("sun", *wheel(-4.14, i, 1.33), 1.12, 0.25, 0.06, roll=i * pi / 12)
    beam("logs", (-5.43, -0.33, 1.49), (-3, -0.33, 1.49), 0.25)
    for x in [-5.13, -3.39]:
        box("pine", x, -0.33, 0.68, 0.21, 0.23, 1.36)
        for s in sides:
            beam("logs", (x, -0.33, 1.3), (x, -0.33 + s * 1.14, 0), 0.12)
    surface(
        sh.Polygon(
            [
                (-8, -8),
                (-7, -3.4),
                (-4.67, -3.38),
                (-4.6, -1.47),
                (-3.66, -1.47),
                (-3.6, -3.6),
                (1, -3.8),
                (3, -5),
                (4, -8),
            ]
        ),
        "pond",
        0.021,
    )
    for x in [-4.78, -3.52]:
        box("logs", x, -2.78, 0.26, 0.13, 3.32, 0.56)
    for y in [-2, -2.95, -3.84]:
        box("wood", -4.15, y, 0.55, 1.52, 0.092, 0.084)
    for i in range(34):
        x = r(-7, 1)
        if abs(x + 4.14) > 0.8:
            lump("stone", x, -3.46 - 0.052 * x, 0.09, 0.36, 0.33, 0.23)
        if x > 0:
            reeds(x + 1, -4, 0.04, 0.57)
    for i in range(8):
        x = -7 + i * 2
        for s in sides:
            post("wood", x, 4 + s * 0.12, 0, 1.48, 0.06)
        if i < 7:
            for j in range(6):
                beam("sun", (x, 4, 0.09 + j * 0.13), (x + 2, 4, 0.48 + j * 0.13), 0.082)
    group("FlumeAndWheel")
    export("Traddrageriet", 1116626380, atan2(-1.93, 6.04) + pi)


def museum():
    yard(9, 15)
    for w, d, y, e, h in [(8, 17, 1.9, 5.1, 3.59), (6.1, 3.85, -8.51, 4.56, 2.76)]:
        stonebox("stone", 0, y, 0.31, w + 0.1, d + 0.06, 0.62, 2)
        stonebox("clay", 0, y, e / 2 + 0.29, w, d, e - 0.58, 2)
        stonebox("clay", 0, y, e - 0.14, w + 0.21, d + 0.14, 0.29, 2)
        roof(0, y, w, d, e, h, "iron", False, "soot")
        for s in sides:
            post("iron", s * (w / 2 + 0.12), y - d / 2 + 0.24, 0.16, e - 0.23, 0.059)
            for j in range(6):
                lump(
                    "basalt",
                    s * (w / 2 + 0.04),
                    y - d / 2 + 0.33,
                    0.44,
                    0.08,
                    0.19,
                    r(0.1, 0.38),
                )
    for s in sides:
        for i in range(6):
            y = -5 + 2.7 * i
            box("glass", 4.03 * s, y, 2.74, 0.13, 1.11, 2.14)
            for j in [-1, 0, 1]:
                box("trim", 4.12 * s, y + j * 0.54, 2.74, 0.09, 0.056, 2.17)
                box("trim", 4.12 * s, y, 2.74 + j * 1.05, 0.08, 1.17, 0.063)
            box("clay", 4.11 * s, y, 3.99, 0.23, 1.39, 0.31)
            box("stone", 4.16 * s, y, 1.61, 0.38, 1.38, 0.096)
    for x, y, z, w, h in [
        (-1.04, -10.48, 1.86, 1.5, 2.62),
        (1.6, -10.48, 2.4, 0.95, 1.49),
    ]:
        hatch(x, y, z, w, h, "green" if x == -1.04 else "glass", True)
        for i in range(-6, 7):
            u = i / 6
            box(
                "clay",
                x + u * (w / 2 + 0.08),
                y - 0.11,
                z + h / 2 + 0.24 - 0.13 * u * u,
                (w + 0.18) / 13 - 0.004,
                0.17,
                0.35,
                pitch=u * 0.34,
            )
        if x == -1.04:
            box("iron", x + 0.49, y - 0.23, 1.66, 0.25, 0.12, 0.059)
        else:
            box("green", x, y - 0.11, z - h / 2 - 0.075, w + 0.26, 0.33, 0.11)
    for s in sides:
        box("glass", s * 3.09, -8.16, 2.52, 0.11, 0.84, 1.58)
        for j in [-1, 0, 1]:
            box("green", s * 3.16, -8.16 + 0.42 * j, 2.52, 0.09, 0.052, 1.62)
            box("green", s * 3.16, -8.16, 2.52 + 0.78 * j, 0.09, 0.92, 0.058)
        box("stone", s * 3.19, -8.16, 1.68, 0.34, 1.1, 0.08)
    sign("FÅGELMUSEET", 0, -10.49, 4.09, 4.76, "green")
    for s in sides:
        x = -1.04 + s * 1.41
        stonebox("clay", x, -11.72, 0.69, 0.34, 2.6, 1.38, 2)
        box("stone", x, -11.72, 1.41, 0.4, 2.67, 0.1)
    for i in range(4):
        box(
            "stone",
            -1.04,
            -10.8 - i * 0.44,
            0.27 - i * 0.075,
            2.52,
            0.64,
            0.54 - 0.15 * i,
        )
    beam("wood", (-1.86, -11.04, 0.59), (-1.86, -14.3, 0.04), 0.82, 0.085)
    group("BrickMuseum")
    export("Fagelmuseet", 158684627, pi + atan2(1.55, 7.76))


def grounds():
    rect = sh.box(-1544, 55, -1188, 210)
    surface(rect, "grass", -0.055)
    blocked = [sh.Polygon(p).buffer(10) for p in ways.values()]
    tracks = {}
    for i, k, p in data["paths"]:
        m, width = {
            "stream": ("pond", 0.49),
            "residential": ("tar", 3),
            "unclassified": ("tar", 3),
            "steps": ("stone", 1),
            "path": ("rut", 0.61),
        }.get(k, ("gravel", 1.18))
        poly = sh.LineString(p).buffer(width, quad_segs=2).intersection(rect)
        tracks.setdefault(m, []).append(poly)
        blocked.append(poly.buffer(2))
    for j, (m, polys) in enumerate(tracks.items()):
        surface(sh.union_all(polys).simplify(0.025), m, -0.009 + j * 0.004)
    mask = sh.union_all(blocked)
    for i in range(192):
        x, y = r(-1539, -1193), r(60, 205)
        if not mask.covers(sh.Point(x, y)):
            tree(x, y, -0.06, r(5, 13), i % 4 == 0)
    group("Park")
    for node in b.scene.graph.nodes_geometry:
        a, k = b.scene.graph[node]
        district.add_geometry(b.scene.geometry[k], node_name=node, transform=a)
    district.apply_transform(tm.transformations.rotation_matrix(-pi / 2, [1, 0, 0]))
    district.export("Stadsparken.glb")


if __name__ == "__main__":
    cottage()
    stores()
    mill()
    museum()
    grounds()
