"""Mariannelund. Local metres, Z up internally, shop fronts facing -Y."""

from math import sin, cos, pi, atan2, hypot
import sys
from pathlib import Path
import numpy as np
from PIL import Image
import trimesh as tm

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "places"))
from places import b, box, face, paint, r, sign, group, glass, curb, post, beam

for name, c in {
    "gold": [228, 158, 51],
    "wheat": [205, 172, 111],
    "mortar": [163, 148, 128],
    "birch": [117, 137, 58],
    "fern": [72, 95, 42],
    "pond": [76, 112, 112],
    "jet": [181, 217, 221],
    "paver": [154, 110, 93],
    "hatch": [49, 88, 157],
    "wine": [133, 40, 44],
    "petrol": [24, 88, 87],
    "tyre": [23, 22, 23],
    "smoke": [42, 57, 68],
    "silver": [168, 178, 180],
    "blush": [173, 87, 120],
}.items():
    paint(name, c)
    tex = b.materials[name]
    tex.baseColorTexture = Image.blend(
        Image.new("RGB", (256, 256), tuple(c)), tex.baseColorTexture, 0.51
    )
for name in ["smoke", "pond", "silver", "hatch", "wine"]:
    b.materials[name].roughnessFactor = 0.22
for m in b.materials.values():
    if m.baseColorTexture is not None:
        m.baseColorTexture = m.baseColorTexture.resize((112, 112))

up = tm.transformations.rotation_matrix(-pi / 2, [1, 0, 0])
scene = tm.Scene()


def transform(x, y, z, a):
    return tm.transformations.translation_matrix(
        [x, y, z]
    ) @ tm.transformations.rotation_matrix(a, [0, 0, 1])


def place(name, x=0, y=0, z=0.15, a=0, export=False):
    for node in b.scene.graph.nodes_geometry:
        mat, key = b.scene.graph[node]
        scene.add_geometry(
            b.scene.geometry[key],
            node_name=name + "_" + node,
            transform=transform(x, y, z, a) @ mat,
        )
    if export:
        b.scene.apply_transform(up)
        b.scene.export(name + ".glb")
    b.scene = tm.Scene()


def solid(mat, x, y, z, w, d, h, n=9):
    ring = None
    for level, scale in [
        (-0.96, 0.29),
        (-0.54, 0.9),
        (0.14, 1),
        (0.72, 0.76),
        (0.99, 0.23),
    ]:
        pts = [
            (
                x + w * scale * cos(2 * pi * j / n) * r(0.83, 1.08),
                y + d * scale * sin(2 * pi * j / n) * r(0.84, 1.08),
                z + h * (level + r(-0.06, 0.06)),
            )
            for j in range(n)
        ]
        if ring:
            for j in range(n):
                face(mat, [ring[j - 1], ring[j], pts[j], pts[j - 1]])
        else:
            face(mat, pts[::-1])
        ring = pts
    face(mat, ring)


def panels(mat, x, y, z, w, h, n):
    box("smoke", x, y, z, w, 0.16, h)
    for j in range(n + 1):
        u = x + w * (j / n - 0.5)
        box(mat, u, y - 0.113, z, 0.077, 0.131, h + 0.07)
        if j < n:
            box(
                "glass" if j % 3 else "bluegrey",
                u + w / n / 2,
                y - 0.087,
                z + h * 0.26,
                w / n - 0.06,
                0.028,
                h * 0.42,
            )
    for t in [-0.5, 0.065, 0.5]:
        box(mat, x, y - 0.104, z + h * t, w, 0.13, 0.076)


def centre():
    box("white", 0, 0, 3.83, 52, 13, 7.66)
    box("concrete", 0, 0, 0.24, 52.17, 13.13, 0.48)
    box("felt", 0, 0, 7.69, 52.28, 13.28, 0.19)
    box("cream", 12, 2, 8.36, 12, 6, 1.42)
    box("zinc", 12, 2, 9.12, 12.23, 6.21, 0.13)
    for i in range(3):
        box("coal", 9 + 2.6 * i, 2, 9.56, 0.54, 0.87, 0.96)
    panels("black", -3.1, -6.59, 5.75, 44.88, 3.21, 64)
    for i in range(8):
        x = -22.4 + 6.39 * i
        panels("bronze" if i < 4 else "zinc", x, -6.61, 1.49, 6.1, 2.52, 4)
        box("zinc", x + 3.1, -6.77, 1.53, 0.105, 0.148, 3.06)
        if i % 2 == 0:
            box("old", x + 3.09, -6.8, 0.21, 0.23, 0.21, 0.42)
    box("white", 0, -6.77, 3.31, 52.05, 0.83, 0.94)
    box("old", 0, -7.12, 2.83, 52.1, 0.19, 0.078)
    sign("Centrumhuset", -18.7, -7.194, 3.34, 5.6, "black")
    sign("FOLKETS HUS", 22.37, -6.56, 6.83, 4.52, "coal")
    box("petrol", 4.01, -7.21, 3.3, 0.74, 0.08, 0.72)
    sign("i", 4.01, -7.26, 3.31, 0.102, "white")
    sign("Eksjö Turism", 6.26, -7.21, 3.31, 3.36, "panel")
    box("black", 14.62, -7.22, 3.3, 8.21, 0.1, 0.86)
    sign("STENBERGS", 14.62, -7.28, 3.35, 4.43, "white")
    for x in [-23, -4, 10, 19, 25]:
        box("zinc", x, -6.88, 1.46, 0.096, 0.11, 2.86)
        for j in range(6):
            box("old", x + r(-0.25, 0.25), -6.73, 0.218, 0.048, 0.03, r(0.23, 0.44))
    for x in [-22.4, -9.62, -3.23, 3.16, 9.55, 15.94]:
        glass(x, -6.84, 1.34, 1.34, 2.52, "coal", 1, 2)
        box("zinc", x + 0.19, -7.07, 1.17, 0.039, 0.045, 0.58)
        box("zinc", x - 0.19, -7.07, 1.17, 0.039, 0.045, 0.58)
        box("old", x, -7.08, 0.044, 1.7, 0.58, 0.087)
    group("Ribbon")
    place("Centrumhuset", 5, 14.5, export=True)


def balcony(x, y, z, w):
    box("concrete", x, y, z, w, 1.29, 0.17)
    for j in range(23):
        box("black", x - w / 2 + w * j / 22, y - 0.62, z + 0.55, 0.027, 0.035, 1.03)
    for h in [0.18, 1.05]:
        box("black", x, y - 0.62, z + h, w, 0.045, 0.044)
        for s in [-1, 1]:
            box("black", x + s * w / 2, y, z + h, 0.046, 1.25, 0.045)
    for s in [-1, 1]:
        box("iron", x + s * w * 0.37, y, z - 0.41, 0.09, 1.32, 0.11, roll=0.54)


def flats(paintshop):
    w = 21 if paintshop else 19
    col = "gold" if paintshop else "wheat"
    box(col, 0, 0, 3.37, w, 10, 6.74)
    box("old", 0, 0, 0.22, w + 0.15, 10.18, 0.44)
    for i in range(90):
        box(
            "mortar",
            r(-w / 2, w / 2),
            -5.102,
            0.22,
            r(0.045, 0.29),
            0.032,
            r(0.11, 0.47),
        )
    # Two slopes on each side of the roof.
    for s in [-1, 1]:
        for y, z, run, rise in [(5.32, 6.65, 1.61, 2.77), (3.71, 9.42, 3.71, 1.14)]:
            a = -s * atan2(rise, run)
            box(
                "tile",
                0,
                s * (y - run / 2),
                z + rise / 2,
                w + 0.62,
                hypot(run, rise),
                0.18,
                roll=a,
            )
            for i in range(round(w / 0.238)):
                box(
                    "tile",
                    -w / 2 + i * 0.238,
                    s * (y - run / 2),
                    z + rise / 2 + 0.116,
                    0.089,
                    hypot(run, rise),
                    0.098,
                    roll=a,
                )
        face(
            col,
            [
                (s * w / 2, s * y, z)
                for y, z in [
                    (-5, 6.71),
                    (5, 6.71),
                    (3.7, 9.42),
                    (0, 10.55),
                    (-3.7, 9.42),
                ]
            ],
            2,
        )
        box("bronze", 0, s * 5.31, 6.62, w + 0.72, 0.16, 0.17)
        box("bronze", s * (w / 2 - 0.23), -5.17, 3.36, 0.097, 0.12, 6.59)
        box("clay", s * 3.94, 1, 10.36, 0.62, 0.75, 1.95)
        box("iron", s * 3.94, 1, 11.31, 0.81, 0.94, 0.13)
        for x in ([2.16, 5.64, 9] if paintshop else [2.4, 6.74]):
            glass(
                x * s,
                -5.11,
                4.96,
                1.01 if x > 8 else 1.81,
                1.48,
                "bronze" if paintshop else "ivory",
                1,
                2,
            )
        x = s * 6.65
        box(col, x, -4.54, 7.78, 2.53, 1.53, 2.32)
        glass(x, -5.38, 7.85, 1.36, 1.71, "bronze" if paintshop else "ivory", 1, 2)
        for t in [-1, 1]:
            box("tile", x + t * 0.71, -4.59, 9.1, 1.56, 1.97, 0.112, pitch=0.38 * t)
            (
                face(
                    col,
                    [
                        (x - 1.28, -5.33, 8.87),
                        (x + 1.28, -5.33, 8.87),
                        (x, -5.33, 9.37),
                    ],
                )
                if t == 1
                else None
            )
    box(col, 0, -4.51, 7.94, 5.97, 1.97, 2.82)
    face(col, [(-3, -5.51, 9.32), (3, -5.51, 9.32), (0, -5.51, 10.79)])
    for s in [-1, 1]:
        box("tile", s * 1.61, -4.57, 10.07, 3.68, 2.92, 0.17, pitch=s * 0.44)
        glass(
            s * 1.21, -5.62, 8.08, 1.56, 2.31, "bronze" if paintshop else "ivory", 1, 2
        )
    balcony(0, -6.01, 6.96, 4.51)
    group("Apartments")
    if paintshop:
        box("coal", 0, -5.22, 3.34, 8.18, 0.31, 0.73)
        sign("ENGDAHLS FÄRG", 0, -5.39, 3.37, 7.61, "yellow")
        for x in [-2.64, 0, 2.64]:
            glass(x, -5.12, 1.57, 2.38, 2.41, "bronze", 1, 1)
            for i in range(15):
                box(
                    "white" if i % 2 else "panel",
                    x - 1.13 + 0.161 * i,
                    -5.9,
                    2.37,
                    0.162,
                    1.98,
                    0.058,
                    roll=0.74,
                )
                box(
                    "white" if i % 2 else "panel",
                    x - 1.13 + 0.161 * i,
                    -6.62,
                    1.63,
                    0.163,
                    0.068,
                    0.186,
                )
        glass(6.31, -5.11, 1.43, 1.51, 2.68, "bronze", 1, 1)
        group("Awnings")
        place("Engdahls", 38, -1, 0.15, -pi / 2, True)
    else:
        for x in [-7, -2.36, 2.37, 6.89]:
            glass(x, -5.13, 1.61, 2.02, 2.31, "ivory", 1, 1)
        glass(0, -5.18, 1.45, 1.53, 2.81, "ivory", 1, 1)
        box("black", 0, -5.2, 3.26, 3.47, 0.24, 0.63)
        for x in [2.21, 4.84, 7.45]:
            box("iron", x, -7.61, 1.13, 0.052, 0.052, 2.26)
            box("felt", x, -7.61, 0.76, 1, 1, 0.065)
            for i in range(12):
                a = i * pi / 6
                face(
                    "signal",
                    [
                        (x, -7.61, 2.73),
                        (x + 1.22 * cos(a), -7.61 + 1.22 * sin(a), 2.27),
                        (
                            x + 1.22 * cos(a + pi / 6),
                            -7.61 + 1.22 * sin(a + pi / 6),
                            2.27,
                        ),
                    ],
                )
        group("Cafe")
        place("Torghuset", -10, -33, 0.15, pi, True)


def car(x, y, a, color, wagon):
    # A low rocker, angled bonnet and glazed cabin.
    shape = [
        (-2.2, 0.39),
        (-2.22, 0.81),
        (-1.92, 0.98),
        (-1.17, 1.04),
        (-0.61, 1.51),
        (1.54 if wagon else 0.83, 1.51),
        (2.07 if wagon else 1.48, 1.03),
        (2.2, 0.93),
        (2.21, 0.4),
    ]
    ring = []
    for u, z in shape:
        side = 0.73 if z > 1.3 else 0.89
        ring.append([(u, -side, z), (u, side, z)])
    for i in range(len(ring)):
        mat = "smoke" if i in (4, 6) else color
        face(mat, [ring[i - 1][0], ring[i][0], ring[i][1], ring[i - 1][1]])
    for s in [-1, 1]:
        for i in range(1, len(ring)):
            u, z = shape[i - 1]
            v, h = shape[i]
            if u >= v:
                continue
            if i in [4, 5, 6]:
                continue
            face(
                color,
                [
                    (u, s * 0.89, 0.37),
                    (v, s * 0.89, 0.37),
                    (v, s * 0.89, h),
                    (u, s * 0.89, z),
                ][::-s],
            )
        box(color, 0, s * 0.86, 0.691, 4.25, 0.08, 0.653)
        face(
            "smoke",
            [
                (-1.12, s * 0.9, 1.02),
                ((2.02 if wagon else 1.45), s * 0.9, 1.02),
                ((1.53 if wagon else 0.83), s * 0.736, 1.49),
                (-0.59, s * 0.736, 1.49),
            ][::-s],
        )
        box("tyre", 0.14, s * 0.82, 1.26, 0.092, 0.068, 0.506, roll=s * 0.31)
        box("black", 0, s * 0.91, 0.42, 4.32, 0.036, 0.083)
        box(color, -0.88, s * 0.995, 1.04, 0.26, 0.23, 0.14)
        box("ivory", -2.188, s * 0.628, 0.766, 0.091, 0.35, 0.139)
        box("signal", 2.2, s * 0.64, 0.768, 0.093, 0.37, 0.229)
        box("ivory", s * 2.236, 0, 0.588, 0.047, 0.5, 0.136)
        for u in [-1.46, 1.41]:
            for mat, rad, depth in [
                ("tyre", 0.35, 0.973),
                ("zinc", 0.217, 0.986),
                ("coal", 0.113, 0.994),
            ]:
                face(
                    mat,
                    [
                        (
                            u + rad * cos(j * pi / 10),
                            s * depth,
                            0.355 + rad * sin(j * pi / 10),
                        )
                        for j in range(20)
                    ][::-s],
                )
            for j in range(16):
                q = j * pi / 8
                box(
                    "tyre",
                    u + 0.289 * cos(q),
                    s * 0.854,
                    0.355 + 0.289 * sin(q),
                    0.13,
                    0.239,
                    0.133,
                    pitch=-q,
                )
    group("Car")
    place("Parked" + str(x), x, y, 0, a)


def road():
    box("asphalt", 0, -8, -0.091, 94, 64, 0.18)
    box("concrete", 0, 13, 0.069, 94, 17, 0.14)
    box("old", -10, -22.53, 0.07, 74, 34.9, 0.14)
    box("concrete", 37.1, -1, 0.07, 11.3, 22, 0.14)
    curb(-47, 4.57, 94)
    for j in range(74):
        box("concrete", j - 46.5, -5.06, 0.074, 0.99, 0.14, 0.148)
    for i in range(11):
        box("stripe", 20, 4.06 - i * 0.848, 0.008, 3.28, 0.43, 0.01)
    for x in range(-46, 17, 6):
        box("stripe", x, -0.75, 0.009, 2.73, 0.085, 0.011)
    for x in [-42, -35, -28, -21, -14, -7, 0, 7, 14]:
        box("stripe", x, 3.31, 0.011, 0.087, 2.23, 0.014)
        box("stripe", x, 2.24, 0.012, 0.48, 0.088, 0.014)
    for i in range(15):
        x, y = r(-45, 20), r(-4.6, 4.3)
        for j in range(9):
            a = r(-0.73, 0.73)
            box("iron", x, y, 0.003, 0.257, 0.023, 0.005, yaw=a)
            x += 0.24 * cos(a)
            y += 0.24 * sin(a)
    for y in [4.93, -5.44]:
        box("zinc", 21.81, y, 1.54, 0.073, 0.073, 3.1)
        for t in [-1, 1]:
            box("blue", 21.81, y, 2.7, 0.079, 0.76, 0.76)
            x = 21.81 + 0.048 * t
            face(
                "white",
                [(x, y - 0.328, 2.441), (x, y + 0.328, 2.441), (x, y, 3.003)][::t],
            )
            for h, a in [(2.57, 0.51), (2.57, -0.51), (2.7, 0.15)]:
                box("coal", x + t * 0.012, y, h, 0.025, 0.038, 0.187, roll=a)
    for x in [-31, -13, 16]:
        post(x, 5.12, 6.46)
    for x, y, w, d in [(16, -32, 21, 13), (-36, -27, 20, 23), (37, -26, 19, 25)]:
        box("grass", x, y, 0.095, w, d, 0.112)
    group("Road")
    place("Storgatan", z=0)
    for x, y, a, color, w in [
        (-38.7, 3.3, 0, "silver", True),
        (-18.34, 3.3, 0, "white", False),
        (-11.63, 3.3, 0, "hatch", True),
        (10.5, 3.3, 0, "signal", False),
        (29, -6, -pi / 2, "coal", True),
    ]:
        car(x, y, a, color, w)


def square():
    box("paver", 0, -16, 0.156, 24, 16, 0.037)
    for j in range(44):
        a = j * pi / 22
        box(
            "stone",
            5.1 * cos(a),
            -16 + 4.25 * sin(a),
            0.253,
            0.82,
            0.59,
            0.22,
            yaw=a + pi / 2,
        )
        for i in range(4):
            q = a + i * pi / 88
            box(
                "mortar",
                5.55 * cos(q),
                -16 + 4.71 * sin(q),
                0.206,
                0.18,
                0.32,
                0.11,
                yaw=q + pi / 2,
            )
    face(
        "pond",
        [
            (5 * cos(i * pi / 40), -16 + 4.17 * sin(i * pi / 40), 0.305)
            for i in range(80)
        ],
        1.8,
    )
    solid("stone", -1.52, -15.58, 1.21, 1.34, 1.12, 1.66, 15)
    for i in range(9):
        a = i * pi * 2 / 9
        for j in range(15):
            t = (j + 0.5) / 15
            z = 0.31 + 4.21 * t * (1 - t)
            box(
                "jet",
                0.72 + t * cos(a),
                -16 + t * sin(a),
                z,
                0.024,
                0.024,
                hypot(1, 4.21 * (1 - 2 * t)) / 14,
                pitch=atan2(1, 4.21 * (1 - 2 * t)),
                yaw=a,
            )
    for x, y in [(-7, -17), (6, -14), (3, -22), (-4, -10)]:
        for j in range(13):
            solid(
                "plant" if j % 3 else "sage",
                x + r(-1.22, 1.22),
                y + r(-0.53, 0.53),
                0.53,
                0.55,
                0.49,
                0.42,
                6,
            )
    for x in [-8.7, 8.7]:
        for y in [-12, -20]:
            for k in range(4):
                box("pine", x, y - 0.23 + k * 0.15, 0.66, 2.46, 0.136, 0.075)
            for t in [-1, 1]:
                box("iron", x + t * 0.89, y, 0.39, 0.082, 0.66, 0.47)
            for k in range(3):
                box("pine", x, y - 0.33, 0.83 + k * 0.151, 2.46, 0.072, 0.126)
    for x, y in [(-9, -8), (10, -8), (-24, 5.66), (14, 5.61)]:
        box("zinc", x, y, 0.54, 1.49, 1.42, 0.78)
        for a in [-1, 1]:
            beam(
                "steel",
                (x - 0.7, 0.17 if a == 1 else 0.91),
                (x + 0.7, 0.91 if a == 1 else 0.17),
                y - 0.73,
                0.07,
                0.07,
            )
        for i in range(14):
            u, v = x + r(-0.6, 0.6), y + r(-0.6, 0.6)
            solid("plant", u, v, 1.04, 0.26, 0.27, 0.25, 5)
            solid("blush" if i % 2 else "yellow", u, v, 1.26, 0.105, 0.097, 0.117, 5)
    group("Fountain")
    place("Torget", z=0)
    for x, y in [(-21, -10), (-23, -21), (13, -19), (21, -24), (7, -27), (-25, 5.83)]:
        box("pine", x, y, 2.28, 0.26, 0.26, 4.55)
        for i in range(6):
            a = i * pi / 3
            box(
                "pine",
                x + 0.49 * cos(a),
                y + 0.49 * sin(a),
                3.62,
                0.12,
                0.12,
                2.51,
                pitch=0.634,
                yaw=a,
            )
            solid(
                "birch" if i % 2 else "fern",
                x + 1.12 * cos(a),
                y + 1.12 * sin(a),
                r(4.5, 5.54),
                1.78,
                1.7,
                2.1,
            )
        solid("fern", x, y, 6, 2.11, 1.93, 2.04)
    group("Trees")
    place("Grove", z=0)
    for x in [-2.3, 0, 2.3]:
        box("coal", x, -0.83, 1.43, 0.094, 0.084, 2.58)
    for x in [-2.3, 2.3]:
        box("coal", x, 0.83, 1.43, 0.094, 0.084, 2.58)
        box("glazing", x, 0, 1.45, 0.042, 1.61, 2.36)
    for j in range(9):
        a = -0.69 + j * 0.1725
        box("steel", 0, 1.5 * sin(a), 1.55 + 1.5 * cos(a), 4.93, 0.27, 0.078, roll=-a)
    box("glazing", 0, -0.83, 1.45, 4.57, 0.03, 2.33)
    box("signal", 0, -0.86, 1.53, 4.62, 0.046, 0.16)
    box("iron", 0, -0.45, 0.64, 3.85, 0.56, 0.091)
    for x in [-1.63, 1.63]:
        box("coal", x, -0.45, 0.4, 0.12, 0.39, 0.55)
    sign("Torget", 0, -0.892, 1.84, 0.93, "white")
    group("Shelter")
    place("TorgetStop", -14, -6.73, 0)


def alternative():
    # Separate optional storefronts on the long block, facing the square.
    for x, label, col in [(-5, "PIZZERIA", "wine"), (3.2, "FRISÖR", "petrol")]:
        box(col, x, 7.09, 3.47, 7.56, 0.24, 0.93)
        sign(label, x, 6.955, 3.48, 4.66, "white")
        for i in range(21):
            box(
                "ivory" if i % 2 else col,
                x - 3.5 + i * 0.35,
                6.56,
                2.91,
                0.355,
                1.12,
                0.071,
                roll=0.31,
            )
    box("panel", -10.54, 7.11, 1.51, 1.78, 0.79, 2.73)
    sign("BANKOMAT", -10.54, 6.69, 2.51, 1.52, "white")
    box("zinc", -10.54, 6.66, 1.51, 1.32, 0.17, 1.36)
    box("petrol", -10.54, 6.55, 1.71, 0.89, 0.09, 0.57)
    box("black", -10.54, 6.55, 1.037, 0.6, 0.055, 0.071)
    box("iron", -10.54, 6.4, 1.22, 0.91, 0.39, 0.04)
    for x in [-7.21, 4.87]:
        box("bronze", x, 6.06, 0.87, 0.94, 0.13, 1.45)
        box("black", x, 5.978, 0.87, 0.82, 0.051, 1.31)
        for k in range(6):
            box(
                "ivory",
                x,
                5.945,
                1.27 - k * 0.135,
                0.52 if k % 2 else 0.37,
                0.012,
                0.019,
            )
    for x in [-6, -4.75, -3.5]:
        box("wine", x, 7.145, 1.43, 0.95, 0.046, 1.18)
        box("cream", x, 7.105, 1.43, 0.87, 0.031, 1.09)
        solid("gold", x, 7.058, 1.48, 0.337, 0.028, 0.33)
        for j in range(5):
            solid(
                "signal",
                x + 0.17 * cos(j * 1.25),
                7.013,
                1.48 + 0.17 * sin(j * 1.25),
                0.049,
                0.016,
                0.047,
                6,
            )
    for j in range(9):
        box(
            "signal" if j % 2 else "white",
            5.49,
            6.98,
            1.28 + j * 0.151,
            0.198,
            0.22,
            0.151,
        )
    group("GameShops")
    b.scene.apply_transform(up)
    b.scene.export("Variant.glb")


if __name__ == "__main__":
    centre()
    flats(True)
    flats(False)
    shop = tm.load_scene(ROOT / "places/Mathornan.glb")
    for node in shop.graph.nodes_geometry:
        if node.startswith("Kerbside"):
            continue
        matrix, key = shop.graph[node]
        mesh = shop.geometry[key]
        tex = mesh.visual.material
        if tex.baseColorTexture is not None:
            tex.baseColorTexture = tex.baseColorTexture.resize((112, 112))
        scene.add_geometry(
            mesh,
            node_name="ICA_" + node,
            transform=transform(-34, 14, 0, 0) @ np.linalg.inv(up) @ matrix,
        )
    road()
    square()
    scene.apply_transform(up)
    scene.export("Torget.glb")
    alternative()
