"""Additional plots at Åsens by. Local metres, Z up before export."""

from math import sin, cos, pi, atan2, hypot
import build as b
from build import box, face, r, group, save, window, paint, fence
from farm import lump, apple, door, logs, boards, table

paint("shingle", [103, 96, 79], True, moss=1.8)
paint("brick", [159, 71, 42])
paint("reed", [179, 167, 108], True)
paint("patina", [90, 101, 85], True)
paint("poppy", [218, 64, 23])
paint("earth", [114, 94, 62])
paint("pressed", [142, 141, 81])
paint("shadow", [47, 39, 33])


def place(name, x=0, y=0, angle=0):
    for verts, _, _ in b.parts.values():
        verts[:] = [
            (
                x + u * cos(angle) - v * sin(angle),
                y + v * cos(angle) + u * sin(angle),
                z,
            )
            for u, v, z in verts
        ]
    group(name)


def chimney(x, y, z):
    for i in range(12):
        size = 0.78 if i >= 10 else 0.63
        box("brick", x, y, z + i * 0.112, size, size, 0.108)
    box("iron", x, y, z + 1.32, 0.82, 0.82, 0.068)


def shell(name, w, d, h, material="tile", trim="lime"):
    box("shadow", 0, 0, (h + 0.28) / 2, w - 0.04, d - 0.04, h - 0.28)
    box("stone", 0, 0, 0.17, w, d, 0.34)
    for s in [-1, 1]:
        for j in range(round(w / 0.65)):
            box(
                "stone",
                -w / 2 + 0.325 + j * 0.65,
                s * d / 2,
                0.17,
                0.641,
                r(0.09, 0.17),
                r(0.3, 0.4),
            )
        for end, length in [(False, w), (True, d)]:
            n = round(length / 0.19)
            for i in range(n):
                t = ((i + 0.5) / n - 0.5) * length
                z = h + (0.52 * (d / 2 - abs(t)) if end else 0)
                base = r(0.32, 0.44)
                x, y = (s * w / 2, t) if end else (t, s * d / 2)
                for mat, lo, hi in [("damp", 0.29, base), ("red", base, z)]:
                    box(
                        mat,
                        x,
                        y,
                        (lo + hi) / 2,
                        length / n - 0.004,
                        r(0.055, 0.078),
                        hi - lo,
                        yaw=end * pi / 2,
                    )
                box(
                    "red",
                    x + 0.046 * s * end,
                    y + 0.046 * s * (not end),
                    (z + base) / 2,
                    0.035,
                    0.038,
                    z - base,
                    yaw=end * pi / 2,
                )
                if i % 4 == 0:
                    box(
                        "damp",
                        x + 0.04 * s * end,
                        y + 0.04 * s * (not end),
                        0.48,
                        0.055,
                        0.012,
                        r(0.15, 0.37),
                        yaw=end * pi / 2,
                    )
        for t in [-1, 1]:
            box(trim, s * w / 2, t * d / 2, h / 2 + 0.14, 0.175, 0.175, h - 0.28)
        box("damp", 0, s * (d / 2 + 0.07), h - 0.145, w, 0.08, 0.19)
    if material == "tile":
        b.roof(w, d, h, material)
    else:
        for s in [-1, 1]:
            a = atan2(0.52, 1)
            for i in range(round((w + 0.8) / 0.19)):
                box(
                    material,
                    -w / 2 - 0.3 + i * 0.19,
                    s * (d / 4 + 0.2),
                    h + d * 0.13 - 0.075,
                    0.193,
                    (d / 2 + 0.4) / cos(a),
                    r(0.14, 0.21),
                    roll=-s * a,
                )
            for j in [-1, 1]:
                box(
                    "ash",
                    j * (w / 2 + 0.43),
                    s * (d / 4 + 0.2),
                    h + d * 0.13 - 0.08,
                    0.095,
                    (d / 2 + 0.5) / cos(a),
                    0.22,
                    roll=-s * a,
                )
        box("ash", 0, 0, h + d * 0.26 + 0.066, w + 0.98, 0.17, 0.14)
    group(name)
    return -d / 2 - 0.1


def grass(x, y):
    for i in range(3):
        box(
            "sage" if i else "grass",
            x + i * 0.039,
            y,
            0.08,
            0.027,
            0.014,
            r(0.16, 0.29),
            pitch=r(-0.81, 0.81),
            yaw=r(0, 3),
        )


def flowers(x, y, count):
    for i in range(count):
        u, v, z = x + r(-1.5, 1.5), y + r(-0.55, 0.55), r(0.32, 0.7)
        box("leaf", u, v, z / 2, 0.014, 0.014, z)
        box("leaf", u + 0.048, v, z * 0.55, 0.039, 0.025, 0.17, pitch=0.83)
        lump("poppy" if i % 4 else "ochre", u, v, z, 0.067, 0.067, 0.048)


def plot(w, d, entry, kind):
    half = w / 2 + 6
    box("grass", 0, 0, -0.08, half * 2, 24, 0.16)
    for i in range(420):
        x, y = r(-half + 0.2, half - 0.2), r(-11.8, 11.8)
        if abs(x) < w / 2 + 0.1 and abs(y) < d / 2 + 0.2:
            continue
        if abs(x - entry) < 1.55 and y < 0:
            continue
        grass(x, y)
    for s in [-1, 1]:
        for i in range(29):
            x = s * (w / 2 + 1.2) + r(-0.28, 0.28)
            if kind == "gable" and s > 0:
                x += 3.25
            lump("stone", x, 7.55 - i * 0.5, 0.12, r(0.25, 0.39), 0.37, r(0.16, 0.36))
    if kind == "slabs":
        for i in range(12):
            for j in [-1, 0, 1]:
                box(
                    "stone",
                    j * 0.475 + r(-0.015, 0.015),
                    -6.22 - i * 0.49,
                    0.025,
                    0.44,
                    0.44,
                    r(0.044, 0.075),
                    yaw=r(-0.04, 0.04),
                )
    else:
        for i in range(int(2 * (12 - d // 2))):
            y = -11.75 + i * 0.5
            width = 1.48 + 0.21 * sin(y * 1.7)
            x = entry + 0.38 * sin(y * 0.77)
            box("earth", x, y, 0.005, width * 2, 0.5, 0.01)
            for j in range(24):
                box(
                    "gravel" if j % 3 else "stone",
                    x + r(-width, width),
                    y + r(-0.25, 0.25),
                    0.014,
                    r(0.025, 0.11),
                    0.072,
                    0.022,
                    yaw=r(0, 3),
                )
    group("Ground")
    fence(-half + 1, 9, int(half - 1))
    apple(-half + 2, 1.4)
    if kind == "slabs":
        apple(half - 2, 3)
    group("Orchard")


def teklas():
    y = shell("TeklasHus", 12, 7, 5.86)
    for x in [-3.61, 0, 3.61]:
        window(x, y, 4.76, 1.19, 1.13)
        if x:
            window(x, y, 2, 1.18, 1.49, 3)
    chimney(1, 0, 7.31)
    group("Facade")
    for x in [-3.61, 0, 3.61]:
        window(x, y, 4.76, 1.19, 1.13)
        window(x, y, 2, 1.18, 1.49, 3)
    place("Back", angle=pi)
    for s in [-1, 1]:
        for x in [-1.6, 1.6]:
            window(x, -6.11, 2, 1.14, 1.49, 3)
            window(x, -6.11, 4.76, 1.14, 1.13)
        place("End" + str(s), angle=s * pi / 2)
    box("stone", 0, -4.43, 0.32, 4.38, 1.81, 0.64)
    box("damp", 0, -4.46, 1.79, 4.31, 1.77, 2.38)
    for s in [-1, 1]:
        x = s * 1.39
        boards(x, -5.37, 1.07, 1.25, 0.8, "red")
        window(x, -5.41, 2.22, 1.17, 1.5, 3)
        box("lime", 2.12 * s, -5.45, 1.85, 0.13, 0.14, 2.55)
        box("patina", s * 1.15, -4.52, 3.29, 2.41, 2.24, 0.11, pitch=s * 0.15)
        box("ash", s * 0.39, -5.29, 3.45, 0.99, 1.02, 0.105, pitch=s * 0.62)
        box("lime", s * 0.39, -5.81, 3.45, 0.99, 0.083, 0.086, pitch=s * 0.62)
    door(0, -5.45, 1.35, 2.39, 0.64, "pine")
    for s in [-1, 1]:
        window(s * 0.33, -5.62, 2.25, 0.48, 1.04)
        for slope in [-0.45, 0.45]:
            box("lime", s * 0.33, -5.85, 2.25, 0.025, 0.027, 1.12, pitch=slope)
    for i in range(4):
        box("stone", 0, -5.66 - i * 0.29, 0.08 * (4 - i), 1.68, 0.3, 0.16 * (4 - i))
    group("GlassPorch")
    for s in [-1, 1]:
        window(0, -2.2, 2.2, 1.28, 1.48, 3)
        place("PorchSide" + str(s), 0, -4.42, s * pi / 2)
    plot(12, 7, 0, "slabs")
    flowers(4, -5.2, 41)
    box("ash", -4, -5.35, 0.49, 3.24, 0.34, 0.095)
    for x in [-5, -3]:
        box("pine", x, -5.35, 0.23, 0.15, 0.28, 0.46)
    group("Bench")
    save("TeklasHus")


def well():
    for layer in range(4):
        for j in range(14):
            a = (j + layer * 0.5) * pi / 7
            box(
                "stone",
                0.72 * cos(a),
                0.72 * sin(a),
                0.11 + 0.2 * layer,
                0.27,
                0.325,
                0.19,
                yaw=a,
            )
    box("shadow", 0, 0, 0.25, 1.18, 1.18, 0.05)
    box("bark", -1.6, 0, 1.49, 0.18, 0.17, 3)
    box("pine", -1.61, 0, 2.95, 6, 0.12, 0.12, pitch=-0.49)
    box("iron", 1, 0, 2.57, 0.026, 0.026, 3.54)
    box("ash", 1, 0, 0.62, 0.34, 0.34, 0.41)
    for h in [0.49, 0.75]:
        box("iron", 1, 0, h, 0.354, 0.354, 0.032)
    box("stone", -4.02, 0, 1.62, 0.45, 0.37, 0.45)


def southern():
    y = shell("Sodergarden", 11, 7, 5.84)
    chimney(-1.4, 0, 7.31)
    for x in [-3.63, 3.63]:
        for z in [1.71, 4.45]:
            window(x, y, z, 0.94, 1.32, 3)
    group("West")
    for s in [-1, 1]:
        for x in [-1.47, 1.47]:
            window(x, -5.62, 4.42, 1, 1.31, 3)
        if s == 1:
            door(-0.72, -5.61, 1.27, 2.06, 0.32)
            window(1.47, -5.62, 1.73, 1, 1.31, 3)
            for j in range(2):
                box(
                    "stone",
                    -0.72,
                    -5.89 - j * 0.34,
                    0.08 * (2 - j),
                    1.49,
                    0.38,
                    0.16 * (2 - j),
                )
            for j in [-1, 1]:
                box(
                    "tile",
                    -0.72 + 0.99 * j,
                    -6.1,
                    2.92,
                    2.32,
                    1.68,
                    0.14,
                    pitch=j * 0.49,
                )
                box("pine", -0.72 + 1.76 * j, -6.65, 1.25, 0.105, 0.105, 2.5)
        for i in range(14):
            a = pi * i / 14
            c = pi * (i + 1) / 14
            face(
                "glass",
                [
                    (0, -5.63, 6.12),
                    (0.56 * cos(a), -5.63, 6.12 + 0.56 * sin(a)),
                    (0.56 * cos(c), -5.63, 6.12 + 0.56 * sin(c)),
                ],
            )
            box(
                "lime",
                0.56 * cos(a + 0.112),
                -5.65,
                6.12 + 0.56 * sin(a + 0.112),
                0.14,
                0.055,
                0.05,
                pitch=-a - 0.112 - pi / 2,
            )
        box("lime", 0, -5.65, 6.12, 1.22, 0.07, 0.07)
        place("Gable" + str(s), angle=s * pi / 2)
    plot(11, 7, 7.7, "gable")
    box("earth", 7.57, -1.7, 0.005, 2.52, 2.6, 0.01)
    for i in range(5):
        box("stone", 6.44 + 0.48 * i, -0.78, 0.022, 0.46, 0.86, 0.041)
    group("Approach")
    well()
    place("Sweep", -1, -7)
    flowers(4, -9, 48)
    group("Flowers")
    save("Sodergarden")


def wash():
    y = shell("Bykstugan", 7.4, 4, 2.67, "shingle")
    chimney(-1, 0, 3.46)
    window(-2.39, y, 1.72, 0.92, 0.92)
    window(0.53, y, 1.78, 0.88, 0.84)
    door(-0.99, y, 1.08, 1.99, 0.23, "red")
    box("stone", -0.99, y - 0.22, 0.115, 1.25, 0.43, 0.23)
    group("Wash")
    window(0, -3.84, 0.93, 0.87, 0.82)
    place("LowLight", angle=pi / 2)
    plot(7.4, 4, -1, "earth")
    for x in [1.36, 5.38]:
        box("pine", x, -4.8, 1.09, 0.08, 0.08, 2.18)
    box("ash", 3.37, -4.8, 2.05, 4.1, 0.018, 0.018)
    for i in range(3):
        x = 1.98 + 1.14 * i
        for j in range(10):
            box(
                "lime" if i != 1 else "reed",
                x + 0.093 * j,
                -4.8 + 0.027 * sin(j * 2),
                1.52,
                0.098,
                0.048,
                1.04,
            )
        for j in [0, 0.82]:
            box("pine", x + j, -4.84, 2.04, 0.037, 0.04, 0.119)
    group("Laundry")
    save("Bykstugan")


def poultry():
    y = shell("Henhouse", 5.2, 3.7, 2.4, "reed", "ash")
    door(-1.47, y, 1.02, 1.79, 0.27, "ash")
    window(0.24, y, 1.47, 0.76, 0.73)
    box("shadow", 1.64, y, 0.69, 0.59, 0.19, 0.68)
    box("pine", 1.64, y - 0.71, 0.21, 0.6, 1.47, 0.063, roll=0.28)
    for i in range(8):
        box("ash", 1.64, y - 0.14 - i * 0.17, 0.405 - 0.048 * i, 0.64, 0.055, 0.04)
    group("ChickenRamp")
    plot(5.2, 4, -1.47, "earth")
    for x in [-4, 0, 4]:
        box("ash", x, -7, 0.89, 0.11, 0.11, 1.78)
    for j in range(17):
        box("iron", 0, -7, 0.1 * j + 0.06, 8, 0.014, 0.014)
    for j in range(81):
        box("iron", -4 + j * 0.1, -7, 0.83, 0.012, 0.014, 1.66)
    for s in [-1, 1]:
        fence(4 * s, -7, 4, True)
    for x in [-2.15, -0.88]:
        box("pine", x, -7.06, 0.87, 0.1, 0.11, 1.77)
    for z in [0.21, 1.54]:
        box("pine", -1.52, -7.08, z, 1.27, 0.1, 0.1)
    box("pine", -1.52, -7.08, 0.87, 1.78, 0.08, 0.08, pitch=0.81)
    group("Run")
    save("Henhouse")


def barn():
    y = shell("Ladugard", 24, 9, 4.6, "shingle", "damp")
    for x in [-9, 9]:
        door(x, y, 2.18, 2.66, 0.08)
    for x in [-5, 5]:
        window(x, y, 1.95, 1.35, 0.72)
    door(0, y, 3.48, 3.04, 1.34, "pine")
    for i in range(36):
        z = 1.33 - i * 0.036
        box("ash", 0, y - 0.18 - i * 0.2, z, 3.6, 0.19, 0.102)
        if i % 5 == 0:
            for s in [-1, 1]:
                box("bark", 1.53 * s, y - 0.18 - i * 0.2, z / 2, 0.18, 0.18, z)
    for s in [-1, 1]:
        box("pine", 1.73 * s, y - 3.68, 0.79, 0.12, 7.34, 0.15, roll=0.178)
    logs(-6, y - 1, 15)
    group("Bridge")
    plot(24, 9, 0, "earth")
    save("Ladugard")


def meadow():
    box("grass", 0, 0, -0.1, 42, 30, 0.2)
    box("gravel", 0, -11, 0.01, 42, 4.4, 0.02)
    for s in [-1, 1]:
        box("rut", 0, -11 + 0.78 * s, 0.024, 42, 0.35, 0.01)
    for x in range(-14, 15, 7):
        for s in [-1, 1]:
            box("pressed", x + 0.91 * s, 1, 0.005, 0.35, 11, 0.01)
        box("pine", x, 7, 0.6, 0.1, 0.1, 1.2)
        box("blue", x, 6.93, 1.06, 0.51, 0.061, 0.48)
        for u, v, w, h in [
            (-0.09, 0, 0.05, 0.33),
            (0, 0.14, 0.19, 0.05),
            (0, 0, 0.19, 0.05),
            (0.09, 0.07, 0.05, 0.14),
        ]:
            box("lime", x + u, 6.89, 1.06 + v, w, 0.03, h)
    group("FivePitches")
    for i in range(660):
        x, y = r(-20.8, 20.8), r(-14.8, 14.8)
        if -13.2 < y < -8.8:
            box("stone", x, y, 0.025, 0.1, 0.11, 0.023)
        elif abs(x) > 17 or y > 7 or y < -13.2:
            grass(x, y)
    for x in [-17, -10, 1, 12, 18]:
        apple(x, 11)
    for x in [-18, 18]:
        apple(x, -6)
        for j in range(11):
            lump("leaf", x + r(-1, 1), r(-7, 7), 0.55, 0.81, 0.94, 0.81)
    group("Verge")
    save("Stallplats")


if __name__ == "__main__":
    teklas()
    southern()
    wash()
    poultry()
    barn()
    meadow()
