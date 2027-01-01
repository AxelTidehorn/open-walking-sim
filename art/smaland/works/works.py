"""Small industrial sites in Småland. Model coordinates in metres, Z up."""

import sys
import numpy as np
from PIL import Image
from pathlib import Path
from math import sin, cos, pi

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "waterfront"))
from places import (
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
    reeds,
    b,
    stonebox,
)

paint("shadow", (13, 12, 16))
paint("wine", (109, 36, 39), True)
paint("fade", (150, 66, 48), True, 1.67)
paint("timber", (97, 86, 67), True, 1.7)
paint("birch", (184, 178, 162), True, 1.3)
paint("slate", (90, 91, 92), False, 1.8)
paint("rough", (115, 111, 101))


def fieldstone():
    # Periodic nearest stones with warped joints and pale lime mortar.
    prng = np.random.default_rng(413)
    y, x = np.indices((256, 256), dtype=float)
    x += 1.5 * np.sin(0.18 * y) + 0.7 * np.sin(0.45 * y)
    y += 1.6 * np.cos(0.17 * x) + 0.7 * np.sin(0.52 * x)
    distances = []
    for u, v in prng.uniform(0, 256, (24, 2)):
        distances.append(
            np.hypot((x - u + 128) % 256 - 128, ((y - v + 128) % 256 - 128) * 1.25)
        )
    closest = np.argmin(distances, axis=0)
    first, second = np.partition(distances, 1, axis=0)[:2]
    palette = prng.uniform(64, 140, (24, 1)) + prng.uniform(-12, 10, (24, 3))
    rgb = palette[closest]
    rgb[second - first < 4.2] = [191, 186, 164]
    rgb += prng.normal(0, 13, (256, 256, 1))
    b.materials["rough"].baseColorTexture = Image.fromarray(
        np.clip(rgb, 0, 255).astype("uint8")
    )


fieldstone()


def gable(w, y, d, h, rise, wall, roof, trim):
    for s in [-1, 1]:
        p = [
            (-w, y + s * d / 2, h),
            (w, y + s * d / 2, h),
            (0, y + s * d / 2, h + rise),
        ]
        face(wall, p if s < 0 else p[::-1])
        end = (s * (w + 0.25), h - 0.25 * rise / w)
        beam(roof, (0, y, h + rise), (end[0], y, end[1]), d + 0.65, 0.12)
        for t in [-1, 1]:
            v = y + t * (d / 2 + 0.34)
            beam(trim, (0, v, h + rise), (end[0], v, end[1]), 0.075, 0.23)
        for i in range(1, 10):
            u = i / 10
            box(trim, s * u * w, y, h + rise * (1 - u) + 0.07, 0.028, d + 0.62, 0.04)


def ground(w, start, end, mat="grass"):
    box(mat, 0, (start + end) / 2, -0.26, w, end - start, 0.52)


def scrub(x, y, count):
    for _ in range(count):
        u = x + r(-1, 1)
        v = y + r(-1, 1)
        lump("lichen", u, v, 0, 0.24, 0.21, 0.17)
        reeds(u, v, 0, r(0.23, 0.71))


def kleva():
    ground(14, -7, 7)
    box("gravel", 0, -2, 0.001, 4, 10, 0.028)
    for s in (-1, 1):
        for i in range(4):
            tree(s * r(4.3, 6.1), i * 2 - 1, 0, r(6, 10), True)
            scrub(s * 3, i * 2 - 1, 4)
        for i in range(24):
            lump("rut", s * r(1.7, 2.2), r(-6.9, 1), 0.01, 0.36, 0.19, 0.04)
        for i in range(12):
            lump("wet", s * r(1.9, 4), r(2, 5), 0.5, 1.4, 1.4, r(1, 2.7))
    group("Forest")
    box("shadow", 0, 3, 1.2, 4.4, 0.25, 2.5)
    for s in [-1, 1]:
        box("wine", 2 * s, 1.5, 1.2, 0.15, 3, 2.4)
        box("wine", 1.57 * s, 0, 1.2, 0.89, 0.16, 2.4)
        for i in range(6):
            box("red", s * (1.16 + i * 0.161), -0.09, 1.2, 0.027, 0.03, 2.4)
        box("damp", 1.09 * s, -0.12, 1.13, 0.14, 0.17, 2.26)
        box("wine", s * 0.89, 0.48, 1.1, 0.12, 1.08, 2.16, yaw=s * 0.42)
        for z in [1.46, 1.75]:
            box("sun" if s > 0 else "lime", s * 1.48, -0.125, z, 0.29, 0.03, 0.24)
            for i in range(4):
                box("mud", s * 1.48, -0.144, z + i * 0.035 - 0.05, 0.22, 0.01, 0.009)
    box("wine", 0, 0, 2.32, 2.28, 0.19, 0.26)
    gable(2, 1.5, 3, 2.4, 0.51, "wine", "iron", "wine")
    # Thin bent wire letters on the sloping fascia, coordinates on a 2 by 3 grid.
    paths = dict(
        K="06 238",
        L="068",
        E="2068 35",
        V="03752",
        A="618 35",
        G="20685 45",
        R="602538",
        U="06782",
    )
    for s, word in [(-1, "KLEVA"), (1, "GRUVA")]:
        for i, ch in enumerate(word):
            for line in paths[ch].split():

                def pt(c):
                    u = int(c)
                    x = (i - 2) * 0.178 + s * 0.51 + (u % 3 - 1) * 0.063
                    return x, -0.391, 2.91 - abs(x) * 0.255 + (0.96 - u // 3) * 0.082

                for a, b in zip(line, line[1:]):
                    beam("salt", pt(a), pt(b), 0.012)
    group("KlevaGruva")
    for s in [-1, 1]:
        for x in [1.75, 3.8, 5.8]:
            box("wine", x * s, -3.3, 0.62, 0.12, 0.12, 1.24)
        for h in [0.37, 0.83, 1.13]:
            box("wine", 3.75 * s, -3.3, h, 4.1, 0.085, 0.119)
    for i in range(8):
        box("wine", -1.64 + i * 0.253, -3.31, 0.55, 0.215, 0.085, 1.05)
    for z in [0.15, 1.09]:
        box("wine", -0.76, -3.31, z, 2.1, 0.14, 0.13)
        box("wine", 1.75, -4.04, z, 0.14, 1.5, 0.13)
    for i in range(7):
        box("wine", 1.75, -3.44 - i * 0.207, 0.56, 0.08, 0.19, 1.1)
    beam("damp", (1.69, -3.35, 0.2), (1.69, -4.76, 1), 0.072)
    box("lime", -0.19, -3.37, 0.87, 0.31, 0.03, 0.19)
    box("wine", 3, -3.32, 1.44, 1.7, 0.12, 1.19)
    for i, m in enumerate(["glassblue", "lime", "blue"]):
        box(m, 2.49 + i * 0.51, -3.39, 1.42, 0.455, 0.03, 0.78)
    post("timber", 2.08, -3.86, 0, 0.56, 0.22)
    group("EntryGate")
    save("Kleva")


def portal():
    ground(16, -9, 6, "ballast")
    outline = [
        (-3.1, -0.15),
        (-2.87, 2.4),
        (-2.14, 3.8),
        (0.54, 5.51),
        (1.2, 5.76),
        (1.66, 4.52),
        (2.54, 2.3),
        (3.36, -0.15),
    ]

    def join(a, b, materials):
        for i in range(len(a) - 1):
            for j in [(a[i], a[i + 1], b[i]), (b[i], a[i + 1], b[i + 1])]:
                face(materials[i % len(materials)], j[::-1])

    ring = [(x, r(-0.56, 0.69), z) for x, z in outline]
    lip = ring
    for k in [1, 2, 3]:
        outer = [
            (x * (1 + 0.51 * k), r(-1, 1) + 0.46 * k, z * (1 + 0.21 * k))
            for x, z in outline
        ]
        join(ring, outer, ["basalt", "slate", "stone", "ballast"])
        ring = outer
    # Dark facets converge into a recessed, barred opening.
    inner = [(x * 0.59, 2.86, z * 0.454) for x, z in outline]
    # Recover the irregular lip for the tunnel ceiling.
    join(inner, lip, ["wet", "iron", "slate", "iron"])
    box("shadow", 0, 3.1, 1.31, 3.89, 0.25, 2.87)
    for s in [-1, 1]:
        for j in range(25):
            lump(
                ["ballast", "slate", "wet"][j % 3],
                s * r(4.5, 7),
                r(-1, 3),
                r(0.3, 4),
                1.8,
                1.7,
                r(1, 3),
            )
        for j in range(190):
            x = s * r(0.65, 7.87)
            y = r(-8.8, 0.25)
            k = r(0.04, 0.31) * min(1, abs(x) * 0.31)
            lump(
                ["stone", "slate", "basalt", "wet"][j % 4],
                x,
                y,
                0.012,
                k,
                k * 0.91,
                k * 0.64,
            )
        scrub(s * 5, -1.7, 7)
    for i in range(26):
        x = r(-6, 6)
        lump(
            "slate" if i % 2 else "stone",
            x,
            3.8,
            r(6, 8) - abs(x) * 0.39,
            2,
            2,
            r(1.6, 2.45),
        )
    group("RockCut")
    for i in range(-5, 6):
        box("iron", i * 0.36, 2.43, 1.1, 0.043, 0.045, 2.2)
    for j in range(17):
        box("timber", 0, 2.42, 0.07 + j * 0.131, 3.65, 0.04, 0.031)
    for x in [-0.48, 0.48]:
        box("zinc", x, 2.39, 1.06, 0.051, 0.056, 2.12)
    box("salt", 0, 2.34, 1.42, 0.37, 0.036, 0.235)
    box("timber", -2.84, -0.43, 2.31, 0.23, 0.26, 4.62)
    for z in [1.73, 3.4]:
        box("iron", -2.84, -0.43, z, 0.39, 0.33, 0.09)
    for y in range(-9, 2):
        beam(
            "oxide",
            (0.53 - 0.009 * y * y, y, 0.04),
            (0.53 - 0.009 * (y + 1) ** 2, y + 1, 0.04),
            0.079,
            0.083,
        )
    group("GrilleAndRail")
    save("Taberg")


def shed():
    ground(17, -5, 24, "mud")
    for s in [-1, 1]:
        for j in range(6):
            if s < 0 or j >= 5:
                tree(s * r(4.6, 7.3), j * 3.9, 0, r(8, 13), j % 2 == 0)
            scrub(s * r(3.2, 5.6), j * 3.9, 8)
        for j in range(40):
            lump("lichen", s * r(3, 8), r(-4, 23), 0, r(0.3, 1), 0.6, 0.18)
    for j in range(42):
        lump("slate", r(-7, 7), r(19, 23), r(0, 4), 2.1, 2.1, 3)
    group("Slope")
    box("cement", 0, 2.4, 0.51, 4.21, 4.8, 1.06)
    box("iron", 0, 2.4, 4.43, 4, 4.6, 6.85)
    for i in range(22):
        x = (i - 10.5) * 0.19
        z = 4.75 if 8 <= i <= 13 else 7.93
        m = ["red", "fade", "red", "damp", "fade"][i % 5]
        box(m, x, 0, (1 + z) / 2, 0.185, 0.126, z - 1)
        box("fade", x, 4.8, 4.48, 0.185, 0.12, 6.95)
        if i % 2:
            box("timber", x, -0.065, 1.48, 0.022, 0.012, r(0.25, 0.91))
    for s in [-1, 1]:
        for i in range(24):
            y = 0.1 + i * 0.2
            for z, h in [(3.01, 4), (6.48, 2.94)]:
                box(["red", "fade", "fade"][i % 3], s * 2.08, y, z, 0.11, 0.195, h)
            if i % 3 == 0:
                box("pine", s * 2.14, y, 1.93, 0.017, 0.041, r(0.4, 1.8))
        box("timber", s * 0.59, -0.083, 6.35, 0.105, 0.15, 3.2)
    for z in [4.78, 5.84, 7.15]:
        box("timber", 0, -0.091, z, 1.24, 0.15, 0.13)
    beam("timber", (-0.57, -0.16, 5.89), (0.56, -0.16, 7.12), 0.101)
    box("damp", 1.17, -0.11, 2.1, 1.12, 0.09, 2.16)
    for z in [1.33, 2.88]:
        box("iron", 1.55, -0.17, z, 0.42, 0.052, 0.058)
    gable(2.12, 2.4, 4.8, 7.91, 1.06, "red", "coal", "wood")
    group("BoardedTower")
    for s in [-1, 1]:
        x = s * 1.63
        for i in range(8):
            y = 4.8 + 2.18 * i
            box("timber", x, y, 2.53, 0.152, 0.15, 5.06)
            box("stone", x, y, 0.18, 0.44, 0.49, 0.36)
            box("timber", 0, y, 2.09, 3.59, 0.18, 0.22)
            if i < 7:
                for t in [-1, 1]:
                    beam(
                        "wood",
                        (x + t * 0.075, y, 0.3 if t < 0 else 2),
                        (x + t * 0.075, y + 2.18, 2 if t < 0 else 0.3),
                        0.119,
                    )
        for z in [2.28, 4.96]:
            box("timber", x, 12.42, z, 0.18, 15.4, 0.19)
        beam("coal", (0, 12.42, 5.61), (2.02 * s, 12.42, 5.06), 15.8, 0.098)
        box("iron", s * 0.67, 12.42, 2.5, 0.11, 15.4, 0.15)
    for i in range(55):
        box("wood", 0, 4.86 + i * 0.281, 2.4, 3.44, 0.271, 0.11)
    group("CoveredTrestle")
    save("Gruvbyggnad")


def huseby():
    stonebox("rough", 0, 6, 1.31, 10, 12, 3.98, 2.4)
    box("ochreplaster", 0, 6, 4.87, 9.96, 11.98, 3.15)
    gable(5, 6, 12, 6.43, 3.38, "ochreplaster", "tile", "lime")
    stonebox("brickred", 3, 8.5, 7.99, 0.66, 0.68, 2.08, 1.9)
    box("iron", 3, 8.5, 9.06, 0.8, 0.82, 0.16)
    for s in [-1, 1]:
        for j in range(45):
            y = j * 0.28 - 0.17
            beam("roof", (0, y, 9.89), (s * 5.22, y, 6.37), 0.061, 0.075)
        box("iron", s * 5.24, 6, 6.24, 0.13, 12.67, 0.14)
        post("zinc", s * 5.19, 0.25, 0, 6.29, 0.082)
        for i in range(5):
            y = 1.54 + i * 2.23
            for z in [1.73, 4.88]:
                box("wine", s * 5, y, z, 0.12, 1.09, 1.55)
                box("glass", s * 5.072, y, z, 0.04, 0.94, 1.41)
                box("red", s * 5.11, y, z, 0.06, 0.052, 1.43)
                for k in [-1, 0, 1]:
                    box("red", s * 5.11, y, z + k * 0.36, 0.06, 1, 0.045)
    for x in [-3.32, 0, 3.32]:
        for z in [1.74, 4.88]:
            if z > 4 and x <= 0:
                box("wine", x, -0.06, 4.64, 1.28, 0.14, 2.08)
                box("oak" if x == 0 else "damp", x, -0.14, 4.64, 1.14, 0.055, 1.97)
                continue
            box("wine", x, -0.05, z, 1.26, 0.15, 1.61)
            box("glass", x, -0.142, z, 1.1, 0.035, 1.45)
            for k in [-1, 0, 1]:
                box("red", x + 0.27 * k, -0.168, z, 0.043, 0.05, 1.46)
                box("red", x, -0.171, z + 0.36 * k, 1.1, 0.05, 0.05)
            box("salt", x, -0.12, z - 0.85, 1.4, 0.28, 0.09)

    def arc(a):
        return (cos(a), -0.08, 7.42 + sin(a))

    for i in range(16):
        a, c = arc(i * pi / 16), arc((i + 1) * pi / 16)
        face("glass", [(0, -0.08, 7.42), a, c])
        beam("red", a, c, 0.16, 0.098)
    for k in [-1, 0, 1]:
        h = (1 - (k * 0.45) ** 2) ** 0.5
        box("wine", k * 0.45, -0.13, 7.42 + h / 2, 0.067, 0.088, h)
    box("red", 0, -0.14, 7.42, 2.1, 0.16, 0.11)
    box("red", 0, -0.14, 7.84, 1.78, 0.09, 0.049)
    box("wood", -3.32, -0.79, 3.54, 1.62, 1.61, 0.14)
    for x in [-3.96, -2.69]:
        box("timber", x, -1.34, 2.32, 0.128, 0.134, 4.64)
        box("timber", x, -0.71, 4.61, 0.087, 1.37, 0.093)
        beam("timber", (x, -1.4, 4.61), (x, -5.58, 1.05), 0.103)
        beam("timber", (x, -1.4, 3.44), (x, -5.58, -0.06), 0.164, 0.202)
    for i in range(19):
        y = -1.65 - i * 0.211
        z = 3.38 - i * 0.18
        box("wood", -3.32, y, z, 1.35, 0.245, 0.092)
        if i % 4 == 0:
            for x in [-3.96, -2.69]:
                box("timber", x, y, z + 0.48, 0.09, 0.09, 1.24)
    group("GableAndStairs")
    box("grass", -2.6, 2, -0.68, 15.2, 22, 1.36)
    face("grass", [(5, -9, 0), (7, -9, -0.85), (7, 13, -0.85), (5, 13, 0)], 3)
    for i in range(80):
        y = r(-8.8, 12.7)
        x = r(5.2, 6.84)
        z = (5 - x) * 0.425
        lump("lichen" if i % 4 == 0 else "grass", x, y, z, 0.43, 0.48, 0.235)
        if i % 3 == 0:
            reeds(x, y, z, 0.52)
    for x, y in [(-7, -3), (-7, 1), (-8, 8), (-1, -6), (4.5, -4.5)]:
        if x < -5:
            tree(x, y, 0, r(8, 12))
        scrub(x, y, 7)
    group("MillBank")
    box("water", 9, 2, -0.707, 5, 22, 0.036)
    for j in range(90):
        box(
            "glassblue",
            r(6.91, 11.35),
            r(-8.6, 12.69),
            -0.684,
            0.026,
            r(0.11, 0.6),
            0.008,
            yaw=r(-0.4, 0.4),
        )
    group("WaterPreview")
    save("Huseby")


if __name__ == "__main__":
    kleva()
    portal()
    shed()
    huseby()
