"""Run from this directory. X east, Y north, Z up before GLB export."""

from pathlib import Path
import sys
from math import pi, cos, sin, atan2, hypot, sqrt
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "asens-by"))
import build as b
from build import box, face, group, save, r, paint
from farm import lump

paint("plaster", [226, 220, 201])
paint("tar", [52, 46, 43], True)
paint("oak", [74, 55, 43], True)
paint("slate", [108, 103, 98], True)
paint("mortar", [73, 70, 64])
paint("brass", [200, 151, 72], rough=0.42)
paint("granite", [161, 151, 143])
paint("matte", [38, 41, 38])
paint("hedge", [66, 82, 39])


def shingles(name, color):
    # Offset joints and shadow under each course, grain and uneven weathering.
    paint(name, color)
    y, x = np.indices((512, 512))
    row = y // 64
    u = (x + 32 * (row % 2)) % 512
    a = b.rng.uniform(0.82, 1.14, (8, 8))[row, u // 64]
    a *= np.where(u % 64 < 3, 0.55, 1)
    a *= np.where(y % 64 < 6, 0.52 + 0.07 * (y % 64), 1)
    a *= (
        1
        + 0.10 * b.rng.standard_normal((8, 512))[row, x]
        + 0.065 * b.rng.standard_normal(x.shape)
    )
    field = np.asarray(Image.fromarray(b.noise(6, 7)).resize((512, 512)))
    a *= 1 + 0.12 * field
    rgb = a[:, :, None] * color
    rgb[field > 1.3] *= [0.71, 0.89, 0.76]
    b.materials[name].baseColorTexture = Image.fromarray(
        rgb.clip(0, 255).astype("uint8")
    )


shingles("falurod", [145, 52, 36])
shingles("pitch", [69, 59, 54])
shingles("silver", [133, 125, 113])


def rotate(name, x, y, a):
    for verts, _, _ in b.parts.values():
        verts[:] = [
            (x + u * cos(a) - v * sin(a), y + u * sin(a) + v * cos(a), z)
            for u, v, z in verts
        ]
    group(name)


def loft(mat, x, y, profile, n=4):
    last = None
    for z, rad in profile:
        ring = [
            (
                x + rad * cos((i + 0.5) * 2 * pi / n) / cos(pi / n),
                y + rad * sin((i + 0.5) * 2 * pi / n) / cos(pi / n),
                z,
            )
            for i in range(n)
        ]
        if last:
            for j in range(n):
                face(mat, [last[j - 1], last[j], ring[j], ring[j - 1]], 1.65)
        last = ring
    face(mat, ring, 1.6)


def roof(x, y, z, w, d, rise, mat):
    reach = d / 2 + 0.39
    a = atan2(rise, d / 2)
    for s in [-1, 1]:
        box(
            mat,
            x,
            y + s * reach / 2,
            z + rise * (0.5 - 0.39 / d),
            w + 0.85,
            reach / cos(a),
            0.18,
            roll=-s * a,
        )
        box("tar", x, y + s * reach, z - 0.39 * rise * 2 / d, w + 0.93, 0.14, 0.23)
        for t in [-1, 1]:
            box(
                "tar",
                x + t * (w / 2 + 0.43),
                y + s * reach / 2,
                z + rise * (0.5 - 0.39 / d),
                0.12,
                reach / cos(a),
                0.23,
                roll=-s * a,
            )
        if mat == "tile":
            count = round(w / 0.2) + 4
            for i in range(count):
                box(
                    "tile",
                    x - w / 2 - 0.31 + i * 0.2,
                    y + s * reach / 2,
                    z + rise * (0.5 - 0.39 / d) + 0.137,
                    0.105,
                    reach / cos(a),
                    0.11,
                    roll=-s * a,
                )
            for i in range(1, round(reach / cos(a) / 0.365)):
                box(
                    "damp",
                    x,
                    y + s * i * 0.365 * cos(a),
                    z + rise - i * 0.365 * sin(a) + 0.127,
                    w + 0.7,
                    0.026,
                    0.026,
                )
    box(mat, x, y, z + rise + 0.09, w + 0.91, 0.26, 0.23)


def hall(x, y, w, d, h, rise, mat, top):
    box("stone", x, y, 0.23, w + 0.17, d + 0.17, 0.46)
    box(mat, x, y, h / 2 + 0.21, w, d, h - 0.42)
    for s in [-1, 1]:
        face(
            mat,
            [
                (x + s * w / 2, y - s * d / 2, h),
                (x + s * w / 2, y + s * d / 2, h),
                (x + s * w / 2, y, h + rise),
            ],
            1.65,
        )
        box(
            "mortar" if mat == "plaster" else "damp",
            x,
            y + s * d / 2,
            0.49,
            w,
            0.07,
            0.155,
        )
        box(
            "iron",
            x + w / 2 - 0.23,
            y + s * (d / 2 + 0.065),
            h / 2,
            0.105,
            0.115,
            h - 0.17,
        )
        if mat == "falurod":
            for j in range(6):
                box(
                    "red",
                    x + w * (j / 5 - 0.5),
                    y + s * (d / 2 + 0.062),
                    h / 2 + 0.21,
                    0.16,
                    0.17,
                    h - 0.36,
                )
    roof(x, y, h, w, d, rise, top)


def arch(x, y, z, w, h, curve, shut=False):
    for radius, front, mat in [
        (w / 2 + 0.112, y - 0.058, "lime"),
        (w / 2, y - 0.09, "lime" if shut else "glass"),
    ]:
        pts = [
            (x - radius, front, z - radius + w / 2),
            (x + radius, front, z - radius + w / 2),
        ]
        pts.extend(
            (x + radius * cos(i * pi / 16), front, z + h + curve * sin(i * pi / 16))
            for i in range(17)
        )
        face(mat, pts)
    box("lime", x, y - 0.105, z - 0.09, w + 0.32, 0.22, 0.115)
    if shut:
        box("stone", x, y - 0.115, z + h / 2, 0.025, 0.02, h + curve)
        return
    for j in range(-2, 3):
        length = h + curve * sqrt(1 - (j / 3) ** 2)
        box(
            "lime",
            x + j * w / 6,
            y - 0.111,
            z + length / 2,
            0.065 if not j else 0.023,
            0.035,
            length,
        )
    for j in range(1, 9):
        box("lime", x, y - 0.112, z + h * j / 9, w, 0.039, 0.023)


def tower(v):
    x = -10.6
    base = "pitch" if v else "falurod"
    box("stone", x, 0, 0.24, 6.17, 6.17, 0.48)
    box(base, x, 0, 6.91, 6, 6, 13)
    loft("pitch" if v else "silver", x, 0, [(13.21, 3.38), (13.83, 2.95)])
    box("tar", x, 0, 15.26, 5.94, 5.94, 3)
    group("TowerBody")
    for j in range(4):
        for u in [-1.4, 1.4]:
            arch(u, -2.99, 14.23, 1.22, 1.24 if v else 1.37, 0.57 if v else 0.001, True)
            if not v:
                for mat, rad, y in [("lime", 0.208, -3.02), ("tar", 0.153, -3.04)]:
                    face(
                        mat,
                        [
                            (
                                u + rad * cos(i * pi / 10),
                                y,
                                11.31 + rad * sin(i * pi / 10),
                            )
                            for i in range(20)
                        ],
                    )
        rotate("Belfry" + str(j), x, 0, j * pi / 2)
    if v:
        loft(
            "pitch",
            x,
            0,
            [
                (16.71, 3.45),
                (17, 3.08),
                (17.65, 2.71),
                (18.46, 2.45),
                (18.96, 2.16),
                (19.45, 1.36),
            ],
        )
        loft(
            "tar", x, 0, [(19.4, 1.61), (19.68, 1.47), (21.64, 1.47), (21.81, 1.72)], 8
        )
        group("LanternBody")
        for j in range(8):
            arch(0, -1.47, 19.93, 0.72, 1.02, 0.37, True)
            rotate("Lantern" + str(j), x, 0, j * pi / 4)
        loft("pitch", x, 0, [(21.8, 1.78), (22.39, 1.29), (27.93, 0.08)], 8)
        tip = 28
    else:
        loft("silver", x, 0, [(16.71, 3.45), (25.4, 0.048)])
        for s in [-1, 1]:
            for t in [-1, 1]:
                loft("silver", x + s * 2.7, t * 2.7, [(16.75, 0.65), (19.08, 0.04)])
                box("iron", x + s * 2.7, t * 2.7, 19.35, 0.04, 0.04, 0.72)
        tip = 25.4
    box("iron", x, 0, tip + 0.59, 0.067, 0.067, 1.52)
    box("brass", x, 0, tip + 1.01, 0.92, 0.075, 0.064)
    group("WestTower")


def portal(x, y, porch):
    for i in range(3):
        box(
            "granite",
            x,
            y - 0.27 - i * 0.34,
            0.068 * (3 - i),
            2.49,
            0.4,
            0.136 * (3 - i),
        )
    box("matte", x, y - 0.06, 1.68, 2, 0.15, 2.6)
    for s in [-1, 1]:
        # Clip each diagonal board against the threshold and lintel.
        for j in range(17):
            low = 0.39 + j * 0.191
            high = low + 0.184
            poly = [
                (0.009, low),
                (0.96, low - 0.51),
                (0.96, high - 0.51),
                (0.009, high),
            ]
            for limit, side in [(0.41, 1), (2.98, -1)]:
                clipped = []
                for a, c in zip(poly[-1:] + poly[:-1], poly):
                    inside = lambda pt: side * (pt[1] - limit) >= 0
                    if inside(a) != inside(c):
                        clipped.append(
                            (
                                a[0] + (c[0] - a[0]) * (limit - a[1]) / (c[1] - a[1]),
                                limit,
                            )
                        )
                    if inside(c):
                        clipped.append(c)
                poly = clipped
            if len(poly) >= 3:
                face("oak", [(x + s * u, y - 0.166, z) for u, z in poly[::s]])
        box("iron", x + s * 0.175, y - 0.206, 1.479, 0.145, 0.081, 0.037)
        box("lime" if porch else "damp", x + s * 1.08, y - 0.16, 1.73, 0.26, 0.32, 2.95)
        box("iron", x + s * 0.123, y - 0.2, 1.46, 0.045, 0.086, 0.25)
    if porch:
        box("lime", x, y - 0.11, 3.08, 2.67, 0.41, 0.35)
        face(
            "lime",
            [(x - 1.42, y - 0.44, 3.2), (x + 1.42, y - 0.44, 3.2), (x, y - 0.44, 3.96)],
        )
        for s in [-1, 1]:
            box("tar", x + 0.81 * s, y - 0.12, 3.55, 1.83, 0.91, 0.14, pitch=s * 0.48)
            box("iron", x + 1.37 * s, y - 0.36, 2.8, 0.22, 0.23, 0.39)
            box("lime", x + 1.37 * s, y - 0.39, 2.8, 0.188, 0.243, 0.28)


def haurida():
    hall(0, 0, 16, 8.5, 6.15, 5.37, "falurod", "tile")
    hall(10.67, 0, 5.36, 7.26, 5.39, 4.59, "plaster", "tile")
    hall(10.54, 4.75, 4.48, 3.65, 3.17, 2.16, "plaster", "tile")
    for x in [-1.65, 1.53, 4.73]:
        arch(x, -4.34, 2, 1.18, 2.08, 0.32)
    b.window(-6.48, -4.33, 3.14, 1.04, 1.13, 3)
    b.window(10.48, -3.71, 3, 1.09, 1.99, 4)
    group("NaveAndChoir")
    b.window(0, -13.43, 2.79, 1.14, 2.18, 4)
    rotate("EastLight", 0, 0, pi / 2)
    tower(False)
    box("falurod", -11.34, 0, 2.12, 8.13, 8.29, 4.24)
    loft("silver", -11.34, 0, [(4.14, 4.35), (5.66, 2.81)])
    b.window(-10.94, -4.21, 2.28, 1.2, 1.66, 3)
    group("TowerSkirt")
    box("falurod", -4.39, -4.86, 1.81, 3.14, 1.38, 3.6)
    portal(-4.39, -5.56, True)
    group("SouthEntry")
    roof(0, 0, 3.51, 1.42, 3.14, 0.79, "pitch")
    rotate("EntryRoof", -4.39, -4.91, pi / 2)
    grounds(False)
    save("Haurida")


def vireda():
    hall(1, 0, 18, 9, 6.43, 5.94, "falurod", "pitch")
    hall(7, 5.52, 5.85, 4.15, 4, 2.61, "plaster", "pitch")
    group("Nave")
    hall(0, 0, 8.5, 7.24, 6.39, 5.13, "falurod", "pitch")
    rotate("NorthArm", 0.14, 6.23, pi / 2)
    for mat, z0, z1, rad in [("stone", 0, 0.47, 4.18), ("plaster", 0.47, 6.16, 4.12)]:
        for i in range(24):
            a, c = pi * (i / 24 - 0.5), pi * ((i + 1) / 24 - 0.5)
            face(
                mat,
                [
                    (10 + rad * cos(u), rad * sin(u), z)
                    for u, z in [(a, z0), (c, z0), (c, z1), (a, z1)]
                ],
                2,
            )
    loft("pitch", 10, 0, [(6.11, 4.39), (10.77, 0.06)], 32)
    for x in [-5.46, 0, 5.42]:
        b.window(x, -4.59, 3.27, 1.29, 2.83, 5)
    portal(8.61, -4.515, False)
    group("ApseAndLights")
    tower(True)
    for side in (-1, 1):
        for end in (-1, 1):
            u, v = -10.69 + end * 3.095, side
            pts = [(u, v * 2.86, 6.37), (u, v * 4.54, 6.37), (u, v * 2.86, 8.52)]
            face("falurod", pts if end * side == 1 else pts[::-1])
    box("falurod", -10.69, 0, 3.26, 6.19, 9, 6.42)
    for s in [-1, 1]:
        box("pitch", -10.78, s * 3.86, 7.26, 7.06, 3.6, 0.18, roll=-s * 0.91)
        box("falurod", -14.79, s * 2.54, 2.46, 0.4, 0.52, 5.65, pitch=0.49)
        box("stone", -16.11, s * 2.54, 0.21, 0.78, 0.85, 0.42)
        box("falurod", -11.82 + s * 1.69, -5.19, 2.53, 0.39, 0.45, 5.11, roll=-0.29)
    portal(-11.82, -4.515, False)
    group("TowerBase")
    b.window(0, -13.87, 3.55, 1.05, 1.58, 3)
    rotate("WestLight", 0, 0, -pi / 2)
    grounds(True)
    save("Vireda")


def grounds(v):
    gate = 8.6 if v else -4.39
    box("grass", 0, 0, -0.106, 42, 30, 0.21)
    box("gravel", gate, -10, 0.009, 2.94, 10, 0.018)

    def line(x):
        return -7.12 if not v else -7.15 - 2.85 * sin(pi * (x + 12) / 23)

    for i in range(58):
        x = -14.5 + 0.5 * i
        face(
            "gravel",
            [
                (u, line(u) + offset, 0.034)
                for u, offset in [
                    (x, -0.89),
                    (x + 0.5, -0.89),
                    (x + 0.5, 0.89),
                    (x, 0.89),
                ]
            ],
            2,
        )
    if v:
        box("gravel", 13.47, -6.8, 0.008, 1.95, 12.2, 0.015, yaw=-0.73)
    box("gravel", 0, -13.95, 0.027, 42, 2.1, 0.035)
    for x in ([-11.8, 8.6] if v else [-4.39]):
        box("gravel", x, -5.43, 0.022, 2.5, 2.13, 0.016)
    for i in range(320):
        x = r(-13.4, 14)
        box("rut", x, line(x) + r(-0.86, 0.86), 0.037, 0.066, 0.048, 0.015, yaw=r(0, 3))
    group("Paths")
    for j in range(57):
        x = -20.42 + j * 0.73
        if abs(x - gate) < 1.9:
            continue
        for k in range(3):
            box(
                "stone" if k < 2 else "granite",
                x + r(-0.06, 0.06),
                -12.48,
                0.16 + 0.309 * k,
                0.725,
                r(0.63, 0.78),
                r(0.3, 0.34),
                pitch=r(-0.065, 0.065),
            )
    for s in [-1, 1]:
        box("granite", gate + s * 1.49, -12.48, 0.876, 0.54, 0.56, 1.752)
        loft("granite", gate + s * 1.49, -12.48, [(1.74, 0.284), (1.86, 0.04)])
        for z in [0.16, 1.09]:
            box("iron", gate + s * 0.608, -12.48, z, 1.18, 0.069, 0.056)
        for i in range(9):
            x = gate + s * (0.063 + 0.135 * i)
            box("iron", x, -12.48, 0.672, 0.026, 0.044, 1.15)
            for j in [-1, 1]:
                box(
                    "iron",
                    x + 0.034 * j,
                    -12.48,
                    1.18,
                    0.018,
                    0.035,
                    0.191,
                    pitch=-j * 0.38,
                )
    group("GateAndWall")
    if not v:
        for j in range(3):
            for i in range(5):
                x, y = 15.46 + j * 2.1, -4 + i * 2.1
                box("mortar", x, y, 0.11, 0.39, 1.07, 0.22)
                box("stone", x, y, r(0.48, 0.58), 0.24, 0.91, r(0.71, 0.95))
    else:
        for j in range(4):
            box("hedge", 15.3 + j * 1.6, 4, 0.34, 0.54, 16, 0.68)
    for x in [-17.96, 17.92]:
        box("bark", x, -9.6, 2.31, 0.53, 0.52, 4.64)
        for i in range(7):
            a = i * 2 * pi / 7
            box(
                "bark",
                x + 0.95 * cos(a),
                -9.6 + 0.95 * sin(a),
                4.34,
                0.19,
                0.19,
                3.11,
                pitch=0.78,
                yaw=a,
            )
            lump(
                "hedge" if i % 2 else "leaf",
                x + 1.68 * cos(a),
                -9.6 + 1.68 * sin(a),
                r(5.3, 6.47),
                2.25,
                2.12,
                2.74,
            )
        lump("leaf", x, -9.6, 7.74, 2.74, 2.7, 2.85)
    if v:
        box("ash", -2.8, -5.42, 0.51, 2.17, 0.47, 0.12)
        for x in [-3.61, -1.99]:
            box("iron", x, -5.42, 0.26, 0.09, 0.42, 0.52)
        for z in [0.81, 1.03]:
            box("ash", -2.8, -5.16, z, 2.17, 0.08, 0.19)
    group("Churchyard")


if __name__ == "__main__":
    haurida()
    vireda()
