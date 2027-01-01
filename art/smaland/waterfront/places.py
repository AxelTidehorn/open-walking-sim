"""Småland infrastructure, batch export in local metres. Z up before GLB export."""

from pathlib import Path
import sys
from math import cos, sin, pi, hypot, atan2
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(root / "bridges"), str(root / "asens-by"), str(root / "schools")]
from bridges import (
    b,
    box,
    face,
    group,
    save,
    paint,
    r,
    post,
    beam,
    lump,
    reeds,
    rail,
    finish,
)
from build import rng

for k, c in dict(
    chalk=(239, 233, 214),
    verdigris=(87, 128, 119),
    roof=(163, 61, 34),
    coalpine=(37, 64, 46),
    leaf=(78, 113, 47),
    wood=(133, 125, 108),
    soot=(54, 48, 42),
    trim=(39, 77, 64),
    basalt=(116, 102, 91),
    ochreplaster=(222, 204, 165),
).items():
    paint(k, c, k == "wood")
    m = b.materials[k]
    m.baseColorTexture = Image.blend(
        m.baseColorTexture, Image.new("RGB", (256, 256), c), 0.46
    ).resize((128, 128))


def masonry(key, rgb, nw, nh, tint):
    y, x = np.indices((512, 512))
    y = y * nh / 512
    x = x * nw / 512 + 0.5 * (y.astype(int) % 2)
    val = rng.uniform(0.8, 1.14, (nh, nw))[y.astype(int), x.astype(int) % nw]
    val[(x % 1 < 0.035) | (y % 1 < 0.084)] = tint
    val += rng.normal(0, 0.073, x.shape)
    val -= (
        np.maximum(
            0.0, np.asarray(Image.fromarray(b.noise(59, 4)).resize((512, 512))) - 0.75
        )
        * 0.14
    )
    paint(key, rgb)
    b.materials[key].baseColorTexture = Image.fromarray(
        np.clip(val[:, :, None] * rgb, 0, 255).astype("uint8")
    ).resize((256, 256))


masonry("granite", [151, 139, 117], 5, 9, 0.55)
masonry("brickred", [146, 65, 41], 8, 24, 1.62)
masonry("pavers", [155, 147, 134], 7, 13, 0.55)
masonry("ashlar", [206, 190, 166], 5, 11, 0.72)


def stonebox(mat, x, y, z, w, d, h, scale):
    pts = [
        (x + w * i * 0.5, y + d * j * 0.5, z + h * k * 0.5)
        for k in [-1, 1]
        for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    ]
    for f in [
        [0, 3, 2, 1],
        [4, 5, 6, 7],
        [0, 1, 5, 4],
        [1, 2, 6, 5],
        [2, 3, 7, 6],
        [3, 0, 4, 7],
    ]:
        face(mat, [pts[i] for i in f], scale)


def tree(x, y, z, h, pine=False):
    post("iron", x, y, z, h * 0.93, h * 0.025, h * 0.009)
    for j in range(10):
        a = j * 2.4
        radius = h * (0.22 - 0.016 * j if pine else 0.21)
        mid = (
            x + radius * 0.61 * cos(a),
            y + radius * 0.61 * sin(a),
            z + h * (0.38 + 0.063 * j if pine else 0.59 + 0.039 * j),
        )
        beam("iron", (x, y, mid[2] - 0.19 * h), mid, 0.027 * h)
        lump(
            (
                ("coalpine" if j % 3 else "leaf")
                if pine
                else ("leaf" if j % 3 else "grass")
            ),
            *mid,
            radius,
            radius,
            0.16 * h
        )


def frustum(mat, z, h, w, t):
    p = [(x, y) for x, y in [(-1, -1), (1, -1), (1, 1), (-1, 1)]]
    for i in range(4):
        a, c = p[i - 1], p[i]
        face(
            mat,
            [
                (a[0] * w, a[1] * w, z),
                (c[0] * w, c[1] * w, z),
                (c[0] * t, c[1] * t, z + h),
                (a[0] * t, a[1] * t, z + h),
            ],
            2.5,
        )
    face(mat, [(x * t, y * t, z + h) for x, y in p], 2)


def ring(m, z, rad, width, n=24):
    for j in range(n):
        a = j * 2 * pi / n
        c = (j + 1) * 2 * pi / n
        beam(m, (rad * cos(a), rad * sin(a), z), (rad * cos(c), rad * sin(c), z), width)


def granna():
    # Five metres from the platform to the vent.
    box("wet", 0, 0, 0.13, 5.92, 5.92, 0.94, yaw=pi / 4)
    box("chalk", 0, 0, 0.855, 5.84, 5.84, 0.64, yaw=pi / 4)
    box("cement", 0, 0, 1.19, 5.89, 5.89, 0.088, yaw=pi / 4)
    post("chalk", 0, 0, 1.23, 3.21, 0.93, 0.697, 24)
    post("iron", 0, 0, 4.405, 0.08, 1.318, n=24)
    post("chalk", 0, 0, 4.485, 0.56, 0.655, n=16)
    post("glassblue", 0, 0, 5.045, 0.418, 0.61, n=16)
    for i in range(12):
        a = pi * i / 6
        post("iron", 1.25 * cos(a), 1.25 * sin(a), 4.47, 0.66, 0.021, n=6)
        for sign in [-1, 1]:
            u = a + sign * pi / 12
            beam(
                "coal",
                (0.62 * cos(a), 0.62 * sin(a), 5.04),
                (0.62 * cos(u), 0.62 * sin(u), 5.48),
                0.035,
            )
    ring("iron", 5.13, 1.25, 0.04)
    ring("iron", 4.79, 1.25, 0.029)
    post("verdigris", 0, 0, 5.461, 0.46, 0.745, 0.103, 16)
    post("coal", 0, 0, 5.91, 0.236, 0.09, n=12)
    post("verdigris", 0, 0, 6.14, 0.095, 0.169, 0.07, 12)
    for s in [-1, 1]:
        beam("zinc", (s * 0.88, 0, 4.46), (s * 2.43, 0, 4.46), 0.055)
        beam("iron", (s * 0.7, 0, 4.17), (s * 1.94, 0, 4.46), 0.032)
        box("salt", s * 2.44, 0, 4.46, 0.17, 0.13, 0.084)
        box("iron", -0.984, s * 0.215, 2.85, 0.052, 0.045, 3.31)
        for z in [2.1, 4.24]:
            box("iron", -0.802, s * 0.215, z, 0.42, 0.045, 0.045)
    for i in range(12):
        box("iron", -0.998, 0, 1.33 + i * 0.269, 0.04, 0.45, 0.04)
    box("iron", 0, -0.896, 1.827, 0.59, 0.133, 1.224, roll=-0.07)
    box("zinc", 0, -0.966, 1.818, 0.49, 0.038, 1.118, roll=-0.07)
    for j in range(9):
        box("wet", 0.124 + j * 0.03, -0.991, 1.47, 0.017, 0.024, r(0.077, 0.34))
    group("GrannaFyr")
    box("stone", 0, 9, 0.19, 4.92, 14, 0.77)
    box("gravel", 0, 9, 0.63, 2.31, 14, 0.16)
    for j in range(4):
        box("cement", 0, 2.83 + j * 0.316, 1.12 - 0.13 * j, 1.35, 0.336, 0.223)
    for s in [-1, 1]:
        for j in range(95):
            x = r(1.38, 3.35)
            z = 0.94 - (x - 1.38) * 0.41
            lump(
                ["stone", "wet", "sand", "basalt", "pink"][j % 5],
                s * x,
                r(2.94, 15.85),
                z - 0.19,
                r(0.35, 0.8),
                r(0.3, 0.78),
                r(0.25, 0.55),
            )
        for j in range(17):
            lump("wet", s * r(0.35, 2.3), r(-3.04, -1.16), 0.026, 0.49, 0.5, 0.34)
    group("Breakwater")
    finish("Granna", (0, 4, 26, 25))


def sparo():
    frustum("granite", -0.5, 1.4, 4.06, 4.03)
    frustum("chalk", 0.9, 16.3, 3.89, 3.48)
    for z, w in [(3.46, 3.91), (17.12, 3.69)]:
        box("salt", 0, 0, z, w * 2, w * 2, 0.24)
    box("iron", 0, 0, 17.33, 7.44, 7.44, 0.19)
    for i in range(4):
        a = i * pi / 2
        for z in [5.84, 10.36, 14.86]:

            def wall(u, v, w, d, h, m, depth):
                dist = 3.89 - (z + v - 0.9) * 0.41 / 16.3 + depth
                box(
                    m,
                    u * cos(a) + dist * sin(a),
                    u * sin(a) - dist * cos(a),
                    z + v,
                    w,
                    d,
                    h,
                    roll=-0.025,
                    yaw=a,
                )

            wall(0, 0, 1.22, 0.058, 1.54, "cement", 0.024)
            wall(0, -0.13, 0.718, 0.061, 0.931, "glass", 0.054)
            wall(0, -0.13, 0.044, 0.055, 0.95, "salt", 0.082)
            wall(0, -0.13, 0.752, 0.055, 0.045, "salt", 0.082)
            wall(0, -0.81, 1.33, 0.32, 0.11, "chalk", 0.135)
            for k in range(7):
                t = (k - 3) * 0.174
                wall(
                    t,
                    0.75 + 0.17 * cos((k - 3) * 0.48),
                    0.18,
                    0.075,
                    0.22,
                    "salt",
                    0.045,
                )
            for dx in [-2.26, 2.26]:
                wall(dx, -1.9, 0.05, 0.05, 0.37, "iron", 0.026)
    box("wood", 0, -3.91, 1.36, 1.55, 0.14, 2.62)
    for j in range(10):
        box("iron", -0.66 + j * 0.147, -3.99, 1.36, 0.017, 0.02, 2.57)
    for j in range(3):
        box("stone", 0, -4.12 - j * 0.35, 0.43 - 0.175 * j, 2.16, 0.38, 0.26)

    # Convex hip seams on a concave roof profile
    def roof(t):
        return 17.42 + 7.13 * t, 1.01 + 2.99 * (1 - t) ** 1.85

    for j in range(15):
        z, w = roof(j / 15)
        h, v = roof((j + 1) / 15)
        frustum("roof", z, h - z, w, v)
        for s in [-1, 1]:
            for k in [-1, 1]:
                beam("red", (s * w, k * w, z), (s * v, k * v, h), 0.085)
    for zoff in [0.202, 0.756]:
        z, w = roof(zoff)
        box(
            "iron",
            0,
            -w - 0.022,
            z,
            0.62,
            0.134,
            0.67,
            roll=-atan2(0.78 * (1 - zoff) ** 0.85, 1),
        )
        box(
            "glass",
            0,
            -w - 0.084,
            z,
            0.47,
            0.128,
            0.471,
            roll=-atan2(0.78 * (1 - zoff) ** 0.85, 1),
        )
    post("iron", 0, 0, 24.54, 0.46, 0.052)
    for s in [-1, 1]:
        for k in [-1, 1]:
            box("iron", s * 0.83, k * 0.83, 24.74, 0.043, 0.043, 0.4)
        box("iron", s * 0.83, 0, 24.94, 0.04, 1.67, 0.04)
        box("iron", 0, s * 0.83, 24.94, 1.67, 0.04, 0.04)
    group("SparoBak")
    box("basalt", 0, 0, -1.49, 26, 25, 2.62)
    for j in range(89):
        x, y = r(-12, 12), r(-12, 12)
        if abs(x) < 1.76 and y < 0:
            continue
        lump(
            "stone" if j % 4 else "lichen",
            x,
            y,
            -0.28,
            r(0.82, 2.53),
            r(0.83, 2.61),
            r(0.33, 1.02),
        )
    for j in range(14):
        tree((-1 if j % 2 else 1) * r(7, 12), r(-9, 12), -0.36, r(4.2, 9.3), True)
    for j in range(50):
        reeds(r(-11, 11), r(-11, 11), -0.23, r(0.5, 1.26))
    box("gravel", 0, -8, -0.091, 1.79, 9, 0.21)
    group("RockAndPines")
    save("Sparo")


def gate():
    # West face, water at zero. Open arch all the way through to the town.
    w = 4.9
    R = 1.58
    h = 5.34
    depth = 9
    for s in [-1, 1]:
        stonebox("ashlar", s * (R + w) / 2, depth / 2, 3.54, w - R, depth, 7.92, 2.52)
        stonebox(
            "granite",
            s * (R + w) / 2,
            depth / 2,
            0.53,
            w - R + 0.06,
            depth + 0.13,
            1.63,
            2.9,
        )
        for z in [3.42, 5.35, 7.16]:
            for i in [2.41, 4.14]:
                box("soot", s * i, -0.028, z, 0.18, 0.082, 0.23)
        for j in range(8):
            box("salt", s * 1.76, -0.069, 2.092 + j * 0.429, 0.363, 0.16, 0.409)
        for z in [2.25, 4.9]:
            box("stone", s * (R + w) / 2, -0.024, z, w - R, 0.05, 0.083)
    for j in range(22):
        a = j * pi / 22
        c = (j + 1) * pi / 22

        def pt(t, y, d=0):
            return (-(R + d) * cos(t), y, h + (R + d) * sin(t))

        face("granite", [pt(a, 0), pt(a, depth), pt(c, depth), pt(c, 0)], 2.3)
        for y in [0, depth]:
            p = [pt(a, y), pt(c, y), (pt(c, y)[0], y, 7.5), (pt(a, y)[0], y, 7.5)]
            face("ashlar", p if y == 0 else p[::-1], 2.52)
            y2 = y - 0.088 if y == 0 else y + 0.088
            stones = [
                pt(a + 0.003, y2),
                pt(c - 0.003, y2),
                pt(c - 0.003, y2, 0.39),
                pt(a + 0.003, y2, 0.39),
            ]
            face("salt" if j % 3 else "cement", stones if y == 0 else stones[::-1])
    stonebox("ashlar", 0, 4.5, 9.82, 9.8, 9, 4.65, 2.57)
    for z in [7.56, 8.981, 12.16]:
        box("cement", 0, 4.5, z, 10.06, 9.27, 0.146)
    for s in [-1, 1]:
        x = 1.46 * s
        box("basalt", x, -0.06, 9.745, 1.19, 0.148, 1.25)
        box("coal", x, -0.146, 9.739, 0.89, 0.075, 0.968)
        for dx in [-0.27, 0, 0.27]:
            box("iron", x + dx, -0.2, 9.74, 0.043, 0.073, 0.96)
        for j in range(5):
            box(
                "salt",
                x + 0.27 * (j - 2),
                -0.19,
                10.49 - 0.032 * (j - 2) ** 2,
                0.255,
                0.26,
                0.38,
                pitch=0.21 * (j - 2),
            )
        for x in [1.01, 2.03, 3.03, 4.08]:
            box("joint", s * x, -0.04, 8.21, 0.161, 0.099, 0.173)
    box("sand", 0, -0.116, 8.24, 2.74, 0.24, 1.21)
    for i in [-1, 1]:
        box("salt", 0, -0.247, 8.24 + i * 0.51, 2.81, 0.12, 0.19)
    box("coal", 0, 4.5, 12.29, 10.03, 9.18, 0.172)
    for j in range(7):
        box("stone", j * 1.42 - 4.26, 0.12, 12.44, 1.32, 0.68, 0.38)
    for s in [-1, 1]:
        box("cement", s * 2.35, 0.122, 12.74, 1.46, 0.92, 0.78)
        box("salt", s * 2.35, 0.122, 13.2, 1.63, 1.17, 0.23)
    block = 3.12
    stonebox("pavers", 0, 6, 1.785, block, 13, 0.29, 1.8)
    for x in [-0.76, 0.76]:
        box("cement", x, 4.5, 1.936, 0.368, 9.1, 0.017)
    for y in [2.36, 6.83]:
        post("iron", 0, y, 5.7, 1.24, 0.036)
        post("sun", 0, y, 5.46, 0.34, 0.177, n=6)
        post("coal", 0, y, 5.8, 0.21, 0.23, 0.06, 6)
    group("Gatehouse")
    for s in [-1, 1]:
        stonebox("granite", s * 12.45, 5.35, 2.37, 15.1, 8.12, 5.6, 4.14)
        box("grass", s * 12.45, 6.38, 5.23, 15.1, 6.14, 0.36)
        box("wet", s * 12.45, 1.26, 0.33, 15.1, 0.22, 1.18)
        for i in range(50):
            x = s * r(5.18, 19.86)
            lump(
                "leaf" if i % 3 else "grass",
                x,
                r(1.62, 3.4),
                5.17,
                0.54,
                0.67,
                r(0.18, 0.68),
            )
        tree(s * 13.85, 5.2, 5.23, 8)
        rail(5 * s if s > 0 else -20, 20 if s > 0 else -5, 8, 5.4, "iron")
    group("Ramparts")
    # Plank bridge with cross-braced timber bents and service lamps.
    for s in [-1, 1]:
        box("pine", s * 1.3, -17, 1.72, 0.23, 34.06, 0.31)
        for j in range(9):
            y = -0.54 - j * 4.12
            box("wood", s * 1.42, y, 1.33, 0.183, 0.22, 3.57)
            box("wet", s * 1.42, y, 0.15, 0.197, 0.235, 0.81)
            if j < 8:
                for k in [-1, 1]:
                    beam(
                        "wood",
                        (s * 1.42 + 0.135 * k, y, 0.97 + 0.76 * k),
                        (s * 1.42 + 0.135 * k, y - 4.12, 0.97 - 0.76 * k),
                        0.119,
                    )
            box("coal", s * 1.293, y, 2.72, 0.212, 0.176, 0.21)
            post("iron", s * 1.265, y, 2.63, 0.19, 0.139, 0.049, 8)
            box("line", s * 1.177, y, 2.61, 0.043, 0.148, 0.037)
            if s > 0:
                box("wood", 0, y, 1.5, 3.45, 0.22, 0.21)
        for z in [2.21, 2.98]:
            box("wood", s * 1.42, -17, z, 0.131, 34, 0.107)
        for j in range(8):
            beam(
                "wood",
                (s * 1.42, -0.54 - 4.12 * j, 2.22),
                (s * 1.42, -0.54 - 4.12 * (j + 1), 2.95),
                0.086,
            )
    for j in range(170):
        box("wood" if j % 7 else "pine", 0, -0.1 - j * 0.2, 1.89, 3.05, 0.195, 0.093)
    group("Ravelinsbron")
    finish("Vasterport", (0, -16, 41, 37))


def tower():
    # Tangential details stay radial on both drums.
    def panel(m, a, radius, z, width, height, thick=0.11):
        box(
            m, radius * cos(a), radius * sin(a), z, width, thick, height, yaw=a + pi / 2
        )

    post("granite", 0, 0, -0.21, 3.13, 7.05, n=48)
    post("brickred", 0, 0, 2.9, 40.86, 6.63, n=48)
    post("brickred", 0, 0, 43.74, 2.78, 6.68, 7.54, 48)
    post("brickred", 0, 0, 46.51, 17.92, 7.54, n=48)
    for z in [3, 11.67, 19.82, 28, 30.43, 37.4, 42.29, 43.38]:
        post("sand", 0, 0, z, 0.195, 6.78, n=48)
    for i in range(16):
        a = 2 * pi * i / 16
        for lo, hi in [(3.2, 19.73), (19.97, 29.24), (30.59, 37.54)]:
            panel("joint", a, 6.619, (hi + lo) / 2, 1.16, hi - lo)
            for s in [-1, 1]:
                panel(
                    "brickred", a + s * 0.093, 6.632, (hi + lo) / 2, 0.17, hi - lo, 0.27
                )
            for z in np.arange(lo + 1.79, hi, 4.05):
                panel("coal", a, 6.69, z, 1.013, 1.99)
                panel(
                    "glassblue" if (i + int(z)) % 5 else "zinc", a, 6.728, z, 0.88, 1.84
                )
                panel("salt", a, 6.752, z - 1.024, 1.1, 0.113, 0.237)
        panel("coal", a, 7.54, 53.42, 0.97, 5.47)
        for z in [51.83, 55.22]:
            panel("glassblue", a, 7.61, z, 0.83, 1.81)
        for j in [-1, 1]:
            panel("red", a + j * 0.081, 7.59, 59.24, 0.231, 5.05, 0.33)
        panel("brickred", a, 7.53, 64.41, 0.84, 1.05, 0.53)
        panel("sand", a, 7.54, 64.94, 0.98, 0.12, 0.627)
        if i % 4 == 0:
            x, y = 7.4 * cos(a), 7.4 * sin(a)
            post("zinc", x, y, 64.37, 3.64, 0.046)
            box("line", x + 0.956, y, 67.26, 1.92, 0.025, 1.24)
            box("green", x + 0.968, y, 67.31, 1.82, 0.034, 0.218)
    for i in range(48):
        a = i * 2 * pi / 48
        panel("joint", a, 7.27, 45.34, 0.62, 1.81)
        panel("sand", a + 0.065, 7.16, 45.06, 0.43, 2.42, 0.72)
        panel("sand", a + 0.065, 7.4, 46.04, 0.56, 0.58, 0.64)
        panel("sand", a, 7.53, 46.38, 0.958, 0.54, 0.246)
    for z in [46.66, 50.89, 56.15, 61.73, 63.26]:
        post("sand", 0, 0, z, 0.223, 7.67, n=48)
    post("coal", 0, 0, 64.42, 0.14, 7.42, n=48)
    panel("iron", -pi / 2, 7.096, 1.48, 2.07, 2.93)
    panel("glass", -pi / 2, 7.17, 1.68, 1.72, 2.39)
    group("KalmarTower")
    box("grass", 0, 0, -0.339, 38, 34, 0.6)
    stonebox("pavers", 0, -11.78, -0.056, 4.2, 10.52, 0.17, 1.3)
    for i in range(11):
        a = i * 2 * pi / 11
        if abs(sin(a) + 1) < 0.27:
            continue
        tree(14 * cos(a), 13 * sin(a), -0.08, r(6, 13))
    for j in range(61):
        a = r(0, 6.28)
        if sin(a) < -0.92:
            continue
        lump("leaf", r(8, 11) * cos(a), r(8, 11) * sin(a), 0.22, 0.91, 0.85, 0.77)
    group("Garden")
    save("Vattentorn")


def bench():
    # Lower terrace, oriented along the quay.
    box("tar", 0, -0.96, -0.201, 80, 3.98, 0.4)
    stonebox("granite", 0, -1.06, -2.16, 80, 4.2, 3.6, 2.4)
    box("cement", 0, -2.79, -0.08, 80, 0.51, 0.22)
    box("ballast", 0, 0.32, 0.017, 80, 0.99, 0.063)
    stonebox("granite", 0, 2.52, 1.79, 80, 2.98, 3.92, 2.8)
    box("salt", 0, 2.54, 3.79, 80, 3.22, 0.19)
    box("grass", 0, 5.48, 1.07, 80, 3.07, 5.54)
    for x in range(-39, 40, 3):
        box("iron", x, 1.18, 4.46, 0.065, 0.058, 1.21)
    for h in [4.38, 5.04]:
        box("iron", 0, 1.18, h, 80, 0.055, 0.07)
    for x in range(-35, 36, 7):
        tree(x, 5.31, 3.79, r(3.84, 5.22))
    for j in range(165):
        x = r(-39.6, 39.6)
        h = r(0.51, 3.57)
        lump("leaf" if j % 2 else "grass", x, 1.04, h, r(0.25, 0.85), 0.19, 0.53)
    group("Terrace")
    for j in range(12):
        x = -33 + j * 6
        for i in range(3):
            box("wood", x, 0.138 + i * 0.151, 0.492, 5.993, 0.145, 0.076)
        for i in range(2):
            box(
                "wood",
                x,
                0.58 + 0.058 * i,
                0.764 + 0.292 * i,
                5.993,
                0.058,
                0.143,
                roll=-0.176,
            )
        for i in range(6):
            u = x + r(-2.87, 2.87)
            box(
                "pine", u, r(0.094, 0.5), 0.531, r(0.071, 0.221), 0.006, 0.002, yaw=0.03
            )
    for i in range(37):
        x = -35.95 + i * 71.9 / 36
        box("iron", x, 0.143, 0.221, 0.07, 0.07, 0.445)
        box("soot", x, 0.335, 0.418, 0.076, 0.552, 0.07)
        box("iron", x, 0.599, 0.741, 0.074, 0.084, 0.775, roll=-0.168)
        beam("iron", (x, 0.135, 0.17), (x, 0.547, 0.413), 0.041)
        for j in [0, 1, 2]:
            box("zinc", x, 0.146 + 0.151 * j, 0.531, 0.018, 0.018, 0.004)
    for x in [-36.78, 36.78]:
        box("coal", x, 0.31, 0.423, 0.61, 0.58, 0.848)
        box("iron", x, 0.31, 1.08, 0.647, 0.61, 0.095)
        for s in [-1, 1]:
            box("coal", x + 0.27 * s, 0.31, 0.952, 0.064, 0.572, 0.245)
        for j in range(8):
            box("iron", x - 0.227 + j * 0.064, 0.016, 0.471, 0.034, 0.02, 0.676)
    group("SeventyTwoMetres")
    for z in [0.21, 1.094]:
        box("coal", 0, -2.75, z, 80, 0.053, 0.058)
    for x in np.linspace(-40, 40, 321):
        box("coal", x, -2.75, 0.594, 0.021, 0.027, 1.01)
    for x in range(-40, 41, 2):
        box("iron", x, -2.75, 0.58, 0.067, 0.067, 1.12)
        box("oxide", x, -2.75, 0.061, 0.092, 0.092, 0.06)
    for x in range(-38, 39, 4):
        box(
            "tar",
            x,
            -0.84,
            0.001,
            r(0.41, 1.41),
            r(0.15, 0.43),
            0.006,
            yaw=r(-0.22, 0.22),
        )
    group("QuayRail")
    save("Soffan")


def station():
    from schools import sign

    # East and west single-storey wings, with a projecting glazed room by the tracks.
    def window(x, y, z, w=1.38, h=1.91, s=-1):
        box("trim", x, y, z, w + 0.14, 0.147, h + 0.13)
        box("glassblue" if r(0, 1) < 0.6 else "glass", x, y + s * 0.08, z, w, 0.049, h)
        for dz in [0.39, -0.25]:
            box("trim", x, y + s * 0.123, z + dz, w, 0.055, 0.052)
        box("trim", x, y + s * 0.119, z, 0.071, 0.062, h)
        box("salt", x, y + s * 0.137, z - h * 0.5 - 0.057, w + 0.23, 0.234, 0.073)

    box("ochreplaster", 0, 0, 4.24, 21, 9.3, 8.48)
    box("basalt", 0, 0, 0.183, 21.21, 9.45, 0.382)
    for s in [-1, 1]:
        y = s * 4.65
        box("ochreplaster", s * 13.48, 0, 2.07, 6.03, 8.2, 4.14)
        box("coal", s * 13.48, 0, 4.17, 6.26, 8.66, 0.196)
        for x in [s * 12.12, s * 14.81]:
            window(x, -4.106, 2.16, 1.67, 2.56)
        window(s * 13.6, 4.104, 2.07, 1.68, 2.24, 1)
        for x in [-8.67, -5.54, -2.41, 0.7, 3.81, 6.92]:
            if s > 0 and x == 6.92:
                continue
            window(x, y, 6.77, 1.26, 1.87, s)
            if (s < 0 and x < 0) or (s > 0 and x != 3.81):
                window(x, y, 2.36, 1.35, 2.25, s)
        for j in [-1, 1]:
            box("iron", j * 10.36, y + s * 0.148, 4.09, 0.106, 0.1, 8.2)
            box("basalt", j * 10.36, y + s * 0.148, 0.482, 0.149, 0.146, 0.88)
        box("iron", 0, y, 8.37, 21.31, 0.25, 0.19)
        box("roof", 0, s * 2.452, 9.88, 21.69, 5.74, 0.176, roll=-s * 0.524)
        for j in range(15):
            d = 0.17 + j * 0.328
            box(
                "red", 0, s * d, 11.38 - d * 0.577, 21.63, 0.081, 0.078, roll=-s * 0.524
            )
        x = 10.5 * s
        p = [(x, -4.65, 8.48), (x, 4.65, 8.48), (x, 0, 11.17)]
        face("ochreplaster", p if s > 0 else p[::-1])
        for yy in [-2.32, 2.32]:
            box("trim", x + 0.02 * s, yy, 6.47, 0.118, 1.44, 2.21)
            box("glass", x + 0.105 * s, yy, 6.47, 0.078, 1.3, 2.07)
            box("trim", x + 0.149 * s, yy, 6.47, 0.064, 0.06, 2.12)
        box("glass", x + 0.034 * s, 0, 9.04, 0.086, 0.76, 1.19)
    for x in [-7.2, -0.89, 6.12]:
        stonebox("brickred", x, 0, 11.57, 0.92, 0.767, 2.44, 1.8)
        box("soot", x, 0, 12.79, 1.04, 0.92, 0.158)
    for x, y, s in [(0.69, -4.66, -1), (3.81, 4.66, 1)]:
        box("trim", x, y, 1.59, 1.74, 0.16, 3.13)
        box("glass", x, y + s * 0.101, 1.77, 1.43, 0.05, 2.26)
        box("zinc", x + 0.51, y + s * 0.183, 1.18, 0.042, 0.081, 0.42)
        box("cement", x, y + s * 0.326, 0.091, 2.17, 0.648, 0.162)
    box("ochreplaster", 5.81, -5.41, 0.827, 8.32, 1.52, 1.26)
    box("cement", 5.81, -5.41, 0.114, 8.49, 1.58, 0.266)
    for j in range(8):
        window(2.31 + j, -6.14, 2.72, 0.92, 2.52)
    box("coal", 5.81, -5.47, 4.17, 8.85, 2.16, 0.183)
    for x in [1.73, 9.89]:
        box("glass", x, -5.4, 2.72, 0.108, 1.4, 2.68)
    sign("EMMABODA", 5.81, -6.39, 4.68, 5.29, "blue")
    for x in [3.58, 5.81, 8.04]:
        box("iron", x, -6.31, 4.51, 0.06, 0.055, 0.526)
    group("EmmabodaStation")
    box("tar", 0, 3, -0.245, 42, 23, 0.482)
    box("cement", 0, -8.71, -0.192, 42, 0.42, 0.394)
    for x in range(-19, 20, 2):
        box("iron", x, -8.41, 0.481, 0.047, 0.048, 0.96)
    for z in [0.22, 0.94]:
        box("zinc", 0, -8.41, z, 38, 0.045, 0.045)
    box("ballast", 0, -13, -0.39, 42, 8.15, 0.35)
    for j in range(63):
        for y in [-10.91, -15.08]:
            box("pine", -20.46 + j * 0.66, y, -0.15, 0.235, 2.61, 0.14)
    for y in [-10.91, -15.08]:
        for s in [-1, 1]:
            box("oxide", 0, y + 0.747 * s, -0.013, 42, 0.11, 0.159)
            box("zinc", 0, y + 0.747 * s, 0.073, 42, 0.079, 0.024)
    for x in [-18.16, 17.92]:
        post("amber", x, -9.41, -0.22, 8.52, 0.092)
        beam("iron", (x, -9.41, 6.68), (x, -15.76, 6.68), 0.077)
        beam("iron", (x, -9.41, 7.88), (x, -13, 6.68), 0.05)
    for y in [-10.91, -15.08]:
        box("coal", 0, y, 6.62, 42, 0.027, 0.029)
    for i in range(68):
        reeds(r(-20, 20), -8.94, -0.155, 0.34)
    for x in [-15, 15]:
        post("iron", x, -7.2, 0, 4.35, 0.067)
        box("iron", x, -7.2, 4.36, 0.63, 0.36, 0.15)
        box("line", x, -7.2, 4.256, 0.59, 0.31, 0.071)
    group("Trackside")
    box("ballast", 0, 8.27, 0.013, 42, 1.81, 0.062)
    for j in range(-5, 6):
        box("line", j * 0.65, 11, 0.009, 0.32, 3.52, 0.021)
    for x in [-17, -12, -7, 7, 12, 17]:
        box("line", x, 11.37, 0.009, 0.12, 4, 0.02)
    for x in [-9.9, 9.9]:
        box("iron", x, 7.73, 0.053, 0.49, 0.693, 0.043)
        for k in range(6):
            box("zinc", x, 7.44 + k * 0.112, 0.077, 0.49, 0.029, 0.026)
    group("Street")
    save("Emmaboda")


if __name__ == "__main__":
    for make in [granna, sparo, gate, tower, bench, station]:
        make()
