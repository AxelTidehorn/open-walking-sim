"""Öster. Standalone models face -Y. The assembled district follows Munksjön's XY frame."""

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

ways = json.loads((root / "map.json").read_text())["ways"]
paint("pinklime", (169, 81, 61))
paint("redlime", (167, 72, 48))
paint("yellow", (223, 165, 73))
paint("ivory", (216, 195, 161))
paint("oakdoor", (55, 43, 33), True)
paint("metal", (56, 63, 59))
paint("reflect", (113, 141, 150), False, 0, 0.24)
paint("brass", (183, 141, 63))
masonry("sandblocks", [176, 155, 128], 4, 6, 0.83)
masonry("tiles", [143, 65, 41], 10, 10, 0.5)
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


def ringroof(x, y, w, d, sections, mat):
    for (z, l), (h, u) in zip(sections, sections[1:]):

        def ring(z, k):
            return [
                (x + s * (w / 2 - k), y + t * (d / 2 - k), z)
                for s, t in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
            ]

        bottom, top = ring(z, l), ring(h, u)
        for j in range(4):
            face(mat, [bottom[j - 1], bottom[j], top[j], top[j - 1]], 2.25)
    box(mat, x, y, h, w - 2 * u, d - 2 * u, 0.085)


def window(x, y, z, w, h, m="oakdoor", cols=2, rows=3, arc=0):
    y -= 0.054
    box("glass", x, y, z + h / 2, w, 0.115, h)
    for j in range(cols + 1):
        box(m, x - w / 2 + j * w / cols, y - 0.079, z + h / 2, 0.055, 0.077, h)
    for j in range(rows + 1):
        box(m, x, y - 0.099, z + h * j / rows, w + 0.08, 0.042, 0.053)
    if arc:

        def pt(j):
            return (
                x + w * 0.5 * cos(pi * j / 12),
                y - 0.09,
                z + h + arc * sin(pi * j / 12),
            )

        for j in range(12):
            face("glass", [(x, y - 0.09, z + h), pt(j), pt(j + 1)])
            beam(m, pt(j), pt(j + 1), 0.072)
        box(m, x, y - 0.128, z + h + arc / 2, 0.047, 0.05, arc)
    box("stone", x, y - 0.061, z - 0.069, w + 0.19, 0.24, 0.097)
    for s in [-1, 1]:
        k = r(0.06, 0.3)
        box("stone", x + s * w * 0.47, y + 0.044, z - 0.105 - k / 2, 0.037, 0.023, k)


def sides(w, d, heights, cols):
    for s in [-1, 1]:
        for z, h in heights:
            for j in range(cols):
                y = (j - (cols - 1) / 2) * (d - 2) / cols
                box("glass", s * w / 2, y, z, 0.16, 1.43, h)
                box("metal", s * (w / 2 + 0.1), y, z, 0.07, 0.07, h)
                for k in [-1, 0, 1]:
                    box(
                        "metal",
                        s * (w / 2 + 0.1),
                        y,
                        z + k * h * 0.47,
                        0.065,
                        1.49,
                        0.082,
                    )
            if s < 0:
                continue
            for j in range(round(w / 3.6)):
                x = (j - (round(w / 3.6) - 1) / 2) * 3.49
                box("glass", x, d / 2, z, 1.42, 0.16, h)
                box("metal", x, d / 2 + 0.08, z, 0.07, 0.092, h)
                box("metal", x, d / 2 + 0.087, z, 1.46, 0.092, 0.068)
        for t in [-1, 1]:
            post(
                "soot",
                s * (w / 2 - 0.23),
                t * (d / 2 + 0.09),
                0.12,
                max(z + h for z, h in heights),
                0.078,
            )


def entrance(y, z, m):
    box(m, 0, y - 0.06, z + 1.23, 1.85, 0.21, 2.46)
    for i in range(12):

        def pt(j):
            return (
                0.92 * cos(j * pi / 12),
                y - 0.154,
                z + 2.46 + 0.87 * sin(j * pi / 12),
            )

        face(m, [(0, y - 0.154, z + 2.46), pt(i), pt(i + 1)])
        beam("sand", pt(i), pt(i + 1), 0.14)
    for x in [-0.44, 0.44]:
        for v in [0.6, 1.73]:
            box("iron", x, y - 0.172, z + v, 0.7, 0.046, 0.91)
        box("brass", x * 0.35, y - 0.22, z + 1.08, 0.063, 0.089, 0.29)


def hall():
    w, d = 19.56, 13.76
    y = -d / 2
    box("pinklime", 0, 0, 6.51, w, d, 13)
    box("stone", 0, 0, 0.25, w + 0.16, d + 0.16, 0.5)
    sides(w, d, [(2.24, 1.65), (6.81, 2.66), (10.87, 1.81)], 3)
    for i in range(-2, 3):
        x = 3.38 * i
        for z, h in [(1.37, 1.62), (5.49, 2.57), (10.11, 1.69)]:
            if not i and z < 2:
                continue
            window(x, y, z, 1.31, h, rows=4 if h > 2 else 3)
            if z < 2:
                for s in [-1, 1]:
                    box("ivory", x + s * 0.781, y - 0.09, z + 0.81, 0.206, 0.21, 1.998)
                for v in [z - 0.14, z + h + 0.12]:
                    box("ivory", x, y - 0.09, v, 1.75, 0.21, 0.217)
    for s in [-1, 1]:
        for x in [1.71, 5.04, 8.52, 9.43]:
            box("ivory", s * x, y - 0.13, 6.63, 0.88 if x < 9 else 0.69, 0.31, 12.88)
        box("ivory", s * 9.5, 0, 6.62, 0.65, d + 0.075, 12.94)
    for z, l, h in [
        (4.17, 0.23, 0.31),
        (12.63, 0.23, 0.51),
        (13, 0.55, 0.39),
        (13.28, 0.88, 0.18),
    ]:
        box("ivory", 0, 0, z, w + l, d + l, h)
    box("sandblocks", 0, y - 0.168, 2.26, 2.66, 0.35, 4.22)
    entrance(y - 0.38, 0.28, "oakdoor")
    for j in range(2):
        box(
            "granite",
            0,
            y - 0.7 + j * 0.24,
            0.07 + j * 0.07,
            2.58,
            0.44,
            0.14 + j * 0.14,
        )
    for s in [-1, 1]:
        beam("ivory", (0, y - 0.47, 5.13), (s * 1.52, y - 0.47, 4.33), 0.24)
    box("brass", 0, y - 0.122, 9.09, 1.15, 0.22, 1.53)
    box("blue", 0, y - 0.251, 9.09, 0.92, 0.08, 1.3)
    for v in [-0.29, 0, 0.29]:
        box("brass", v, y - 0.31, 9.18, 0.081, 0.047, 0.57)
    group("TownHall")
    ringroof(0, 0, 20.43, 14.61, [(13.39, 0), (13.76, 0.46), (16.96, 4.09)], "tiles")
    box("metal", 0, -5.62, 14.38, 2.65, 3.38, 2.04)
    window(0, -7.33, 13.62, 1.19, 1.22, "metal", 2, 2, 0.29)
    for s in [-1, 1]:
        face(
            "metal",
            [(0, -7.34, 16.18), (s * 2.35, -7.34, 13.41), (0, -7.34, 13.41)][
                :: 1 if s < 0 else -1
            ],
        )
        beam("iron", (0, -7.38, 16.2), (s * 2.35, -7.38, 13.39), 0.104)
        box("coal", s * 3.1, 0.09, 17.35, 0.72, 0.82, 1.21)
        box("iron", s * 3.1, 0.09, 18, 0.91, 1, 0.14)
    post("zinc", 0, -7.16, 15.28, 5.89, 0.046)
    for j in range(12):

        def fl(k, h):
            return k * 0.207, -7.16 + 0.19 * sin(k * 0.76), h - 0.022 * k

        for h, col in [(20.99, "roof"), (20.64, "sun"), (20.29, "roof")]:
            p = [fl(j, h), fl(j + 1, h), fl(j + 1, h - 0.35), fl(j, h - 0.35)]
            face(col, p)
            face(col, p[::-1])
    group("TiledRoof")
    export("GamlaRadhuset", 531222943, atan2(19.03, 4.55))


def archive():
    y = -7.49
    box("yellow", 0, 0, 5.66, 35.6, 14.98, 11.31)
    stonebox("granite", 0, 0, 0.62, 35.79, 15.11, 1.24, 2.3)
    sides(35.6, 14.98, [(3, 2.49), (8.29, 2.96)], 3)
    for i in range(-5, 6):
        if i:
            x = i * 3.09
            for z, h in [(1.98, 2.14), (6.63, 2.97)]:
                window(x, y, z, 1.45, h, "trim", 2, 3, 0.24)
        for t in [1.66, 5.51, 10.72, 11.12]:
            box("ochreplaster", i * 3.09, y - 0.04, t, 3.09, 0.18, 0.107)
    for i in range(66):
        box("yellow", (i - 32.5) * 0.54, y - 0.2, 10.95, 0.193, 0.44, 0.37)
    for s in [-1, 1]:
        for u in [4.57, 17.47]:
            for i in range(19):
                box("yellow", s * u, y - 0.12, 1.45 + i * 0.504, 0.636, 0.33, 0.479)
        post("iron", s * 5.09, y - 0.23, 0, 11.34, 0.081)
    box("yellow", 0, y - 0.14, 6.23, 2.69, 0.34, 9.97)
    box("ochreplaster", 0, y - 0.376, 8.15, 1.82, 0.19, 3.35)
    for j in range(7):
        box("oak", 0, y - 0.49, 7.05 + j * 0.36, 1.05, 0.07, 0.069)
    entrance(y - 0.36, 1.19, "trim")
    box("ivory", 0, y - 0.45, 5.52, 2.96, 0.61, 0.16)
    for i in range(6):
        box(
            "stone",
            0,
            y - 3.49 + 0.32 * i,
            0.098 * (i + 1),
            2.56,
            0.36,
            0.196 * (i + 1),
        )
    box("ballast", 0, y - 1.11, 0.58, 2.79, 1.58, 1.16)
    beam("wet", (-12, y - 1.29, -0.063), (-1.35, y - 1.29, 1.11), 1.27, 0.13)
    for v in [y - 0.69, y - 1.89]:
        for i in range(13):
            post("trim", -12 + i * 0.886, v, i * 0.098, 1.02, 0.04)
        beam("trim", (-12, v, 1.01), (-1.35, v, 2.19), 0.064)
    for s in [-1, 1]:
        for i in range(6):
            post("trim", s * 1.22, y - 3.49 + 0.32 * i, 0.19 * (i + 1), 0.94, 0.04)
        beam("trim", (s * 1.22, y - 3.49, 1.13), (s * 1.22, y - 1.89, 2.08), 0.068)
    ringroof(0, 0, 36.46, 15.87, [(11.29, 0), (14.59, 7.44)], "verdigris")
    for s in [-1, 1]:
        for j in range(-11, 12):
            beam("trim", (j * 0.86, 7.9 * s, 11.35), (j * 0.86, 0.34 * s, 14.62), 0.041)
    group("Archive1868")
    export("Arkivbyggnaden", 114391177, pi - atan2(4.74, 35.32))


def museum():
    # North at left when viewed from the park. Separate clerestories face north.
    box("ballast", 0, 0, 0.49, 53.87, 47.21, 0.98)
    box("redlime", 0, -11.6, 5.6, 53.78, 23.93, 9.97)
    box("cement", 0, 11.86, 5.46, 53.78, 23.1, 10.12)
    box("metal", 0, 11.88, 10.68, 54.24, 23.49, 0.34)
    for s in [-1, 1]:
        for j in range(13):
            v = 1.27 + j * 1.72
            for z in [3.18, 7.44]:
                box("glass", 26.89 * s, v, z, 0.21, 1.64, 2.25)
                box("zinc", 27.01 * s, v, z, 0.071, 1.68, 0.083)
        box("glass", s * 26.9, -12.1, 6.43, 0.144, 16, 2.73)
        for j in range(33):
            box("zinc", s * 27.01, -20 + j * 0.5, 6.43, 0.091, 0.044, 2.78)
        box("oakdoor", s * 26.95, -15, 1.67, 0.22, 2.07, 3.33)
    for i in range(4):
        x = -26.89 + i * 13.445
        ridge = 16.95 - i * 0.63
        profile = [(x, 10.55), (x, ridge), (x + 6.6, ridge - 2.36), (x + 12.45, 10.55)]
        for j in [1, 2]:
            u, h = profile[j]
            v, k = profile[j + 1]
            p = [(x, -23.57, 10.55), (v, -23.57, k), (u, -23.57, h)]
            face("redlime", p)
            beam("coal", (u, -11.6, h), (v, -11.6, k), 24.27, 0.179)
            face("redlime", [(a, 0.3, c) for a, _, c in p[::-1]])
        box("metal", x, -11.61, (10.54 + ridge) / 2, 0.17, 23.99, ridge - 10.54)
        for j in range(9):
            box(
                "reflect",
                x - 0.115,
                -22.12 + j * 2.612,
                (10.72 + ridge) / 2,
                0.09,
                2.26,
                ridge - 11.21,
            )
        mid = x + 4.38
        for j in range(14):

            def arc(k):
                t = (0.23 + 0.54 * k / 14) * pi
                return (mid + 3.46 * cos(t), -23.73, ridge - 6.64 + 2.56 * sin(t))

            beam("oakdoor", arc(j), arc(j + 1), 0.23, 0.717)
            beam("reflect", arc(j), arc(j + 1), 0.31, 0.49)
        window(mid, -23.59, 0.18, 2.72, 2.38, "brass", 2, 1)
        if i in (0, 3):
            window(mid, -23.59, 5.46, 2.81, 2.73, "metal", 1, 1)
        else:
            window(mid, -23.59, 2.71, 1.74, 7.03, "metal", 1, 3)
        if i < 3:
            window(x + 11.47, -23.59, 6.27, 1.71, 0.29, "metal", 1, 1, 0.43)
    window(-0.93, -23.64, 0.18, 3.54, 5.45, "ivory", 2, 2)
    group("Nyren")
    export("Lansmuseet", 596503935, atan2(-53.71, -3.94))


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


def library():
    # Three stepped storeys around a high central reading room.
    p = sh.affinity.translate(sh.Polygon(ways["596503936"]), -698, -12)
    p = sh.affinity.rotate(p, 0.075, origin=(0, 0), use_radians=True)
    for j, (left, right, z, h) in enumerate(
        [
            (-40, 40, 0, 4.59),
            (-21.8, 24.5, 4.59, 4.26),
            (-14.97, 16.9, 8.85, 4.06),
            (-7.3, 9.54, 12.91, 4.23),
        ]
    ):
        shape = sh.orient_polygons(p.intersection(sh.box(left, -40, right, 40)))
        surface(shape, "metal", z + h)
        v = list(shape.exterior.coords)
        for (x, y), (u, w) in zip(v, v[1:]):
            a = atan2(w - y, u - x)
            L = hypot(w - y, u - x)
            if L < 0.02:
                continue

            def panel(mat, f, t, width, height, offset=0.0):
                box(
                    mat,
                    x + (u - x) * f + sin(a) * offset,
                    y + (w - y) * f - cos(a) * offset,
                    z + t,
                    width,
                    0.14,
                    height,
                    yaw=a,
                )

            panel("sandblocks", 0.5, h / 2, L, h)
            panel("iron", 0.5, h - 0.062, L, 0.12, 0.064)
            if L < 1.6:
                continue
            count = max(1, round(L / 1.53))
            for k in range(count):
                f = (k + 0.5) / count
                slit = j == 1 and L < 9.5
                panel(
                    "glass" if k % 4 else "reflect",
                    f,
                    h * 0.545,
                    L / count * (0.48 if slit else 0.954),
                    1.04 if slit else h * 0.603,
                    0.104,
                )
            if not slit:
                for t in [0.235, 0.852]:
                    panel("metal", 0.5, t * h, L, 0.086, 0.164)
    box("metal", -24.43, 10.22, 4.53, 8.04, 3.86, 0.34)
    for x in [-27.77, -21.54]:
        post("iron", x, 11.76, 0, 4.47, 0.097)
    for x in [-26.14, -23.41]:
        box("glass", x, 10.15, 2.14, 2.57, 0.14, 4.32)
        for t in [-1, 0, 1]:
            box("metal", x + t * 1.28, 10.26, 2.14, 0.074, 0.12, 4.36)
        box("metal", x, 10.29, 3.04, 2.64, 0.11, 0.14)
    group("Library")
    export("Stadsbiblioteket", 596503936, -0.075, (698, 12))


def garden():
    # Keep ground separate where the game already supplies a square and park.
    p = sh.Polygon(ways["840336091"])
    surface(p, "grass", 0.014)
    surface(
        sh.Polygon(ways["28029184"]).intersection(sh.box(610, 60, 681, 132)),
        "grass",
        0.015,
    )
    surface(sh.box(573, -30, 729, 61), "pavers", 0.0)
    for i in ["28706217", "309609352", "23156030"]:
        path = (
            sh.LineString(ways[i]).buffer(4.35).intersection(sh.box(573, -40, 729, 60))
        )
        surface(path, "tar", 0.044 if i != "309609352" else 0.046)
    for x in range(579, 723, 8):
        box("line", x, 55.02 - (x - 588) * 0.027, 0.058, 3.41, 0.138, 0.016, yaw=-0.027)
    for y in [4, 12, 22, 32]:
        for x in [585, 607]:
            tree(x + r(-1, 1), y, 0.03, r(5.2, 7.66))
    for y in [1, 14, 30]:
        box("rut", 598, y, 0.021, 43, 2.4, 0.026)
    box("pavers", 614, 17, 0.03, 10, 49, 0.028, yaw=-0.07)
    for j in range(47):
        y = -6 + j
        if min(abs(y - v) for v in [1, 14, 30]) > 1.8:
            stonebox("granite", 588, y, 0.47, 0.74, 0.995, 0.91, 1.61)
    for x in [686, 695, 708, 716]:
        tree(x, 43, 0, 5.7)
        for s in [-1, 1]:
            box("iron", x + s * 0.82, 45, 0.28, 0.09, 0.43, 0.48)
        for j in range(4):
            box("wood", x, 44.82 + 0.12 * j, 0.534, 2.1, 0.103, 0.071)
    for j in range(8):
        box("line", 677, 49.5 + j, 0.064, 3.74, 0.53, 0.026)
    for x in [620, 628, 668]:
        for y in [102, 121]:
            tree(x, y, 0, 7.92)
    for x in [638, 659]:
        post("trim", x, 99, 0.04, 3.51, 0.092)
        post("brass", x, 99, 3.54, 0.55, 0.18, 0.27)
        post("trim", x, 99, 4.08, 0.24, 0.31, 0.05)
    box("tar", 651, 112, 0.023, 3.22, 42, 0.031, yaw=0.075)
    box("tar", 646, 98, 0.028, 37, 2.66, 0.033, yaw=-0.132)
    surface(sh.Polygon(ways["531222943"]).buffer(3.21), "pavers", 0)
    group("ParkAndStreet")
    export("MarkOster", 531222943, 0, (0, 0))


if __name__ == "__main__":
    hall()
    archive()
    museum()
    library()
    garden()
    district.apply_transform(tm.transformations.rotation_matrix(-pi / 2, [1, 0, 0]))
    district.export("Oster.glb")
