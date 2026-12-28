"""Model coordinates in metres, Z up until export."""

import sys
from pathlib import Path
from math import sin, cos, pi, atan2, hypot, sqrt
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "schools"))
from schools import b, box, face, group, save, sign, glass, paint, r

for name, col in {
    "signal": (193, 31, 37),
    "yellow": (246, 192, 42),
    "sand": (222, 187, 115),
    "steel": (165, 171, 180),
    "arena": (187, 188, 192),
    "coal": (39, 44, 55),
    "white": (227, 228, 223),
    "clay": (113, 64, 50),
    "panel": (44, 63, 101),
    "plant": (83, 108, 68),
    "shadow": (24, 34, 41),
    "worn": (183, 176, 154),
}.items():
    paint(name, col)
    tex = b.materials[name]
    tex.baseColorTexture = Image.blend(
        Image.new("RGB", (256, 256), col), tex.baseColorTexture, 0.43
    )

# Broken painted markings with aggregate showing through.
paint("stripe", [220, 215, 201])
field = b.noise(32, 32) + 0.64 * b.noise(256, 256)
tex = b.materials["stripe"]
rgb = np.array(tex.baseColorTexture)
rgb[field > 1.16] = [96, 94, 88]
tex.baseColorTexture = Image.fromarray(rgb)
tex = b.materials["clay"]
v, u = np.indices((256, 256))
joints = (v % 16 < 2) | ((u + (v // 16 % 2) * 24) % 48 < 2)
img = np.array(tex.baseColorTexture)
img[joints] = [152, 131, 112]
tex.baseColorTexture = Image.fromarray(img)


def beam(mat, a, c, y, width, depth):
    x, z = a
    dx, dz = c[0] - x, c[1] - z
    box(
        mat,
        x + dx / 2,
        y,
        z + dz / 2,
        hypot(dx, dz),
        depth,
        width,
        pitch=-atan2(dz, dx),
    )


def post(x, y, h):
    box("zinc", x, y, h / 2, 0.095, 0.095, h)
    box("iron", x, y, 0.21, 0.17, 0.17, 0.42)
    box("coal", x, y - 0.3, h, 0.25, 0.78, 0.093)
    box("light", x, y - 0.49, h - 0.05, 0.18, 0.39, 0.03)


def ground(w, d, y):
    box("asphalt", 0, y, -0.083, w, d, 0.16)
    for i in range(13):
        x = r(-w * 0.43, w * 0.43)
        t = y - d / 2 + r(1, 6)
        for j in range(6):
            a = r(-0.76, 0.76)
            box("iron", x, t, 0.001, 0.36, 0.016, 0.005, yaw=a)
            x += 0.31 * cos(a)
            t += 0.31 * sin(a)


def curb(x, y, n):
    for i in range(n):
        box("concrete", x + i + 0.5, y, 0.072, 0.987, 0.18, 0.145)
        if i % 7 == 3:
            box("black", x + i + 0.5, y - 0.29, 0.006, 0.42, 0.33, 0.015)
            for k in range(9):
                box(
                    "zinc",
                    x + i + 0.32 + 0.045 * k,
                    y - 0.29,
                    0.016,
                    0.021,
                    0.31,
                    0.009,
                )


def marks(x, y, width, count):
    for i in range(count + 1):
        u = x + i * width
        for t in [-2.18, 2.18]:
            box("stripe", u, y + t, 0.009, 0.085, 0.67, 0.01)
        box("stripe", u, y - 2.46, 0.01, 0.58, 0.087, 0.011)
        if i < count:
            for j in range(6):
                box(
                    "felt",
                    u + width / 2 + r(-0.42, 0.42),
                    y + r(-0.72, 0.72),
                    0.003,
                    r(0.06, 0.32),
                    r(0.09, 0.38),
                    0.004,
                    yaw=r(-2, 2),
                )


def storefront():
    box("clay", 0, 0, 2.32, 22, 12, 4.64)
    box("felt", 0, 0, 4.66, 22.26, 12.25, 0.18)
    box("old", 0, -6.06, 0.27, 22, 0.15, 0.54)
    box("sand", -2.65, -6.07, 2.08, 14.7, 0.17, 3.18)
    for j in range(152):
        box("sand", -9.97 + j * 0.096, -6.17, 2.065, 0.024, 0.035, 3.13)
    for x in [-10.03, -4.88, 4.88]:
        box("bronze", x, -6.24, 2.39, 0.097, 0.14, 4.58)
        box("old", x, -6.34, 0.174, 0.37, 0.31, 0.05)
    for x, w, label in [
        (-7.49, 4.79, "Mathörnan  Välkommen"),
        (-0.02, 9.54, "till bygdens matvarubutik     ICA Mathörnan"),
    ]:
        box("white", x, -6.13, 4.09, w, 0.17, 0.64)
        sign(label, x, -6.23, 4.09, w - 0.24, "black")
    box("white", 2.52, -6.04, 5.46, 5.37, 0.19, 1.43)
    sign("ICA", 0.74, -6.15, 5.54, 1.53, "signal")
    sign("nära", 0.74, -6.15, 4.99, 0.73, "signal")
    sign("Mathörnan", 3.31, -6.15, 5.49, 3.42, "black")
    box("signal", 3.31, -6.16, 4.97, 3.49, 0.046, 0.117)
    glass(2.74, -6.26, 1.97, 2.61, 2.19, "bronze", 1, 1)
    for j in range(11):
        box("signal", 2.74, -6.39, 0.97 + 0.074 * j, 2.52, 0.045, 0.065)
    # Frames without temporary advertising copy.
    for i in range(9):
        x = -8.71 + i * 1.081
        box("signal", x, -6.225, 1.62, 0.8, 0.075, 1.11)
        box("ivory", x, -6.268, 1.56, 0.705, 0.02, 0.87)
        box("yellow", x + 0.087, -6.287, 1.48, 0.41, 0.026, 0.29)
        box("signal", x, -6.29, 1.88, 0.5, 0.026, 0.036)
    for x in [-9.3, -4.78, -0.31, 4.41]:
        for j in range(5):
            top = 3.63
            u = x + 0.036 * j
            face(
                "worn",
                [
                    (u, -6.192, top - r(0.18, 0.65)),
                    (u + 0.026, -6.192, top),
                    (u - 0.014, -6.192, top),
                ],
            )
    group("Shopfront")
    box("sand", 7.72, -6.14, 1.93, 2.64, 0.32, 3.4)
    for j in range(23):
        box("sand", 7.72, -6.32, 0.56 + 0.132 * j, 2.64, 0.064, 0.12)
    for x in [7.03, 8.29]:
        glass(x, -6.42, 1.71, 1.01, 2.49, "bronze", 2, 1)
        box("zinc", x + 0.32, -6.62, 1.47, 0.05, 0.077, 0.42)
    box("sand", 7.68, -7.12, 3.66, 5.44, 2.33, 0.16)
    box("signal", 7.68, -8.22, 4.12, 5.44, 0.22, 0.93)
    sign("ICA", 5.81, -8.36, 4.21, 1.19, "white")
    sign("nära", 5.81, -8.36, 3.84, 0.56, "white")
    sign("Måndag–Lördag  8–20", 8.39, -8.36, 4.29, 3.48, "white")
    sign("Söndag  10–20", 8.39, -8.36, 3.91, 2.43, "white")
    for x in [5.24, 10.05]:
        box("sand", x, -7.93, 1.99, 0.156, 0.156, 3.39)
        box("light", x, -7.37, 3.55, 0.47, 0.23, 0.054)
    box("concrete", 7.76, -7.3, 0.27, 5.39, 2.58, 0.54)
    box("concrete", 7.76, -8.73, 0.168, 5.39, 0.32, 0.336)
    box("concrete", 11.85, -7.58, 0.315, 3.02, 1.26, 0.11, pitch=0.143)
    for i in range(4):
        box("iron", 10.4 + i, -8.14, 0.91 - i * 0.134, 0.053, 0.055, 0.89)
    for h in [0.85, 1.33]:
        beam("iron", (10.38, h), (13.43, h - 0.42), -8.14, 0.049, 0.05)
    box("black", 6, -7.46, 1.07, 0.08, 0.096, 1.22)
    box("yellow", 6, -7.46, 1.78, 0.53, 0.42, 0.61)
    box("iron", 6, -7.68, 1.91, 0.37, 0.032, 0.066)
    group("Entry")
    ground(32, 26, -5)
    box("old", 0, -8.29, 0.061, 32, 4.56, 0.118)
    curb(-16, -10.65, 32)
    for x in [-9.7, -3.1, 3.5]:
        box("stripe", x, -11.78, 0.01, 0.088, 1.99, 0.014)
        box("stripe", x, -12.75, 0.012, 0.51, 0.092, 0.012)
    group("Kerbside")
    save("Mathornan")


def museum():
    box("shadow", 0, 1.6, 5.84, 75, 27, 11.68)
    box("white", 0, 1.5, 10.13, 75.2, 29, 4.72)
    box("felt", 0, 1.5, 12.58, 75.55, 29.3, 0.17)
    box("white", -20.2, -12, 5.65, 34.8, 2, 4.57)
    box("coal", -18.7, -13.1, 6.97, 30.9, 0.26, 0.95)
    for j in range(15):
        box("glass", -33 + j * 2.03, -13.25, 6.97, 1.94, 0.09, 0.75)
    for j in range(18):
        box("glass", -36.5 + j * 1.92, -11.97, 1.67, 1.86, 0.13, 3.21)
    for j in range(4):
        x = -34 + j * 9.15
        for side in [-1, 1]:
            beam("white", (x, 0.13), (x + side * 1.16, 3.5), -12.72, 0.67, 0.62)
    sign("IKEA", -31.4, -13.05, 10.47, 4.68, "coal")
    sign("museum", -31.4, -13.05, 8.89, 5.18, "coal")
    for j in range(25):
        x = -37 + j * 3
        box("steel", x, -13.009, 10.22, 0.021, 0.022, 4.35)
    group("Museum")
    box("coal", 17.42, -12.03, 2.74, 40.31, 0.27, 5.48)
    box("white", 17.45, -13.05, 5.51, 40.34, 2.45, 0.87)
    for j in range(20):
        box("glass", -1.6 + j * 2, -12.11, 6.76, 1.94, 0.12, 1.88)
    for j in range(5):
        x = 0.26 + j * 8.46
        for side in [-1, 1]:
            beam("white", (x, 5.76), (x + side * 0.88, 7.88), -13.07, 0.38, 0.55)
    for j in range(34):
        box("iron", -2.56 + j * 1.2, -14.22, 6.39, 0.036, 0.038, 1.14)
    box("iron", 17.45, -14.22, 6.94, 40.34, 0.059, 0.048)
    for j in range(32):
        h = 0.17 * (j + 1)
        box("old", -11.28 + j * 0.27, -13.72, h / 2, 0.283, 1.63, h)
    beam("white", (-11.44, 0.62), (-2.51, 6.17), -14.56, 0.94, 0.18)
    for j in range(4):
        x = 4 + j * 9.2
        box("black", x, -12.21, 1.47, 1.52, 0.14, 2.94)
        box("zinc", x + 0.55, -12.31, 1.38, 0.05, 0.061, 0.37)
    group("Gallery")
    box("white", -44, 1, 9.23, 13.2, 28, 0.32)
    for j in range(22):
        box("pine", -50 + j * 0.58, 1, 8.97, 0.2, 28, 0.36)
    for x in [-49, -39]:
        for y in [-12, 0, 12]:
            box("steel", x, y, 4.49, 0.18, 0.18, 8.99)
    group("Canopy")
    ground(112, 54, -8)
    box("concrete", -6, -15.88, 0.067, 99, 2.64, 0.127)
    curb(-55, -17.29, 99)
    marks(-13, -26.4, 2.65, 16)
    for j in range(7):
        x = -13 + j * 6.8
        box("concrete", x, -22.3, 0.48, 1.16, 1.19, 0.96)
        box("old", x, -22.3, 0.973, 1.08, 1.08, 0.063)
        for i in range(52):
            box(
                "plant" if i % 3 else "sage",
                x + r(-0.56, 0.56),
                -22.3 + r(-0.54, 0.54),
                1.08,
                0.12,
                0.17,
                r(0.29, 0.64),
                pitch=r(-1.1, 1.1),
                yaw=r(0, 6),
            )
    for x in [-30, -6, 19, 36]:
        post(x, -17, 7.3)
    for x in [-37, -29, -21]:
        box("black", x, -15.32, 0.47, 4.22, 1, 0.94)
    group("Parking")
    save("IkeaMuseum")


def cap(cx, y, width, depth, z, rise):
    # Circular-looking shallow barrel, closed at both ends.
    outline = [
        (cx + width * (i / 40 - 0.5), z + rise * (1 - (i / 20 - 1) ** 2))
        for i in range(41)
    ]
    for s in [-1, 1]:
        t = y + s * depth / 2
        points = [(x, t, h) for x, h in outline]
        face("arena", points if s == 1 else points[::-1], 5)
    for (x, a), (u, c) in zip(outline, outline[1:]):
        beam("felt", (x, a), (u, c), y, 0.37, depth + 0.53)
        for side in [-1, 1]:
            beam("coal", (x, a), (u, c), y + side * (depth / 2 + 0.24), 0.61, 0.21)


def quarter(side, y):
    for j in range(18):
        a, c = j * pi / 36, (j + 1) * pi / 36
        pts = [(side * 31.9, y, 4.41)] + [
            (side * (31.9 - 10.95 * cos(t)), y, 4.41 + 12.3 * sin(t)) for t in [a, c]
        ]
        face("glass", pts if side == -1 else pts[::-1], 4)
    for i in range(1, 10):
        h = 12.3 * sqrt(1 - (i / 10) ** 2)
        box("coal", side * (31.9 - 1.095 * i), y - 0.09, 4.41 + h / 2, 0.115, 0.18, h)


def arena():
    box("concrete", 0, 0, 2.19, 64.14, 91.12, 4.38)
    box("arena", 0, 0, 11.66, 64, 91, 14.64)
    cap(0, 0, 64, 91, 18.96, 9.1)
    for s in [-1, 1]:
        quarter(s, -45.58)
        for j in range(7):
            x = s * (23 + j * 1.22)
            box("coal", x, -45.72, 2.11, 1.12, 0.27, 4.11)
    for j in range(2):
        box("steel", -8 + j * 21, -46.41, 19.5, 4, 3.8, 8.9)
    box("arena", 2, -48.45, 12.21, 34, 6.12, 9.69)
    cap(2, -48.45, 34, 6.12, 17.04, 3.65)
    sign("HUSQVARNA  GARDEN", 2, -51.56, 10.42, 28, "panel")
    sign("HV71", 2, -51.56, 15.1, 4.5, "yellow")
    for i in range(6):
        glass(-11.1 + i * 5.19, -45.69, 2.15, 4.45, 4.06, "coal", 3, 4)
        box("steel", -11 + i * 5.19, -50.9, 3.73, 0.17, 0.18, 7.46)
        box("coal", -11 + i * 5.19, -48.5, 6.81, 0.25, 6.07, 0.34)
    group("WestEntrance")
    for s in [-1, 1]:
        for i in range(12):
            box("arena", s * 32.09, -40 + i * 7.28, 10.32, 0.23, 7.21, 12)
        box("panel", s * 32.14, 14, 9.48, 0.36, 9.61, 18.88)
        box("steel", s * 32.17, -2, 16.9, 0.18, 85, 0.42)
    for side in (-1, 1):
        for y in range(-39, 42, 6):
            box("zinc", side * 32.24, y, 8.52, 0.11, 0.14, 16.9)
            box("old", side * 32.27, y, 0.24, 0.14, 0.53, 0.42)
    group("LongSides")
    for s in [-1, 1]:
        quarter(s, -45.63)
    for j in range(14):

        def point(k, t):
            f = k / 14 - 0.5
            return (4.8 + f * (12 + 4 * t), -45.69, 11.1 + t * (14 - 4 * f * f))

        face("glass", [point(j, 0), point(j + 1, 0), point(j + 1, 1), point(j, 1)], 5)
        for t in (0, 0.4, 0.79):
            a, c = point(j, t), point(j + 1, t)
            beam("coal", (a[0], a[2]), (c[0], c[2]), -45.77, 0.094, 0.1)
        a, c = point(j, 0), point(j, 1)
        beam(
            "white" if j == 7 else "coal",
            (a[0], a[2]),
            (c[0], c[2]),
            -45.77,
            0.41 if j == 7 else 0.11,
            0.1,
        )
    for x in (11, 18):
        box("coal", x, 0, 27.23 - (x / 32) ** 2 * 9.1, 2.1, 2.1, 2.6)
        box("zinc", x, 0, 28.54 - (x / 32) ** 2 * 9.1, 2.7, 2.7, 0.32)
    for j in range(3):
        x = 26.1 + j * 1.59
        box("steel", x, -45.97, 3.38, 1.42, 0.78, 1.25)
        for k in range(9):
            box("coal", x, -46.39, 2.99 + k * 0.1, 0.93, 0.062, 0.047)
    for j in range(110):
        x = r(-31, 31)
        box("old", x, -45.57, 0.35, r(0.054, 0.45), 0.026, r(0.43, 1.34))
    sign("HUSQVARNA", -11, -45.64, 17.03, 16.9, "panel")
    sign("GARDEN", -11, -45.64, 13.79, 11.4, "panel")
    sign("HV71", 16.6, -45.68, 19, 4.3, "yellow")
    for j in range(6):
        for z in [1.32, 5.16, 9.12]:
            glass(-17.7 + j * 6.43, -45.72, z, 2.3, 1.24, "coal", 1, 3)
    for mat, (verts, _, _) in b.parts.items():
        verts[:] = [(-x, -y, z) for x, y, z in verts]
    group("EastEnd")
    ground(92, 141, 0)
    box("concrete", 0, -53, 0.073, 69, 14.8, 0.14)
    curb(-34, -60.49, 68)
    marks(-24, 52.4, 2.7, 18)
    for x in [-28, 28]:
        post(x, -59, 9)
        post(x, 56, 9)
    for j in range(5):
        x = -26 + j * 4.4
        box("old", x, -58, 0.33, 4.38, 1.91, 0.66)
        box("bronze", x, -58, 0.69, 4.23, 1.79, 0.084)
    group("Forecourts")
    for x, height in [(-26, 23), (-20, 17), (-15, 19)]:
        box("bronze", x, -58, height * 0.36, 0.32, 0.34, height * 0.72)
        for i in range(155):
            t = r(0.18, 1)
            angle = r(0, 2 * pi)
            radius = 1.6 * sin(pi * (t - 0.18) / 0.82) ** 0.55 * r(0.14, 1.1)
            cx = x + radius * cos(angle)
            cy = -58 + radius * sin(angle)
            z = height * t
            h = r(0.79, 1.66)
            ring = [
                (
                    cx + r(0.35, 0.76) * cos(a),
                    cy + r(0.35, 0.76) * sin(a),
                    z + r(-0.25, 0.25),
                )
                for a in [j * pi / 3 for j in range(6)]
            ]
            for j in range(6):
                mat = "ochre" if r(0, 1) < 0.61 else "sage"
                face(mat, [ring[j - 1], ring[j], (cx, cy, z + h)])
                face(mat, [ring[j], ring[j - 1], (cx, cy, z - h)])
    group("Poplars")
    save("HusqvarnaGarden")


if __name__ == "__main__":
    storefront()
    museum()
    arena()
