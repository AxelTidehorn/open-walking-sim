"""Six additional exterior studies. Run beside build.py."""

from math import pi, cos, sin
import build as b
from build import box, face, group, roof, window, r, fence, paint

paint("bark", [79, 65, 49], True)
paint("leaf", [68, 91, 36])
paint("hay", [164, 131, 69], True)
paint("ash", [85, 80, 68], True)
paint("soil", [85, 59, 40])


def lump(mat, x, y, z, w, d, h):
    rings = []
    for level, rad in [(-0.83, 0.56), (-0.12, 1), (0.59, 0.81)]:
        ring = []
        for i in range(7):
            a = 2 * pi * i / 7
            t = rad * r(0.84, 1.14)
            ring.append(
                (x + w * t * cos(a), y + d * t * sin(a), z + h * (level + r(-0.1, 0.1)))
            )
        rings.append(ring)
    for i in range(7):
        face(mat, [(x, y, z - h), rings[0][i], rings[0][i - 1]])
        for lo, hi in zip(rings, rings[1:]):
            face(mat, [lo[i - 1], lo[i], hi[i], hi[i - 1]])
        face(mat, [rings[-1][i - 1], rings[-1][i], (x, y, z + h)])


def apple(x, y):
    box("bark", x, y, 1.28, 0.27, 0.25, 2.65, pitch=0.06)
    for i in range(6):
        a = i * pi / 3
        box(
            "bark",
            x + 0.6 * cos(a),
            y + 0.6 * sin(a),
            2.52,
            0.14,
            0.13,
            2,
            pitch=0.73,
            yaw=a,
        )
        lump(
            "leaf" if i % 2 else "grass",
            x + 1.25 * cos(a),
            y + 1.25 * sin(a),
            r(3.12, 3.8),
            1.4,
            1.4,
            1.45,
        )
    lump("leaf", x, y, 4.24, 1.6, 1.6, 1.4)


def boards(x, y, z, w, h, mat):
    n = round(w / 0.175)
    for i in range(n):
        box(mat, x - w / 2 + w * (i + 0.5) / n, y, z, w / n - 0.006, 0.07, h)


def door(x, y, w, h, base, colour="ochre"):
    box("iron", x, y, base + h / 2, w + 0.11, 0.12, h + 0.08)
    boards(x, y - 0.07, base + h / 2, w, h, colour)
    for s in (-1, 1):
        box(
            "lime" if w < 2.2 else "pine",
            x + s * (w / 2 + 0.065),
            y - 0.07,
            base + h / 2,
            0.12,
            0.15,
            h + 0.15,
        )
        for t in (0.18, 0.82):
            box(
                "iron", x + s * w * 0.356, y - 0.13, base + h * t, w * 0.27, 0.04, 0.063
            )
        box("iron", x + s * 0.065, y - 0.15, base + 1, 0.04, 0.065, 0.185)
    box(
        "lime" if w < 2.2 else "ash", x, y - 0.08, base + h + 0.065, w + 0.31, 0.2, 0.13
    )
    box("damp", x, y - 0.117, base + 0.048, w, 0.026, 0.096)


def table(x, y):
    for s in (-1, 1):
        for j in (-1, 1):
            box(
                "ash", x + s * 0.84, y + j * 0.33, 0.37, 0.11, 0.11, 0.83, roll=j * 0.51
            )
        box("pine", x + s * 0.84, y, 0.37, 0.1, 1.84, 0.12)
        box("pine", x, y + s * 0.76, 0.47, 2.35, 0.35, 0.09)
    for i in range(-2, 3):
        box("pine", x, y + i * 0.17, 0.77, 2.35, 0.16, 0.085)


def logs(x, y, n):
    for s in (-1, 1):
        box("ash", x + s * (n * 0.09 + 0.06), y, 0.64, 0.105, 0.87, 1.32)
    for j in range(7):
        for i in range(n):
            a = x + 0.18 * (i - (n - 1) / 2) + r(-0.016, 0.016)
            length = r(0.65, 0.86)
            box(
                "bark", a, y, 0.09 + j * 0.17, 0.17, length, 0.166, pitch=r(-0.12, 0.12)
            )
            box(
                "hay" if i % 3 else "pine",
                a,
                y - length / 2,
                0.09 + j * 0.17,
                0.147,
                0.018,
                0.14,
                pitch=r(-0.12, 0.12),
            )
    box("ash", x, y, 1.32, n * 0.18 + 0.4, 1.12, 0.095, roll=0.1)


def shell(name, w, d, h):
    y = -d / 2
    for i in range(round(w)):
        x = i - (w - 1) / 2
        for s in (-1, 1):
            box("stone", x, s * d / 2, 0.17, 0.99, 0.33, r(0.31, 0.41))
    box("stone", 0, 0, 0.16, w, d, 0.32)
    box("damp", 0, 0, (h + 0.3) / 2, w - 0.05, d - 0.05, h - 0.3)
    for s in (-1, 1):
        if name in ["Svinhuset", "TeklasLoge", "Magasinet"]:
            n = round((h - 0.31) / 0.2)
            step = (h - 0.31) / n
            for i in range(n):
                box(
                    "red" if i else "damp",
                    0,
                    s * d / 2,
                    0.31 + (i + 0.5) * step,
                    w,
                    r(0.065, 0.098),
                    step - 0.008,
                )
            for i in range(-int(w / 6), int(w / 6) + 1):
                box(
                    "red",
                    i * 3,
                    s * (d / 2 + 0.075),
                    h / 2 + 0.15,
                    0.125,
                    0.11,
                    h - 0.3,
                )
        else:
            boards(0, s * d / 2, (h + 0.34) / 2, w, h - 0.34, "red")
        for i in range(round(d * 5)):
            t = (i + 0.5) * 0.2 - d / 2
            top = h + 0.52 * (d / 2 - abs(t))
            box("red", s * w / 2, t, (top + 0.32) / 2, 0.086, 0.196, top - 0.32)
        for j in (-1, 1):
            box(
                "lime" if name in ["Prastgarden", "Svinhuset"] else "damp",
                s * w / 2,
                j * d / 2,
                (h + 0.3) / 2,
                0.18,
                0.18,
                h - 0.3,
            )
        for i in range(35):
            box(
                "damp",
                r(-w / 2, w / 2),
                s * (d / 2 + 0.05),
                0.41,
                r(0.03, 0.13),
                0.012,
                r(0.09, 0.26),
            )
    roof(w, d, h, "lichen" if name in ["Svinhuset", "Veboa"] else "tile")
    group(name)
    return y - 0.14


def grounds(name, w, d, entry):
    half = w / 2 + 5
    y = -d / 2
    box("grass", 0, 0, -0.1, half * 2, 24, 0.2)
    if name in ["Svinhuset", "TeklasLoge", "Museum"]:
        box("gravel", 0, y - 3, 0.008, half * 2, 5.88, 0.016)
        for s in (-1, 1):
            box("rut", 0, y - 3 + s * 0.76, 0.018, half * 2, 0.24, 0.005)
        edge = y - 5.94
        for i in range(150):
            box(
                "gravel",
                r(-half + 0.2, half - 0.2),
                edge,
                0.006,
                0.2,
                r(0.14, 0.37),
                0.012,
                yaw=r(0, 3),
            )
    else:
        length = 12 + y
        box("gravel", entry, y - length / 2, 0.009, 2.6, length, 0.018)
        for i in range(100):
            box(
                "gravel",
                entry + (-1) ** i * 1.3,
                r(-11.8, y - 0.2),
                0.006,
                0.2,
                r(0.14, 0.37),
                0.012,
                yaw=r(0, 3),
            )
    for i in range(480):
        a, c = r(-half + 0.2, half - 0.2), r(-11.8, 11.8)
        if abs(a) < w / 2 + 0.15 and abs(c) < d / 2 + 0.15:
            continue
        if (name in ["Svinhuset", "TeklasLoge", "Museum"] and y - 6 < c < y) or (
            abs(a - entry) < 1.4 and c < 0
        ):
            box("stone", a, c, 0.021, 0.076, 0.057, 0.032, yaw=r(0, 3))
        else:
            for j in range(3):
                box(
                    "sage" if j else "grass",
                    a + 0.04 * j,
                    c,
                    0.074,
                    0.029,
                    0.014,
                    r(0.16, 0.27),
                    pitch=r(-0.71, 0.71),
                    yaw=r(0, 3),
                )
    group("Ground")
    fence(-half + 1, 9, int(half - 1))
    for i in range(28):
        lump(
            "stone",
            -half + 1,
            -8 + i * 0.55,
            r(0.09, 0.28),
            r(0.3, 0.54),
            0.42,
            r(0.26, 0.55),
        )
    apple(-half + 2.6, 3)
    if name == "Prastgarden":
        apple(half - 3, -7)
        apple(-half + 3, -7)
    group("Boundary")
    b.save(name)


def rectory():
    y = shell("Prastgarden", 16, 8, 6.35)
    for x in [-6, -3, 0, 3, 6]:
        window(x, y, 4.83, 1.25, 1.63, 3)
        if x:
            window(x, y, 1.84, 1.25, 1.63, 3)
    door(0, y, 1.5, 2.36, 0.51, "pine")
    box("stone", 0, y - 0.92, 0.25, 4, 1.92, 0.5)
    for s in (-1, 1):
        box("red", s * 4, 0, 8.35, 0.77, 0.7, 1.41)
        box("iron", s * 4, 0, 9.09, 0.94, 0.87, 0.13)
        box("lime", s * 1.83, y - 1.75, 1.87, 0.17, 0.17, 2.86)
        box("tile", s * 1.13, y - 0.93, 3.68, 2.56, 2.64, 0.15, pitch=s * 0.4)
        box("lime", s * 1.13, y - 2.25, 3.63, 2.56, 0.14, 0.19, pitch=s * 0.4)
        for i in range(11):
            box("lime", s * 1.82, y - i * 0.17, 0.94, 0.06, 0.06, 0.87)
        box("lime", s * 1.82, y - 0.88, 1.41, 0.14, 1.86, 0.11)
    face("lime", [(-2.24, y - 2.18, 3.12), (2.24, y - 2.18, 3.12), (0, y - 2.18, 4.08)])
    for i in range(4):
        box("stone", 0, y - 2.1 - 0.34 * i, 0.06 * (4 - i), 2, 0.35, 0.12 * (4 - i))
    for i in range(24):
        lump(
            "leaf",
            (-1) ** i * (2.45 + i * 0.21),
            y - 0.53,
            0.39,
            0.5,
            0.5,
            r(0.38, 0.72),
        )
    group("PorchAndHedge")
    grounds("Prastgarden", 16, 8, 0)


def farms():
    y = shell("Svinhuset", 14, 6, 3)
    for x in [-4.6, -0.65, 4.65]:
        window(x, y, 1.68, 1.25, 1.42, 3)
    door(2, y, 1.19, 2.14, 0.28, "red")
    box("stone", 2, y - 0.34, 0.14, 1.5, 0.62, 0.28)
    box("red", -2, 0, 4.65, 0.54, 0.56, 1.32)
    box("iron", -2, 0, 5.31, 0.69, 0.71, 0.12)
    box("damp", 7.08, 0, 0.96, 0.12, 1.68, 1.45)
    for j in (-1, 0, 1):
        box("lime", 7.16, j * 0.8, 0.96, 0.09, 0.08, 1.56)
    box("lime", 7.16, 0, 1.72, 0.1, 1.9, 0.09)
    group("LaneSide")
    grounds("Svinhuset", 14, 6, 2)

    y = shell("TeklasLoge", 24, 9, 4.55)
    door(-6, y, 3.5, 3.52, 0.13)
    door(2, y, 1.95, 2.45, 0.42)
    for x in [-10, -2, 5, 9]:
        window(x, y, 1.84, 1, 1.2, 3)
    for i in range(22):
        box("pine", 2, y - 0.18 - i * 0.185, 0.387 - i * 0.016, 2.4, 0.18, 0.072)
    for s in (-1, 1):
        for i in range(4):
            box(
                "ash",
                2 + s * 1.19,
                y - 0.32 - i * 1.18,
                0.54 - i * 0.05,
                0.09,
                0.09,
                1.2 - i * 0.1,
            )
        box("pine", 2 + s * 1.19, y - 2.09, 1.02, 0.1, 4.04, 0.1, roll=0.086)
    table(7, -8)
    table(10, -8)
    group("Shop")
    grounds("TeklasLoge", 24, 9, 2)

    y = shell("Museum", 18, 8, 4.9)
    door(0, y, 3.44, 3.41, 0.12)
    for s in (-1, 1):
        door(s * 6, y, 2.09, 2.28, 0.16, "pine")
    box("ash", 0, y - 0.17, 4.03, 3, 0.13, 0.43)
    # MUSEUM in hand-set strokes.
    for i, letter in enumerate(
        [
            "10101/11011/10101/10101/10101",
            "101/101/101/101/111",
            "111/100/111/001/111",
            "111/100/111/100/111",
            "101/101/101/101/111",
            "10101/11011/10101/10101/10101",
        ]
    ):
        for j, row in enumerate(letter.split("/")):
            for k, bit in enumerate(row):
                if bit == "1":
                    box(
                        "lime",
                        (i - 2.5) * 0.4 + (k - len(row) / 2) * 0.055,
                        y - 0.25,
                        4.14 - j * 0.055,
                        0.056,
                        0.031,
                        0.056,
                    )
    box("iron", 0, y - 0.32, 4.59, 0.07, 0.53, 0.07)
    box("lime", 0, y - 0.57, 4.51, 0.39, 0.33, 0.09)
    logs(-3.45, y - 0.74, 11)
    group("Exhibition")
    grounds("Museum", 18, 8, 0)

    y = shell("Magasinet", 6, 4, 3.8)
    door(-0.69, y, 1.39, 2, 0.61, "pine")
    window(1.63, y, 2, 0.81, 0.91)
    for i in range(4):
        box(
            "ash",
            -0.69,
            y - 0.22 - i * 0.31,
            0.07 * (4 - i),
            1.65,
            0.32,
            0.14 * (4 - i),
        )
    for j in range(3):
        x = 2.28 + j * 1.66
        box("soil", x, -6, 0.12, 1.25, 4, 0.24)
        for s in (-1, 1):
            box("pine", x + s * 0.64, -6, 0.13, 0.07, 4, 0.26)
        for i in range(16):
            lump(
                "leaf" if j != 1 else "sage",
                x + (-1) ** i * 0.26,
                -7.7 + (i // 2) * 0.48,
                0.36,
                0.21,
                0.23,
                0.22,
            )
    group("Beds")
    grounds("Magasinet", 6, 4, -0.69)

    y = shell("Veboa", 5, 3, 2.55)
    door(1, y, 1.64, 2.08, 0.12, "ash")
    logs(-1.19, y - 0.71, 12)
    for x in (-3.82, -2.62):
        box("pine", x, -4, 0.98, 0.12, 0.12, 1.96)
    box("ash", -3.22, -4, 1.42, 1.48, 0.14, 0.88)
    box("lime", -3.22, -4.09, 1.43, 1.21, 0.06, 0.68)
    box("pine", -3.22, -4, 1.99, 1.72, 0.61, 0.09, roll=0.22)
    table(4, -5)
    group("Rest")
    grounds("Veboa", 5, 3, 1)


if __name__ == "__main__":
    rectory()
    farms()
