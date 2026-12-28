"""Virserum, metres. Local platform side faces -Y before glTF export."""

import sys
from pathlib import Path
from math import sin, cos, pi, atan2, hypot, sqrt
import numpy as np
from PIL import Image
import trimesh as tm

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "schools"))
from schools import b, box, face, group, r, paint, sign

for name, col in {
    "moss": [106, 120, 56],
    "bark": [78, 65, 57],
    "brass": [209, 149, 58],
    "oxblood": [146, 47, 34],
    "tar": [74, 41, 33],
    "leaf": [52, 91, 60],
    "sheet": [104, 73, 58],
    "rust": [134, 76, 45],
    "timber": [102, 84, 64],
    "honey": [251, 188, 57],
    "orange": [226, 92, 34],
    "silver": [189, 193, 187],
    "pine": [77, 95, 50],
    "ballast": [117, 109, 91],
    "tarmac": [82, 82, 76],
    "booth": [171, 52, 39],
    "pane": [31, 49, 56],
    "shade": [52, 60, 55],
}.items():
    paint(name, col, name in ("timber", "oxblood", "tar"))
    if name not in ("ballast", "timber", "tar", "rust"):
        tex = b.materials[name]
        tex.baseColorTexture = Image.blend(
            Image.new("RGB", (256, 256), tuple(col)), tex.baseColorTexture, 0.51
        )
for m in b.materials.values():
    if m.baseColorTexture is not None:
        m.baseColorTexture = m.baseColorTexture.resize((128, 128))
b.materials["pane"].roughnessFactor = 0.18
b.materials["silver"].metallicFactor = 0.4
Y_UP = tm.transformations.rotation_matrix(-pi / 2, [1, 0, 0])
whole = tm.Scene()


def finish(name, offset):
    local = b.scene
    for node in local.graph.nodes_geometry:
        matrix, key = local.graph[node]
        whole.add_geometry(
            local.geometry[key],
            node_name=name + "_" + node,
            transform=tm.transformations.translation_matrix(offset) @ matrix,
        )
    if name != "Ground":
        local.apply_transform(Y_UP)
        local.export(name + ".glb")
    b.scene = tm.Scene()


def turn(name, a=0, x=0, y=0):
    for verts, _, _ in b.parts.values():
        verts[:] = [
            (x + u * cos(a) - v * sin(a), y + u * sin(a) + v * cos(a), z)
            for u, v, z in verts
        ]
    group(name)


def beam(mat, a, c, y, w, d):
    x, z = a
    dx, dz = c[0] - x, c[1] - z
    box(mat, x + dx / 2, y, z + dz / 2, hypot(dx, dz), d, w, pitch=-atan2(dz, dx))


def frame(x, y, z, w, h, n=2):
    box("ivory", x, y, z, w + 0.18, 0.115, h + 0.18)
    box("leaf", x, y - 0.068, z, w, 0.06, h)
    for i in range(n):
        xx = x + w * ((i + 0.5) / n - 0.5)
        box(
            "pane" if r(0, 1) < 0.6 else "shade",
            xx,
            y - 0.104,
            z,
            w / n - 0.083,
            0.025,
            h - 0.116,
        )
        box("leaf", xx, y - 0.126, z + h * 0.31, 0.029, 0.035, h * 0.33)
    for t in [0.14, 0.31]:
        box("leaf", x, y - 0.13, z + h * t, w, 0.052, 0.045)
    box("ivory", x, y - 0.067, z + h / 2 + 0.102, w + 0.36, 0.21, 0.091)
    box("zinc", x, y - 0.123, z - h / 2 - 0.117, w + 0.28, 0.23, 0.059)


def door(x, y):
    box("ivory", x, y, 1.98, 1.43, 0.17, 2.88)
    box("leaf", x, y - 0.112, 1.98, 1.23, 0.11, 2.81)
    for s in [-1, 1]:
        box("pane", x + s * 0.284, y - 0.186, 2.26, 0.479, 0.054, 1.04)
        box("leaf", x + s * 0.284, y - 0.18, 1.15, 0.473, 0.06, 0.91)
        box("pane", x + s * 0.284, y - 0.18, 3.064, 0.481, 0.062, 0.36)
        box("leaf", x + s * 0.284, y - 0.227, 3.064, 0.035, 0.04, 0.39)
    box("brass", x + 0.19, y - 0.244, 1.65, 0.24, 0.065, 0.044)
    for i in range(4):
        box(
            "stone",
            x,
            y - 0.27 - i * 0.33,
            0.079 * (4 - i),
            1.77,
            0.36,
            0.158 * (4 - i),
        )
    for s in [-1, 1]:
        for j in [0, 1]:
            box(
                "iron",
                x + s * 0.83,
                y - 0.38 - j * 1.07,
                1 - j * 0.469,
                0.036,
                0.034,
                0.89,
            )
        box("iron", x + s * 0.83, y - 0.94, 1.21, 0.046, 1.27, 0.045, roll=0.41)


def station():
    box("stone", 0, 0, 0.32, 16.18, 10.18, 0.64)
    box("oxblood", 0, 0, 3.05, 16, 10, 4.87)
    for i in range(30):
        for s in [-1, 1]:
            box(
                "oxblood",
                0,
                s * 5.016,
                0.71 + i * 0.158,
                16,
                0.059,
                0.152,
                roll=-s * 0.12,
            )
    for s in [-1, 1]:
        box("ivory", 0, s * 5.05, 0.68, 16.3, 0.14, 0.125)
        box("ivory", 0, s * 5.11, 5.29, 16.63, 0.37, 0.21)
        for t in [-1, 1]:
            box("ivory", s * 8, t * 5.04, 3.05, 0.16, 0.17, 4.9)
            box("ivory", s * 8, t * 5.19, 3.08, 0.087, 0.09, 4.89)
            box("old", s * 8, t * 5.22, 0.39, 0.11, 0.14, 0.61)
    # Broken roof slopes and standing seams.
    profile = [(-5.41, 5.48), (-3.59, 8.52), (0, 9.34), (3.59, 8.52), (5.41, 5.48)]
    for (u, z), (v, h) in zip(profile, profile[1:]):
        length = hypot(v - u, h - z)
        a = atan2(h - z, v - u)
        box("sheet", 0, (u + v) / 2, (h + z) / 2, 16.84, length, 0.119, roll=a)
        for j in range(26):
            box(
                "tar",
                -8.32 + j * 0.665,
                (u + v) / 2,
                (z + h) / 2 + 0.066,
                0.032,
                length,
                0.088,
                roll=a,
            )
    for x in [-4.26, 4.26]:
        box("tar", x, 0.26, 9.61, 0.62, 0.75, 1.38)
        box("iron", x, 0.26, 10.29, 0.81, 0.94, 0.13)
    for s in [-1, 1]:
        face("oxblood", [(8.14 * s, s * t, z) for t, z in profile[::-1]])
    group("Shell")
    for s in [1, -1]:
        y = -5.16
        frame(-5.56, y, 2.41, 1.79, 1.99, 3)
        door(0, y)
        for t in [-1, 1]:
            frame(t * 1.49, y, 2.41, 1.31, 1.99)
        if s == 1:
            frame(5.56, y, 2.41, 1.79, 1.99, 3)
            box("black", 0, y - 0.09, 4.29, 3.34, 0.19, 0.53)
            sign("VIRSERUM", 0, y - 0.2, 4.29, 2.94, "ivory")
            box("ochre", 2.58, y - 0.15, 1.43, 0.46, 0.32, 0.61)
            box("black", 2.58, y - 0.317, 1.54, 0.34, 0.035, 0.046)
            for x in [-5.64, 5.64]:
                # Half-round roof lights with radial glazing bars.
                for mat, rad, depth in [("ivory", 0.76, -4.99), ("pane", 0.65, -5.015)]:
                    face(
                        mat,
                        [
                            (
                                x + rad * cos(j * pi / 20),
                                depth,
                                6.39 + rad * sin(j * pi / 20) * 0.87,
                            )
                            for j in range(21)
                        ],
                    )
                for j in range(1, 6):
                    a = j * pi / 6
                    beam(
                        "leaf",
                        (x, 6.39),
                        (x + 0.65 * cos(a), 6.39 + 0.56 * sin(a)),
                        -5.035,
                        0.035,
                        0.04,
                    )
                box("ivory", x, -4.945, 6.38, 1.62, 0.39, 0.101)
        else:
            door(5.56, y)
            box("sheet", 5.56, -5.6, 3.69, 2.02, 1.27, 0.13, roll=0.12)
        # Central raised bay cuts through both long roof slopes.
        box("oxblood", 0, -4.11, 6.86, 5.76, 2.18, 3.31)
        for t in [-1, 1]:
            frame(t * 1.41, -5.24, 6.93, 1.28, 1.98)
            beam("ivory", (t * 3.47, 5.21), (t * 2.88, 8.64), -5.31, 0.155, 0.19)
            face(
                "oxblood",
                [
                    (t * 2.82, -5.22, 5.22),
                    (t * 3.43, -5.22, 5.22),
                    (t * 2.82, -5.22, 8.51),
                ][::t],
            )
        box("ivory", 0, -5.32, 8.58, 5.92, 0.17, 0.13)
        box("sheet", 0, -4.2, 8.69, 6.09, 2.6, 0.128, roll=0.072)
        turn("Platform" if s == 1 else "Street", 0 if s == 1 else pi)
    for s in [-1, 1]:
        for x in [-2.72, 0, 2.72]:
            frame(x, -8.22, 7.01, 1.45, 2)
            if x != 2.72:
                frame(x, -8.13, 2.42, 1.42, 2)
            else:
                door(x, -8.13)
        for a, c in zip(profile, profile[1:]):
            beam("ivory", a, c, -8.42, 0.14, 0.13)
        turn("End" + str(s), s * pi / 2)
    finish("Station", (-15, 0, 0))


def shed():
    for x in np.linspace(-13.46, 13.46, 12):
        for y in [-3.88, 3.59]:
            box("stone", x, y, 0.51, 0.51, 0.56, 1.02)
            box("tar", x, y, 1.04, 0.67, 0.67, 0.13)
    box("timber", 0, 0, 1.16, 28, 8, 0.27)
    box("oxblood", 0, 0, 3.18, 28, 8, 3.95)
    for s in [-1, 1]:
        for j in range(140):
            box("oxblood", -13.9 + j * 0.2, s * 4.014, 3.21, 0.184, 0.078, 3.79)
        face(
            "oxblood",
            [(14 * s, -4 * s, 5.11), (14 * s, 4 * s, 5.11), (14 * s, 0, 7.33)],
        )
        box("tile", 0, s * 2.43, 6.02, 29.3, 5.59, 0.18, roll=-s * 0.5)
        for i in range(119):
            box(
                "tile",
                -14.51 + i * 0.245,
                s * 2.43,
                6.14,
                0.107,
                5.59,
                0.078,
                roll=-s * 0.5,
            )
        box("tar", 0, s * 4.87, 4.68, 29.5, 0.146, 0.19)
        for t in [-1, 1]:
            box("tar", t * 14.64, s * 2.43, 6.02, 0.124, 5.64, 0.204, roll=-s * 0.5)
        for j in range(5):
            box("timber", 0, s * (4.14 + j * 0.264), 1.21, 28.17, 0.251, 0.19)
        for j in range(12):
            box("tar", -13.61 + j * 2.47, s * 4.34, 1.05, 0.19, 1.83, 0.21)
    box("tile", 0, 0, 7.39, 29.51, 0.27, 0.25)
    group("RaisedStore")
    for a in [0, pi]:
        for x in [-10.65, 0, 10.65]:
            box("tar", x, -4.11, 2.78, 3.39, 0.16, 3.03)
            for j in range(16):
                box("red", x - 1.49 + j * 0.199, -4.23, 2.75, 0.189, 0.081, 2.8)
            for s in [-1, 1]:
                for z in [1.71, 3.84]:
                    box("iron", x + s * 1.11, -4.29, z, 0.96, 0.04, 0.066)
            box("black", x, -4.29, 2.75, 0.055, 0.05, 2.86)
            box("iron", x, -4.23, 4.38, 4.27, 0.14, 0.091)
        for x in [-5.16, 5.16]:
            frame(x, -4.14, 3.14, 0.96, 1.45)
        for j in range(7):
            box("timber", 2.51, -5.39 - j * 0.29, 1.14 - j * 0.17, 1.32, 0.31, 0.14)
        turn("Loading" + str(round(a)), a)
    for x in [-14, 14]:
        for y in [-1.23, 1.23]:
            box("ivory", x, y, 3.37, 0.17, 1.24, 1.43)
            box("glass", x * 1.007, y, 3.37, 0.09, 1.05, 1.24)
    group("Ends")
    finish("Goods", (21, 0, 0))


def rounded(x, y, z, w, h, mat, rad=0.11):
    coords = []
    for j in range(4):
        for k in range(5):
            a = (j + k / 4) * pi / 2
            coords.append(
                (
                    x + (1 if j in (0, 3) else -1) * (w / 2 - rad) + rad * cos(a),
                    y,
                    z + (1 if j < 2 else -1) * (h / 2 - rad) + rad * sin(a),
                )
            )
    face(mat, coords)


def coach():
    # Rounded plan with tapered roof shoulders.
    def ring(inset, z):
        points = []
        radius = 0.51 - inset
        for j in range(4):
            for k in range(8):
                a = (j + k / 7) * pi / 2
                points.append(
                    (
                        (1 if j in (0, 3) else -1) * 7.42 + radius * cos(a),
                        (1 if j < 2 else -1) * 0.84 + radius * sin(a),
                        z,
                    )
                )
        return points

    last = ring(0, 0.62)
    for z, offset, mat in [
        (1.61, 0, "orange"),
        (2.84, 0, "honey"),
        (2.92, 0.025, "orange"),
        (3.14, 0.167, "silver"),
        (3.28, 0.421, "silver"),
    ]:
        nxt = ring(offset, z)
        for j in range(len(nxt)):
            face(mat, [last[j - 1], last[j], nxt[j], nxt[j - 1]], 2)
        last = nxt
    face("silver", last, 2)
    box("black", 0, 0, 0.593, 15.03, 2.46, 0.18)
    for x in [-5.86, -4.34, 4.34, 5.86]:
        box("iron", x, 0, 0.44, 1.25, 1.54, 0.41)
        for s in [-1, 1]:
            for j in range(20):
                a = j * pi / 10
                box(
                    "iron",
                    x + 0.313 * cos(a),
                    s * 0.48,
                    0.36 + 0.313 * sin(a),
                    0.128,
                    0.137,
                    0.103,
                    pitch=-a,
                )
    for x in [-5.4, -2, 2, 5.4]:
        box("zinc", x, 0, 3.32, 0.54, 0.49, 0.109)
    group("Body")
    for a in [0, pi]:
        for i in range(7):
            x = (i - 3) * 1.46
            rounded(x, -1.36, 2.19, 1.17, 0.94, "black")
            rounded(x, -1.37, 2.19, 1.05, 0.82, "pane")
        for s in [-1, 1]:
            rounded(s * 6.92, -1.36, 2.2, 0.72, 0.92, "black")
            for j in [-1, 1]:
                x = 5.83 * s + j * 0.275
                box("rust", x, -1.365, 1.74, 0.547, 0.04, 2.11)
                box("honey", x, -1.389, 2.19, 0.51, 0.02, 1.17)
                box("orange", x, -1.389, 1.16, 0.51, 0.02, 0.87)
                rounded(x, -1.405, 2.19, 0.365, 0.81, "pane", 0.073)
            box("iron", s * 5.83, -1.39, 0.596, 1.22, 0.29, 0.097)
        for j in range(4):
            box("rust", 0, -1.355, 0.81 + j * 0.207, 10.51, 0.029, 0.023)
        turn("Saloon" + str(round(a)), a)
        for j in [-1, 0, 1]:
            rounded(j * 0.648, -7.938, 2.19, 0.624, 0.99, "black")
            rounded(j * 0.648, -7.949, 2.19, 0.54, 0.86, "pane")
            x = j * 0.826
            z = 2.98 if not j else 0.94
            rounded(x, -7.96, z, 0.255, 0.255, "zinc", 0.126)
            rounded(x, -7.967, z, 0.182, 0.182, "light", 0.09)
        box("black", 0, -8.046, 0.794, 0.43, 0.42, 0.23)
        turn("Cab" + str(round(a)), a + pi / 2)
    finish("Railbus", (4, -15.8, 0.002))


def grove():
    # Irregular crowns with lighter foliage at the tips.
    for x, y, h in [
        (-38, 6, 9),
        (-32, 13, 12),
        (-25, 14, 9),
        (-9, 14, 10),
        (2, 12, 8),
        (10, 13, 9),
        (31, 14, 12),
        (39, 10, 8),
    ]:
        box("bark", x, y, h * 0.29, 0.37, 0.38, h * 0.61)
        for k in range(5):
            a = k * 2 * pi / 5
            box(
                "bark",
                x + 0.81 * cos(a),
                y + 0.81 * sin(a),
                h * 0.46,
                0.16,
                0.17,
                3.8,
                pitch=0.57,
                yaw=a,
            )
            cx, cy = x + 1.6 * cos(a), y + 1.6 * sin(a)
            if k == 4:
                cx, cy = x, y
            last = None
            for z, rad in [
                (-1, 0.16),
                (-0.58, 0.85),
                (0.05, 1),
                (0.64, 0.74),
                (1, 0.19),
            ]:
                ring = []
                for j in range(9):
                    u = 2 * pi * j / 9
                    size = rad * r(1.63, 2.54)
                    ring.append(
                        (
                            cx + size * cos(u),
                            cy + size * sin(u),
                            h * (0.67 + z * 0.26 + 0.13 * (k == 4)) + r(-0.36, 0.36),
                        )
                    )
                if last:
                    for j in range(9):
                        face(
                            "moss" if r(0, 1) < 0.38 + 0.29 * z else "pine",
                            [last[j - 1], last[j], ring[j], ring[j - 1]],
                            2,
                        )
                else:
                    face("pine", ring[::-1])
                last = ring
            face("moss", ring)
    group("Grove")


def yard():
    box("grass", 0, -3, -0.37, 86, 42, 0.39)
    box("ballast", 0, -13, -0.235, 86, 12, 0.19)
    box("gravel", 0, 3, -0.066, 86, 26, 0.122)
    box("asphalt", 0, -21.38, -0.095, 86, 5, 0.18)
    for x in range(-42, 43, 2):
        box("stone", x, -9.88, -0.093, 1.986, 0.22, 0.186)
    for y in [-11.9, -15.8]:
        for i in range(119):
            x = -42.48 + i * 0.72
            box("timber", x, y, -0.149, 0.192, 1.94, 0.104, yaw=r(-0.022, 0.022))
        for s in [-1, 1]:
            line = y + s * 0.478
            for z, d, h, mat in [
                (-0.096, 0.131, 0.02, "rust"),
                (-0.053, 0.032, 0.089, "rust"),
                (-0.014, 0.065, 0.028, "zinc"),
            ]:
                box(mat, 0, line, z, 86, d, h)
        for i in range(470):
            box(
                "old" if i % 2 else "stone",
                r(-42.9, 42.9),
                y + r(-1.41, 1.41),
                -0.127,
                r(0.031, 0.131),
                0.077,
                0.041,
                yaw=r(0, 3),
            )
    group("NarrowGauge")
    for x in [-31, -3, 13, 35]:
        box("iron", x, -8.92, 2.55, 0.107, 0.107, 5.11)
        box("iron", x, -9.26, 5.11, 0.064, 0.74, 0.064)
        box("shade", x, -9.57, 4.91, 0.516, 0.52, 0.094)
        box("light", x, -9.57, 4.76, 0.23, 0.23, 0.219)
    for i in range(440):
        x, y = r(-42, 42), r(-18.64, -17.29)
        for j in range(3):
            box(
                "sage",
                x + j * 0.054,
                y,
                0.01,
                0.024,
                0.021,
                r(0.18, 0.37),
                pitch=r(-0.72, 0.72),
                yaw=r(0, 3),
            )
    group("Verge")
    box("booth", -3, 4, 1.22, 1.04, 1.11, 2.44)
    for s in [-1, 1]:
        box("glass", -3 + s * 0.523, 4, 1.47, 0.034, 0.84, 1.45)
        box("pane", -3, 4 + s * 0.563, 1.43, 0.83, 0.03, 1.28)
    sign("TELEFON", -3, 3.421, 2.253, 0.835, "ivory")
    group("Telephone")
    grove()
    # Manual point indicator, a static exhibit beside the goods road.
    box("iron", 30, -10.98, 0.058, 0.53, 1.31, 0.16)
    box("leaf", 30, -10.55, 0.21, 0.33, 0.32, 0.38)
    beam("iron", (30, 0.33), (30.89, 0.59), -10.55, 0.082, 0.08)
    for j in range(2):
        rim = [
            (30.87 + 0.263 * cos(k * pi / 16), -10.61, 0.581 + 0.263 * sin(k * pi / 16))
            for k in range(16 * j, 16 * j + 17)
        ]
        face("honey" if j == 0 else "booth", rim)
    for i in range(215):
        x = r(-42, 42)
        y = r(-9.51, -7.76)
        box("ballast", x, y, 0.001, r(0.04, 0.31), 0.067, 0.01, yaw=r(-2, 2))
    group("PlatformEdge")
    finish("Ground", (0, 0, 0))


if __name__ == "__main__":
    station()
    shed()
    coach()
    yard()
    whole.apply_transform(Y_UP)
    whole.export("Virserum.glb")
