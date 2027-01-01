"""Småland railway exteriors, metres, Z up before export."""

from pathlib import Path
import sys
from math import sin, cos, pi, atan2, hypot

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
    stonebox,
)
from schools import sign

paint("claret", (89, 44, 37), True)
paint("butter", (235, 211, 149), True)
paint("copperroof", (122, 77, 64), False, 1.9)
paint("honey", (191, 151, 117))
paint("wine", (122, 62, 49), True)


def hip(x, y, w, d, h, lift, mat, cut=None):
    a = w / 2 + 0.38
    b = d / 2 + 0.37
    c = a - (cut if cut != None else min(a * 0.7, b * 0.8))
    for s in [-1, 1]:
        p = [
            (x - a, y + s * b, h),
            (x + a, y + s * b, h),
            (x + c, y, h + lift),
            (x - c, y, h + lift),
        ]
        face(mat, p if s < 0 else p[::-1], 2)
        if c < a:
            end = [
                (x + s * a, y - b, h),
                (x + s * a, y + b, h),
                (x + s * c, y, h + lift),
            ]
            face(mat, end if s > 0 else end[::-1], 2)
            for t in [-1, 1]:
                beam(mat, (x + s * a, y + t * b, h), (x + s * c, y, h + lift), 0.09)
        box("iron", x, y + s * b, h, w + 0.88, 0.125, 0.14)
        for i in range(-int(c * 2), int(c * 2) + 1):
            beam(
                mat,
                (x + i * 0.5, y + s * b, h + 0.018),
                (x + i * 0.5, y, h + lift + 0.018),
                0.034,
            )
    box(mat, x, y, h + lift, 2 * c, 0.13, 0.115)


def pediment(x, y, z, a, h, m, edge):
    face(m, [(x - a, y, z), (x + a, y, z), (x, y, z + h)])
    for s in [-1, 1]:
        beam(edge, (x + s * a, y - 0.08, z), (x, y - 0.08, z + h), 0.2, 0.105)
    box(edge, x, y - 0.08, z, a * 2, 0.18, 0.102)


def clock(x, y, z, radius):
    def p(i, l):
        return (
            x + radius * l * sin(i * pi / 6),
            y - 0.088,
            z + radius * l * cos(i * pi / 6),
        )

    for i in range(24):
        a, b = p(i / 2, 1), p(i / 2 + 0.5, 1)
        face("ivory", [(x, y - 0.088, z), b, a])
        beam("iron", a, b, 0.083)
    for i in range(12):
        beam("black", p(i, 0.8), p(i, 0.95), 0.038)
    for i, l in [(10, 0.56), (2, 0.77)]:
        beam("black", p(0, 0), p(i, l), 0.059)


def window(x, y, z, w, h, m="claret", arch=False, door=False, cols=2):
    # Front elevation. z marks sill, h includes the arch.
    a = w / 2
    top = z + h - (a if arch else 0)
    box(m if door else "glass", x, y - 0.045, (z + top) / 2, w, 0.108, top - z)
    if door:
        box("glass", x, y - 0.105, top - 0.72, w * 0.8, 0.04, 0.99)
    if arch:
        for i in range(12):

            def pt(k):
                return (x + a * cos(k * pi / 12), y - 0.115, top + a * sin(k * pi / 12))

            face("glass", [(x, y - 0.115, top), pt(i), pt(i + 1)])
            beam(m, pt(i), pt(i + 1), 0.124, 0.13)
        box(m, x, y - 0.151, top + a / 2, 0.055, 0.07, a)
    for j in range(cols + 1):
        u = x - a + j * w / cols
        box(
            m,
            u,
            y - 0.138,
            (top + z) / 2,
            0.086 if j in [0, cols] else 0.045,
            0.079,
            top - z,
        )
    for k in [top, z] if arch else [top, z, top - h * 0.31]:
        box(m, x, y - 0.156, k, w + 0.132, 0.079, 0.084)
    if not door:
        box("cement", x, y - 0.12, z - 0.079, w + 0.21, 0.259, 0.089)
        for s in [-1, 1]:
            length = r(0.04, 0.21)
            box(
                "old",
                x + s * (a - 0.026),
                y - 0.009,
                z - 0.114 - length / 2,
                0.047,
                0.03,
                length,
            )


def block(x, y, w, d, h, m):
    box("ballast", x, y, 0.17, w + 0.09, d + 0.08, 0.35)
    box(m, x, y, (h + 0.32) / 2, w, d, h - 0.32)
    box("cream", x, y, h - 0.108, w + 0.14, d + 0.14, 0.226)
    for s in [-1, 1]:
        for t in [-1, 1]:
            post(
                "zinc",
                x + s * (w / 2 - 0.16),
                y + t * (d / 2 + 0.06),
                0.11,
                h - 0.22,
                0.061,
            )
        for i in range(3):
            box(
                "glass",
                x + s * (w / 2 + 0.01),
                y + (i - 1) * d * 0.238,
                h * 0.6,
                0.105,
                1.01,
                1.56,
            )
            box(
                "cream",
                x + s * (w / 2 + 0.07),
                y + (i - 1) * d * 0.238,
                h * 0.6,
                0.049,
                0.079,
                1.56,
            )
    for i in range(int(w / 3)):
        u = x + 3 * (i - (int(w / 3) - 1) / 2)
        for v in ([1.76, 5.25] if h > 6 else [1.76]):
            box("glass", u, y + d / 2 + 0.033, v, 1.12, 0.078, 1.57)
            box("cream", u, y + d / 2 + 0.09, v, 0.064, 0.05, 1.62)


def track(L, y):
    box("ballast", 0, y, -0.55, L, 3.55, 0.29)
    for i in range(int(L / 0.65)):
        x = -L / 2 + 0.33 + i * 0.65
        box("wood", x, y, -0.37, 0.245, 2.52, 0.144)
        for s in [-1, 1]:
            box("iron", x, y + s * 0.718, -0.292, 0.19, 0.32, 0.052)
    for s in [-1, 1]:
        box("oxide", 0, y + s * 0.718, -0.215, L, 0.108, 0.174)
        box("zinc", 0, y + s * 0.718, -0.121, L, 0.078, 0.024)


def platform(L, edge, tracks=1):
    box("tar", 0, (10 - edge) / 2, -0.33, L, 10 + edge, 0.66)
    box("cement", 0, -edge, -0.295, L, 0.28, 0.59)
    for x in range(-L // 2 + 1, L // 2, 2):
        box("wet", x, -edge, -0.28, 0.022, 0.299, 0.57)
        box("salt", x, -edge + 0.46, 0.008, 1.963, 0.122, 0.016)
        if x % 3 == 0:
            box("asphalt", x, -edge + 0.96, 0.006, 1.15, 0.42, 0.015)
    for j in range(tracks):
        track(L, -edge - 1.92 - j * 3.59)
    group("PlatformAndRails")


def bench(x, y):
    for s in [-1, 1]:
        box("iron", x + s * 0.74, y, 0.235, 0.061, 0.48, 0.47)
        box("iron", x + s * 0.74, y + 0.21, 0.58, 0.056, 0.055, 0.72)
    for i in range(4):
        box("oak", x, y - 0.18 + i * 0.12, 0.481, 1.96, 0.108, 0.042)
    for z in [0.72, 0.88]:
        box("oak", x, y + 0.18, z, 1.96, 0.05, 0.13)


def lamp(x, y):
    post("zinc", x, y, 0, 5.46, 0.079, 0.044)
    box("iron", x, y, 5.46, 0.58, 0.25, 0.109)
    box("ivory", x, y, 5.39, 0.51, 0.22, 0.077)


def canopy(w, y, z, d):
    box("coal", 0, y - d / 2, z, w, d, 0.112, roll=0.046)
    box("zinc", 0, y - d, z - 0.084, w, 0.13, 0.146)
    for i in range(-int(w / 6), int(w / 6) + 1):
        x = 3 * i
        box("iron", x, y - 0.066, z - 0.66, 0.091, 0.13, 1.26)
        beam("iron", (x, y - 0.064, z - 1.24), (x, y - d + 0.32, z - 0.097), 0.073)


def chimney(x, y, z):
    stonebox("brickred", x, y, z, 0.59, 0.65, 1.96, 2)
    box("soot", x, y, z + 0.98, 0.71, 0.76, 0.133)


def finish(name):
    group("Station")
    save(name)


def berga():
    platform(40, 8, 2)
    block(0, 0, 29, 8, 8.35, "ochreplaster")
    hip(0, 0, 29, 8, 8.35, 2.96, "copperroof")
    block(0, -2.14, 12, 5.65, 9.3, "ochreplaster")
    hip(0, -2.14, 12, 5.65, 9.3, 2.44, "copperroof", 1.45)
    for x in [-11, -5, 9]:
        chimney(x, 0, 11.43)
    for x in [-13, -10.65, -8.36, -4.66, -2.33, 0, 2.33, 4.66, 8.36, 10.65, 13]:
        y = -4.965 if abs(x) < 6 else -4
        door = x in [-10.65, 0]
        window(
            x,
            y,
            0.05 if door else 0.89,
            1.19,
            3 if door else 2.26,
            "claret",
            True,
            door,
        )
        window(x, y, 5.16, 1.09, 2.18)
        box("wine", x, y - 0.12, 7.44, 1.44, 0.24, 0.135)
        if abs(x) < 4 or x == 4.66:
            for j in range(13):
                beam(
                    "claret" if j % 2 else "ivory",
                    (x + (j - 6) * 0.141, y - 0.21, 3.54),
                    (x + (j - 6) * 0.141, y - 1.42, 2.29),
                    0.141,
                    0.053,
                )
    for x, w, y, z in [
        (0, 12, -5, 9.28),
        (-10.25, 8.5, -4, 8.32),
        (10.25, 8.5, -4, 8.32),
    ]:
        for h in [3.69, 4.8, 7.95]:
            box("wine", x, y - 0.031, h, w, 0.125, 0.101)
        for j in range(int(w * 2)):
            box(
                "claret",
                x - w / 2 + 0.24 + j * 0.5,
                y - 0.124,
                z - 0.25,
                0.099,
                0.32,
                0.5,
            )
    pediment(0, -5.32, 9.28, 1.95, 2.45, "trim", "claret")
    box("cream", 0, -5.16, 8.8, 2, 0.48, 1.36)
    clock(0, -5.44, 9.1, 0.58)
    sign("BERGA", 0, -5.031, 4.26, 2.86, "black")
    for x in [-7, 6.6]:
        bench(x, -5.9)
    lamp(-15, -6.8)
    lamp(14, -6.8)
    finish("Berga")


def savsjo():
    # Street elevation, lift the rails on the opposite side into their own group.
    box("asphalt", 0, 0, -0.34, 32, 18, 0.68)
    track(32, 10.76)
    group("Forecourt")
    block(0, 0, 23, 9, 4.79, "butter")
    hip(0, 0, 23, 9, 4.79, 3.56, "roof", 2.92)
    for x in [-6, 0, 6]:
        chimney(x, 0, 8.32)
    for i in range(143):
        box("butter", -11.4 + i * 0.16, -4.51, 2.6, 0.032, 0.04, 4.52)
    box("butter", 4.28, -4.9, 2.55, 7.6, 0.84, 4.48)
    pediment(4.28, -5.33, 4.75, 4.12, 3.89, "butter", "ivory")
    for s in [-1, 1]:
        beam("roof", (4.28, -2.49, 8.63), (4.28 + 4.15 * s, -2.49, 4.74), 6, 0.14)
        box("ivory", 4.28 + s * 3.79, -5.39, 2.5, 0.32, 0.16, 4.56)
        box("ivory", 11.39 * s, -4.52, 2.51, 0.26, 0.15, 4.58)
    for x in [-9.55, -6.64, -3.78, 1.99, 6.57, 9.88]:
        center = 0 < x < 8
        window(
            x,
            -5.33 if center else -4.54,
            1.46,
            1.42,
            1.83 if center else 1.36,
            "ivory",
            cols=3,
        )
    for i in range(20):

        def pt(j):
            return (
                4.28 + 0.47 * cos(j * pi / 10),
                -5.394,
                6.37 + 0.54 * sin(j * pi / 10),
            )

        face("glass", [(4.28, -5.394, 6.37), pt(i), pt(i + 1)])
        beam("ivory", pt(i), pt(i + 1), 0.115)
    for w, h in [(1, 0.062), (0.062, 1.08)]:
        box("ivory", 4.28, -5.45, 6.37, w, 0.081, h)
    window(4.28, -5.34, 0.69, 1.36, 2.86, "ivory", door=True, cols=1)
    window(-0.94, -4.53, 0.61, 1.11, 2.01, "ivory", door=True)
    box("tile", -0.94, -5, 3.12, 1.89, 1.12, 0.135, roll=0.41)
    pediment(4.28, -5.51, 3.59, 0.98, 0.69, "ivory", "cement")
    box("cement", 4.28, -6.05, 0.334, 2.66, 1.44, 0.67)
    for j in range(4):
        box("stone", 4.28, -7.76 + j * 0.28, 0.08 * (j + 1), 1.45, 0.29, 0.16 * (j + 1))
    for y in [-5.62, -6.76]:
        for i in range(6):
            box("iron", -5 + i * 1.6, y, 0.47 + i * 0.13, 0.055, 0.055, 0.94)
        for z in [0.48, 0.93]:
            beam("iron", (-5, y, z), (3, y, z + 0.65), 0.058)
    beam("cement", (-5, -6.18, -0.082), (3, -6.18, 0.552), 1.16, 0.206)
    bench(-8, -5.25)
    finish("Savsjo")


def hultsfred():
    platform(56, 10)
    block(0, 0, 45, 9, 4.76, "ochreplaster")
    hip(0, 0, 45, 9, 4.76, 3.55, "coal")
    block(0, -0.8, 21, 9, 8.35, "ochreplaster")
    hip(0, -0.8, 21, 9, 8.35, 3.53, "coal", 2.5)
    for x in [-17, -11.7, 11.7, 17]:
        chimney(x, 0, 8.76)
    for x in range(-21, 22, 3):
        y = -5.3 if abs(x) <= 10 else -4.5
        door = x in [-18, -9, 0, 9, 18]
        window(
            x,
            y,
            0.05 if door else 1,
            1.52,
            3.39 if door else 2.44,
            "claret",
            True,
            door,
        )
        if abs(x) < 10:
            window(x, y, 5.75, 1.33, 1.76)
        else:
            pediment(x, -3.87, 5.53, 0.89, 0.73, "glass", "coal")
    for j in range(84):
        x = -21 + j * 0.5
        y, z = (-5.41, 7.99) if abs(x) < 10.5 else (-4.61, 4.39)
        beam("wine", (x, y, z - 0.19), (x + 0.5, y, z + 0.19), 0.064)
        beam("wine", (x, y, z + 0.19), (x + 0.5, y, z - 0.19), 0.064)
    pediment(0, -5.69, 8.28, 2.88, 2.94, "ochreplaster", "ivory")
    clock(0, -5.72, 9.33, 0.55)
    box("blue", 0, -5.44, 4.99, 3.85, 0.19, 0.85)
    sign("HULTSFRED", 0, -5.54, 4.99, 3.38, "ivory")
    for s in [-1, 1]:
        for t in [-1, 1]:
            box("iron", s * 0.69, -0.8 + t * 0.67, 12.41, 0.11, 0.11, 1.36)
    hip(0, -0.8, 1.42, 1.42, 13.07, 0.75, "coal", 0.99)
    canopy(26, -5.325, 4.11, 2.79)
    for x in [-6, 5, 14]:
        bench(x, -6.12)
    for x in [-16, 10]:
        lamp(x, -8.7)
    finish("Hultsfred")


def vastervik():
    platform(42, 8, 2)
    box("asphalt", 0, -14.5, -0.4, 42, 1.99, 0.599)
    for y in [-9.92, -13.51]:
        for v, d in [(0, 1.27), (-1.27, 0.91), (1.27, 0.91)]:
            box("wood", 0, y + v, -0.201, 4.85, d, 0.153)
    beam("asphalt", (0, -8, -0.047), (0, -8.18, -0.171), 4.85, 0.09)
    for x in [-16, 15]:
        for y in [-9.94, -13.52]:
            box("oxide", x, y, -0.066, 0.36, 2.45, 0.103)
    for x in [13, 15.46, 17.92, 20.38]:
        box("salt", x, 4, 0.013, 0.105, 4.7, 0.029)
    tree(-16, 1, 0, 9)
    group("CrossingAndParking")
    block(0, 0, 23, 9, 11.76, "honey")
    for z in [4.21, 8.1, 11.65, 11.95]:
        box("ashlar", 0, 0, z, 23.41, 9.29, 0.19)
    for x in [-9, -6.33, 0, 6.33, 9]:
        window(x, -4.51, 0.19, 1.39, 3.09, "iron", True, x == 0)
        for z in [4.84, 8.72]:
            window(x, -4.51, z, 1.36, 2.13, "iron")
        if abs(x) > 4:
            pediment(x, -4.73, 7.15, 0.99, 0.47, "ivory", "cream")
    for x in [-11, -3.22, 3.22, 11]:
        box("ashlar", x, -4.67, 6, 0.83, 0.44, 12)
    for x in [-1.77, 0, 1.77]:
        for z in [4.83, 8.72]:
            window(x, -4.86, z, 1.28, 2.11, "iron")
        for a in [-1, 1]:
            box("ivory", x + a * 0.857, -4.87, 8.05, 0.23, 0.33, 7.64)
        for j in range(10):

            def arc(i):
                return (
                    x + 0.81 * cos(pi * i / 10),
                    -4.98,
                    7.06 + 0.81 * sin(pi * i / 10),
                )

            beam("ivory", arc(j), arc(j + 1), 0.19, 0.166)
    box("cream", 0, -4.66, 8.24, 6.44, 0.45, 8.11)
    for x in [-9, 0, 9]:
        box("cream", x, 0, 12.39, 4.55, 8.7, 0.67)
        box("ivory", x, 0, 12.78, 4.78, 8.93, 0.12)
        for i in range(-8, 9):
            box("old", x + i * 0.249, -4.38, 12.47, 0.087, 0.07, 0.29)
    canopy(24, -4.61, 3.94, 3.04)
    for x in [-11, -4, 4, 11]:
        post("iron", x, -7.41, 0, 3.88, 0.085)
    box("iron", 0, -7.66, 3.54, 3.61, 0.12, 0.58)
    sign("VÄSTERVIK", 0, -7.726, 3.53, 3.12, "ivory")
    bench(7, -6.38)
    lamp(9, -7.4)
    finish("Vastervik")


def yard():
    box("mud", 0, 0, -0.89, 29, 44, 0.58)
    for i in range(180):
        x = r(-5.4, 5.4)
        y = r(-21, 21)
        lump("grass" if i % 3 else "rut", x, y, -0.59, 0.66, 1.15, 0.11)
        if i % 2:
            reeds(x, y, -0.53, 0.5)
    for s in [-1, 1]:
        x = s * 8
        box("ballast", x, 0, -0.53, 3.68, 44, 0.29)
        for i in range(67):
            box("wood", x, i * 0.65 - 21.5, -0.34, 2.61, 0.23, 0.149)
        for k in [-0.718, 0.718]:
            box("oxide", x + k, 0, -0.192, 0.123, 44, 0.175)
            box("zinc", x + k, 0, -0.098, 0.088, 44, 0.021)
            beam("oxide", (x + k, -8, -0.13), (x + k + s * 4.31, 21, -0.13), 0.125)
        for i in range(36):
            u = i / 35
            box(
                "wood",
                x + s * (0.73 + u * 3.59),
                -3 + 24 * u,
                -0.37,
                2.54,
                0.21,
                0.128,
                yaw=-s * 0.147,
            )
        post("zinc", x - s * 2.52, 2, -0.55, 8.6, 0.107)
        beam("zinc", (x - s * 2.52, 2, 7.57), (x, 2, 6.05), 0.06)
        box("iron", x, 0, 6.05, 0.039, 44, 0.04)
    for x, y in [(4, -11), (-4, -13), (4, 11)]:
        post("iron", x, y, -0.61, 1.29, 0.081)
        box("black", x, y, 0.67, 0.67, 0.17, 0.55)
        for dx in [-0.16, 0.16]:
            box("amber", x + dx, y - 0.096, 0.69, 0.14, 0.037, 0.14)
    group("Sidings")
    for z, h, rad, top, m in [
        (-0.6, 0.8, 3.18, 3.18, "granite"),
        (0.2, 8.31, 3, 3, "brickred"),
        (8.51, 0.59, 3, 3.49, "brickred"),
        (9.1, 3.22, 3.49, 3.49, "brickred"),
        (12.32, 0.19, 3.94, 3.94, "iron"),
        (12.51, 1.08, 3.93, 0.16, "coal"),
    ]:
        post(m, 0, 7, z, h, rad, top, 24)
    for z, rad in [(7.47, 3.09), (9.05, 3.57), (11.87, 3.58)]:
        post("oxide", 0, 7, z, 0.14, rad, n=24)
    for i in range(24):
        a = (i + 0.5) * pi / 12
        for z, rad, w, h, m in [
            (10.58, 3.46, 0.21, 2.26, "oxide"),
            (7.98, 2.976, 0.19, 1, "iron"),
        ] + ([(5.95, 2.98, 0.49, 1.58, "glass")] if i % 3 == 0 else []):
            box(m, rad * sin(a), 7 - rad * cos(a), z, w, 0.129, h, yaw=a)
    finish("Varnamo")


if __name__ == "__main__":
    for build in [berga, savsjo, hultsfred, vastervik, yard]:
        build()
