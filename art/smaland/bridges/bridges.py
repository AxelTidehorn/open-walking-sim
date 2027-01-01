"""Småland bridge and approach studies. Build in metres, Z up. Export Y up."""

from pathlib import Path
import sys
from math import sin, cos, pi, hypot, atan2
import numpy as np
from PIL import Image
import trimesh as tm

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "asens-by"))
import build as b
from build import box, face, group, save, r, paint

for k, rgb in dict(
    cement=(160, 155, 145),
    salt=(202, 200, 189),
    wet=(81, 78, 66),
    zinc=(145, 155, 153),
    tar=(67, 68, 69),
    coal=(38, 44, 46),
    oxide=(134, 73, 43),
    line=(210, 209, 196),
    green=(29, 78, 78),
    reed=(142, 132, 67),
    mud=(95, 81, 62),
    pink=(176, 129, 103),
    sand=(197, 155, 128),
    joint=(110, 85, 72),
    water=(46, 76, 88),
    glassblue=(68, 102, 114),
    poppy=(196, 92, 115),
    sun=(245, 201, 87),
    amber=(191, 138, 77),
    ballast=(100, 92, 87),
    oak=(167, 131, 89),
).items():
    paint(
        k,
        rgb,
        k in ["oak", "reed"],
        2.3 if k == "wet" else 0,
        0.26 if k in ["water", "glassblue"] else 0.82,
    )
for k, mat in b.materials.items():
    im = mat.baseColorTexture
    if k in ["cement", "salt", "wet", "sand", "pink", "zinc"]:
        a = np.asarray(im).astype(float)
        streak = np.maximum(b.noise(100, 3) - 0.8, 0)[:, :, None]
        a *= np.clip(1 - streak * 0.18, 0.55, 1)
        im = Image.fromarray(a.astype("uint8"))
    mat.baseColorTexture = im.resize((128, 128))
b.materials["pane"] = tm.visual.material.PBRMaterial(
    name="pane",
    baseColorFactor=[100, 155, 165, 83],
    alphaMode="BLEND",
    doubleSided=True,
    metallicFactor=0.15,
    roughnessFactor=0.18,
)


def beam(m, a, c, t, d=None):
    x, y, z = a
    u, v, h = c
    length = hypot(u - x, v - y)
    box(
        m,
        (x + u) / 2,
        (y + v) / 2,
        (z + h) / 2,
        hypot(length, h - z),
        t,
        d or t,
        pitch=-atan2(h - z, length),
        yaw=atan2(v - y, u - x),
    )


def post(m, x, y, z, h, rad, top=None, n=10):
    top = top or rad
    rings = [
        [
            (x + q * cos(i * 2 * pi / n), y + q * sin(i * 2 * pi / n), l)
            for i in range(n)
        ]
        for q, l in [(rad, z), (top, z + h)]
    ]
    lo, hi = rings
    face(m, lo[::-1])
    face(m, hi)
    for i in range(n):
        face(m, [lo[i - 1], lo[i], hi[i], hi[i - 1]], 2)


def strip(m, x1, x2, y, w, z1, z2=None, depth=0.03):
    z2 = z1 if z2 is None else z2
    beam(m, (x1, y, z1 - depth / 2), (x2, y, z2 - depth / 2), w, depth)


def poly(m, p):
    face(m, p, 2)


def slope(m, x1, z1, x2, z2, y1, y2):
    if x1 > x2:
        x1, z1, x2, z2 = x2, z2, x1, z1
    poly(m, [(x1, y1, z1), (x2, y1, z2), (x2, y2, z2), (x1, y2, z1)])


rock = tm.creation.icosphere(subdivisions=0)


def lump(m, x, y, z, w, d, h):
    v = rock.vertices * [w, d, h] * b.rng.uniform(0.85, 1.18, (12, 1)) + [x, y, z]
    for f in rock.faces:
        face(m, v[f])


def reeds(x, y, z, h):
    for j in range(10):
        a = r(0, 6.28)
        l = h * r(0.48, 1.23)
        u = x + r(-0.22, 0.22)
        v = y + r(-0.22, 0.22)
        p = [
            (u, v, z),
            (u + 0.06 * cos(a), v + 0.06 * sin(a), z),
            (u + 0.26 * sin(a), v + 0.26 * cos(a), z + l),
        ]
        m = ["reed", "grass", "sage"][j % 3]
        face(m, p)
        face(m, p[::-1])


def riprap(x, y1, y2, z=0, width=1.3):
    for i in range(int((y2 - y1) * 2.5)):
        u = x + r(-width, width)
        v = r(y1, y2)
        k = r(0.22, 0.72)
        lump(["stone", "wet", "lichen", "mud"][i % 4], u, v, z, k, k * 0.87, k * 0.83)
        if i % 4 == 0:
            reeds(u, v, z, 0.85)


def rail(x1, x2, y, z, col="zinc", step=2.4):
    for h in [0.39, 0.73, 1.1]:
        strip(col, x1, x2, y, 0.064, z + h, depth=0.074)
    for x in np.linspace(x1, x2, 1 + round((x2 - x1) / step)):
        box(col, x, y, z + 0.55, 0.075, 0.08, 1.1)
        box("coal", x, y, z + 0.044, 0.16, 0.17, 0.082)


def stain(x, y, z, h):
    for i in range(4):
        a = x + r(-0.19, 0.19)
        w = r(0.025, 0.11)
        p = [(a, y, z), (a + w / 2, y, z - r(0.15, 1) * h), (a + w, y, z)]
        face("oxide" if i == 0 else "wet", p if y < 0 else p[::-1])


def lamp(x, y, z, h=6, arm=1.1, material="coal"):
    s = 1 if y > 0 else -1
    post(material, x, y, z, h, 0.089, 0.055, 8)
    box(material, x, y - s * arm * 0.5, z + h, 0.082, arm, 0.088)
    box(material, x, y - s * arm, z + h - 0.062, 0.25, 0.5, 0.13)
    box("line", x, y - s * arm, z + h - 0.135, 0.212, 0.455, 0.025)


def road(a, c, w, z, lanes=2):
    strip("tar", a, c, 0, w, z, depth=0.096)
    for s in [-1, 1]:
        strip("line", a, c, s * (w / 2 - 0.24), 0.108, z + 0.007)
        for off in [0.34, 0.68]:
            strip("coal", a, c, s * w * off / 2, 0.095, z + 0.003)
    for x in np.arange(a + 1, c - 2, 6):
        for y in ([0] if lanes == 2 else [-3.15, 3.15]):
            strip("line", x, x + 2, y, 0.12, z + 0.009)
    if lanes == 4:
        for y in [-0.115, 0.115]:
            strip("line", a, c, y, 0.1, z + 0.008)
    for i in range(int((c - a) / 6)):
        x = r(a + 1, c - 1)
        y = r(-w * 0.4, w * 0.4)
        box(
            "ballast",
            x,
            y,
            z + 0.004,
            r(0.15, 1.5),
            r(0.09, 0.45),
            0.004,
            yaw=r(-0.2, 0.2),
        )


def finish(name, water=None):
    if water:
        x, y, w, d = water
        strip("water", x - w / 2, x + w / 2, y, d, 0)
        group("WaterPreview")
    save(name)


def lagan():
    # Five visible bays. Vault soffits, recessed masonry and wedge-shaped arch stones.
    for cx in [-16, -8, 0, 8, 16]:
        for j in range(16):
            a = pi * j / 16
            c = a + pi / 16
            x0 = cx - 3 * cos(a)
            x1 = cx - 3 * cos(c)
            h0 = 1.03 + 2.42 * sin(a)
            h1 = 1.03 + 2.42 * sin(c)
            face("wet", [(x0, -5, h0), (x0, 5, h0), (x1, 5, h1), (x1, -5, h1)])
            for s in [-1, 1]:

                def arc(t, outer):
                    return (
                        cx - (3 + outer) * cos(t),
                        s * 5.045,
                        1.03 + (2.42 + outer) * sin(t),
                    )

                p = [
                    (x0, 5 * s, h0),
                    (x1, 5 * s, h1),
                    (x1, 5 * s, 4.14),
                    (x0, 5 * s, 4.14),
                ]
                face("pink", p if s < 0 else p[::-1])
                p = [
                    arc(a + 0.003, 0),
                    arc(c - 0.003, 0),
                    arc(c - 0.003, 0.43),
                    arc(a + 0.003, 0.43),
                ]
                face("sand" if j % 3 else "pink", p if s < 0 else p[::-1])
        for s in [-1, 1]:
            box("wet", cx + 3 * s, 0, 0.24, 0.055, 10, 1.6)
    for i, x in enumerate(range(-20, 21, 8)):
        box("joint", x, 0, 1.76, 2, 9.96, 4.76)
        for s in [-1, 1]:
            for k in range(8):
                z = 0.02 + 0.515 * k
                width = 1.98 if k < 2 else 1.16
                for j in [-1, 1]:
                    box(
                        "wet" if k == 0 else ["pink", "sand", "pink"][(i + k + j) % 3],
                        x + j * width * 0.25,
                        5 * s,
                        z + 0.248,
                        width * 0.5 - 0.014,
                        0.12,
                        0.498,
                    )
            stain(x, s * 5.062, 4.11, 1.18)
            if i in (0, 5):
                continue
            lump("wet", x, 5.6 * s, 0.05, 1, 1.65, 0.43)
            lump("grass", x, 5.78 * s, 0.33, 0.79, 1.17, 0.23)
            for k in range(17):
                reeds(x + r(-0.6, 0.6), s * r(5.1, 6.7), 0.12, 0.7)
    box("cement", 0, 0, 4.17, 44, 10.36, 0.3)
    road(-27, 27, 6.4, 4.41)
    for s in [-1, 1]:
        box("sand", 0, 4.13 * s, 4.417, 54, 1.86, 0.19)
        rail(-22, 22, 4.95 * s, 4.51, "coal", 1.55)
        for x in range(-20, 21, 4):
            box("coal", x, 5.09 * s, 5.45, 1.4, 0.36, 0.25)
            for j in range(7):
                lump("grass", x - 0.61 + j * 0.2, 5.14 * s, 5.63, 0.19, 0.175, 0.125)
                lump(
                    "poppy" if j % 3 else "line",
                    x - 0.61 + j * 0.2,
                    5.19 * s,
                    5.73,
                    0.11,
                    0.095,
                    0.073,
                )
        for x in [-18, -2, 14]:
            lamp(x, 4.76 * s, 4.5, 5.27, 0.64)
        for x in [-12, 12]:
            post("line", x, 5.23 * s, 4.25, 8.5, 0.064)
            box("glassblue", x + 0.49, 5.23 * s, 11.44, 0.95, 0.034, 2.38)
            box("cement", x, 5.26 * s, 4.19, 0.66, 0.48, 0.54)
    group("Lagan")
    for s in [-1, 1]:
        box("grass", s * 24.35, 0, 2, 5.3, 25, 4.6)
        for a in [-1, 1]:
            slope("mud", s * 21.7, 4.29, s * 18.6, -0.1, 8.9 * a - 3.8, 8.9 * a + 3.8)
            riprap(s * 18.7, 8.9 * a - 3.7, 8.9 * a + 3.7)
            for i in range(14):
                reeds(s * 21.9, 8.9 * a + r(-3.7, 3.7), 4.12, 0.62)
        for edge in [-12.7, -5.1, 5.1, 12.7]:
            p = [
                (s * 21.7, edge, -0.12),
                (s * 18.6, edge, -0.1),
                (s * 21.7, edge, 4.29),
            ]
            face("mud", p if s * edge * (abs(edge) - 8) > 0 else p[::-1])
    for x in [-16, 0, 8]:
        for i in range(17):
            reeds(x + r(-0.75, 0.75), r(-7.3, -5.7), 0.26, r(0.56, 1.14))
    for x in [-21, 21]:
        for i in range(19):
            u = x + r(-0.75, 0.75)
            y = r(-12, -6)
            lump(
                "grass" if i % 3 else "sage",
                u,
                y,
                4.29 - (21.7 - abs(u)) * 1.42,
                0.77,
                0.94,
                1.09,
            )
    group("Banks")
    finish("Lagan", (0, 0, 45, 25))


def moheda():
    L = hypot(8, 16) / 2
    z = 2.65
    road(-20, 20, 8, z)
    box("cement", 0, 0, z - 0.46, 2 * L, 8.85, 0.74)
    for s in [-1, 1]:
        box("salt", 0, s * 4.18, z, 2 * L, 0.45, 0.28)
        rail(-L, L, s * 4.22, z + 0.14, "zinc", 1.8)
        for x in np.linspace(-L + 0.4, L - 0.4, 11):
            stain(x, s * 4.427, z - 0.16, 0.51)
        for i in np.linspace(-L, L, 95):
            box("zinc", i, s * 4.22, z + 0.67, 0.022, 0.028, 0.97)
        box("tar", s * (L - 0.08), 0, z + 0.003, 0.088, 7.99, 0.016)
        box("cement", s * (L - 0.52), 0, 0.87, 1.05, 9.12, 2.25)
        box("wet", s * (L - 0.52), 0, 0.135, 1.11, 9.17, 0.54)
        for y in [-4.3, 4.3]:
            beam("zinc", (s * L, y, z + 0.77), (s * (L + 5), y, z + 0.48), 0.12, 0.28)
            for i in range(1, 6):
                box("iron", s * (L + i), y, z + 0.29, 0.095, 0.086, 0.89)
            box("salt", s * (L + 3), y, z + 0.83, 0.16, 0.13, 0.23)
    group("Torpbruksvagen")
    for s in [-1, 1]:
        box("grass", s * (L + 20) / 2, 0, 1.12, 20 - L, 32, 2.78)
        box("gravel", s * (L + 20) / 2, 0, 2.53, 20 - L, 9.86, 0.11)
        for j in range(16):
            ya = -16 + 2 * j

            def bank(y):
                return 4.9 * s + 0.22 * y + 0.34 * sin(y * 1.8)

            ring = [
                (s * L, ya, 2.51),
                (bank(ya), ya, -0.28),
                (bank(ya + 2), ya + 2, -0.28),
                (s * L, ya + 2, 2.51),
            ]
            face("grass", ring if s < 0 else ring[::-1], 3)
            for i in range(4):
                y = ya + r(0, 2)
                x = bank(y)
                lump("wet" if i % 2 else "stone", x, y, 0.04, 0.48, 0.42, r(0.18, 0.56))
                reeds(x, y, 0.04, r(0.4, 1.12))
        for edge in [-16, 16]:
            p = [(s * L, edge, -0.28), (bank(edge), edge, -0.28), (s * L, edge, 2.51)]
            face("mud", p if s * edge > 0 else p[::-1])
        for i in range(28):
            x = s * r(L, 20)
            y = r(5, 15) * (-1 if i % 2 else 1)
            if x < 0 and y > 0:
                continue
            lump("grass" if i % 3 else "sage", x, y, 2.46, 0.65, 0.7, r(0.31, 1.2))
    # The path meets the south-east bridge end, mapped as unpaved.
    beam("gravel", (-L - 0.7, 4.7, 2.5), (-15.6, 16, 2.5), 2.1, 0.12)
    for i in range(75):
        y = r(-15.7, 15.7)
        x = 4.9 + 0.22 * y + 0.34 * sin(y * 1.8)
        reeds(x - 0.26, y, 0.05, r(0.49, 1.1))
        reeds(x - 9.52, y, 0.05, r(0.41, 0.89))
    group("StreamBanks")
    finish("Torpbruksvagen", (0, 0, 2 * L, 32))


def munksjo():
    L = hypot(266.2, 22.6) / 2
    z = 6.1
    box("cement", 0, 0, z - 0.9, 2 * L, 15.2, 1.52)
    road(-L - 18, L + 18, 8.5, z)
    for s in [-1, 1]:
        y = s * 7.39
        box("salt", 0, y, z - 0.57, 2 * L, 0.54, 1.79)
        box("ballast", 0, s * 5.87, z - 0.012, 2 * L + 36, 3.2, 0.26)
        strip("salt", -L - 18, L + 18, s * 4.32, 0.19, z + 0.16, depth=0.34)
        rail(-L, L, y, z + 0.27, "salt", 2.45)
        for x in range(-120, 121, 12):
            stain(x, s * 7.664, z - 0.17, 0.95)
    group("CarriagewayAndPaths")
    for s in [-1, 1]:
        y = s * 6.86
        for x in range(-96, 97, 48):
            post("wet", x, y, -0.6, 1.14, 2.38, 2.15)
            post("cement", x, y, 0.54, 4.1, 2.15, 1.01)
            post("green", x, y, z, 21, 0.58, 0.41, 14)
            post("zinc", x, y, z, 0.89, 0.607)
            post("oxide", x, y, z + 20.4, 0.61, 0.425)
            for direction in [-1, 1]:
                outer = x * direction == 96
                for j in range(4 if outer else 2):
                    p = (x + direction * 0.75, y, z + 13 + j * 0.82)
                    q = (
                        x
                        + direction * ((24.5 + j * 2.36) if outer else (20 + j * 2.1)),
                        y,
                        z + 0.29,
                    )
                    beam("salt", p, q, 0.107)
                    beam("zinc", (x, y, p[2]), p, 0.25)
                    box("salt", q[0], y, z + 0.285, 1.18, 0.52, 0.33)
                if direction == 1 and x < 96:
                    for j in range(2):
                        beam(
                            "salt",
                            (x, y, z + 15.46 - j * 0.82),
                            (x + 48, y, z + 15.46 - j * 0.82),
                            0.11,
                        )
    group("Stays")
    for s in [-1, 1]:
        box("cement", s * (L + 1), 0, 2.45, 3.5, 15.2, 5.9)
        box("cement", s * (L + 9), 0, 2.86, 18, 15, 6.27)
        for k in [-1, 1]:
            box("grass", s * (L + 11), 17.25 * k, 0.41, 14, 19.5, 1.82)
            box("ballast", s * (L + 11.7), 19 * k, 1.34, 2.57, 16, 0.095)
            for j in range(5):
                box(
                    "stone", s * (L + 11.7), k * (12.7 + j * 3), 1.39, 2.55, 0.026, 0.01
                )
        for k in [-1, 1]:
            box("gravel", s * (L + 5.9), 17.25 * k, 1.26, 3.6, 19.5, 0.24)
        box("wet", s * (L + 3.86), 0, 0.48, 0.48, 54, 1.32)
        riprap(s * (L + 2.7), -27, 27, 0.21, 0.76)
        for side in [-1, 1]:
            for i in range(28):
                x = s * (L + 1.6 + i * 0.57)
                level = 1.38 + (i + 1) * 0.172
                box(
                    "cement",
                    x,
                    side * 9.1,
                    (level + 1.17) / 2,
                    0.57,
                    2.92,
                    level - 1.17,
                )
                if i % 3 == 0:
                    box("iron", x, side * 10.4, level + 0.48, 0.06, 0.06, 0.98)
            beam(
                "iron",
                (s * (L + 1.6), side * 10.4, 2.53),
                (s * (L + 16.99), side * 10.4, 7.17),
                0.075,
            )
            box("cement", s * (L + 17.33), side * 9.1, 3.68, 1.34, 3.75, 4.98)
            for i in range(7):
                reeds(s * (L + 8.8), side * (12 + i * 2), 1.25, 1.14)
    group("Quays")
    finish("Munksjobron", (0, 0, 2 * L + 8, 54))


def oland():
    # Six variable-depth girders. Fit a shallow vertical curve to the long profile.
    z = 41.69
    for x in range(-390, 391, 130):
        box("wet", x, 0, 1.1, 5.92, 9.25, 3.6)
        box("cement", x, 0, 17.4, 5.65, 8.92, 29.3)
        for s in [-1, 1]:
            box("ballast", x, 4.465 * s, 17.25, 0.84, 0.025, 28.7)
            stain(x + 1.8, s * 4.47, 30, 7)
    for a in range(-390, 390, 130):

        def bottom(t):
            return z - 3.04 - 7.75 * (2 * t - 1) ** 2

        for j in range(26):
            t = j / 26
            v = (j + 1) / 26
            x0 = a + 130 * t
            x1 = a + 130 * v
            u = bottom(t)
            w = bottom(v)
            for s in [-1, 1]:
                pts = [
                    (x0, 4.74 * s, u),
                    (x1, 4.74 * s, w),
                    (x1, 4.74 * s, z - 0.55),
                    (x0, 4.74 * s, z - 0.55),
                ]
                face("cement", pts if s < 0 else pts[::-1], 6)
                box(
                    "ballast",
                    x0 + 0.025,
                    s * 4.746,
                    (u + z - 0.55) / 2,
                    0.045,
                    0.02,
                    z - 0.55 - u,
                )
            face(
                "wet", [(x0, -4.74, u), (x0, 4.74, u), (x1, 4.74, w), (x1, -4.74, w)], 4
            )
    for x in [-390, 390]:
        box("cement", x, 0, 36, 0.12, 9.48, 10.06)
    group("SixSpans")
    highway(-390, 390, z)
    # Apply the same grade to rails, lamps, markings and girders before adding water.
    for mesh in b.scene.geometry.values():
        x, y, h = mesh.vertices.T
        mesh.vertices[:, 2] -= 10.4 * (x / 390) ** 2 * np.clip((h - 3) / 26, 0, 1)
    finish("Olandsbron", (0, 0, 820, 128))


def highway(a, c, z):
    for start in range(a, c, 15):
        end = min(start + 15, c)
        box("cement", (start + end) / 2, 0, z - 0.48, end - start, 13.8, 0.76)
        road(start, end, 13, z, 4)
        for s in [-1, 1]:
            y = 6.68 * s
            box("salt", (start + end) / 2, y, z - 0.13, end - start, 0.36, 0.66)
            for h in [0.66, 1.18]:
                strip("zinc", start, end, y, 0.092, z + h, depth=0.104)
            strip("zinc", start, end, y - 0.12 * s, 0.13, z + 0.69, depth=0.27)
            for x in range(start, end, 3):
                box("zinc", x, y, z + 0.64, 0.08, 0.096, 1.07)
    for s in [-1, 1]:
        for x in np.arange(a + 10, c, 30):
            lamp(x, 6.68 * s, z + 0.12, 9, 2.52, "zinc")
    group("Highway")


def shore():
    highway(-32, 53, 10.2)
    box("cement", 12, 0, 8.82, 82, 9, 1.18)
    for x in [-12, 19, 50]:
        post("wet", x, 0, -0.8, 5.7, 1.75, n=16)
        post("cement", x, 0, 4.9, 1.92, 1.57, n=16)
        post("cement", x, 0, 6.82, 1.44, 1.57, 3.06, n=16)
    group("LowSpans")
    box("grass", -29, 0, 4.98, 6, 14, 10.2)
    box("cement", -25.75, 0, 5.12, 0.8, 14, 9.86)
    slope("stone", -25.36, 8.12, -17, 0.57, -7, 7)
    for s in [-1, 1]:
        for i in range(12):
            # continuous bank out to the gravel, with a closed end face
            y0, y1 = s * (7 + i), s * (8 + i)
            level = 0.55 + 9.45 * (12 - i) / 12
            low = level - 9.45 / 12
            top = [(-32, y0, level), (-26, y0, level), (-26, y1, low), (-32, y1, low)]
            face("grass", top if s > 0 else top[::-1], 3)
            for x in [-32, -26]:
                edge = [(x, y0, -0.52), (x, y1, -0.52), (x, y1, low), (x, y0, level)]
                face("mud", edge if s * (x + 29) > 0 else edge[::-1], 2)
        pts = [(-25.36, s * 7, 0.52), (-17, s * 7, 0.57), (-25.36, s * 7, 8.12)]
        face("stone", pts if s < 0 else pts[::-1])
    box("gravel", -21, 0, 0.01, 10, 45, 1.08)
    for s in [-1, 1]:
        box("gravel", -29, s * 20.75, 0.01, 6, 3.5, 1.08)
    for i in range(86):
        x = r(-17.05, -15.63)
        y = r(-22, 22)
        lump(
            ["stone", "wet", "lichen", "mud"][i % 4],
            x,
            y,
            0.21,
            r(0.44, 1.1),
            r(0.45, 1.3),
            r(0.65, 1.28),
        )
        if i % 2 == 0:
            reeds(x, y, 0.26, r(0.75, 1.6))
    for i in range(57):
        x = r(-25, -17.5)
        y = r(-21, 21)
        lump("stone", x, y, 0.54, r(0.06, 0.32), r(0.08, 0.27), 0.095)
        if i % 2 == 0 and abs(y) > 8:
            reeds(x, y, 0.55, r(0.46, 1.24))
    for x, y in [(-20, -14), (-24.4, -11), (-21.7, 16), (-20, 18), (-22, 12)]:
        post("stone", x, y, 0.53, 5, 0.22, 0.115)
        for j in range(8):
            a = j * 2.4
            end = (x + 2.54 * cos(a), y + 2.54 * sin(a), r(5.5, 8))
            beam("iron", (x, y, r(2.4, 4.9)), end, 0.109)
            lump("grass" if j % 2 else "sage", *end, 1.72, 1.76, 1.59)
    for i in range(82):
        x, y = r(-19.1, -17.1), r(-22, 22)
        lump("stone" if i % 2 else "wet", x, y, 0.56, 0.27, 0.39, 0.245)
        if i % 3 == 0:
            reeds(x, y, 0.58, 1.08)
    group("KalmarShore")
    finish("Jutnabben", (18, 0, 74, 45))


def kloster():
    # Local x south from the station. Track centres relative to the midpoint.
    box("ballast", 0, 0, -0.25, 85.4, 55, 0.48)
    for x, w in [(-24.4, 9), (-6.3, 6.25), (11.6, 7.86)]:
        box("cement", x, 0, 0.33, w, 55, 0.7)
        box("tar", x, 0, 0.69, w - 0.2, 55, 0.07)
        for s in [-1, 1]:
            u = x + s * (w / 2 - 0.49)
            box("salt", u, 0, 0.698, 0.98, 55, 0.065)
            box("line", u - s * 0.49, 0, 0.733, 0.123, 55, 0.016)
            for y in range(-27, 28):
                box("ballast", u, y, 0.735, 0.96, 0.021, 0.009)
            for y in [-22, -12, 12, 22]:
                post("zinc", u - s * 0.96, y, 0.72, 3.8, 0.072)
                post("salt", u - s * 0.96, y, 4.52, 0.23, 0.31)
    for x in [-16.4, -11.65, 0.3, 5.08]:
        box("ballast", x, 0, 0.008, 3.54, 55, 0.11)
        for i in range(-42, 43):
            box("stone", x, i * 0.64, 0.112, 2.52, 0.231, 0.124)
        for s in [-1, 1]:
            box("oxide", x + s * 0.74, 0, 0.21, 0.093, 55, 0.138)
            box("zinc", x + s * 0.74, 0, 0.29, 0.097, 55, 0.026)
        for y in [-17, 17]:
            beam("coal", (x, y - 10, 0.15 + 6), (x, y + 10, 0.15 + 6), 0.024)
            post("zinc", x + 2.01, y, 0.21, 6.37, 0.074)
            box("zinc", x + 1, y, 6.26, 2.13, 0.061, 0.092)
            for dx in [-0.5, 0.4]:
                box("iron", x + dx, y, 6.2, 0.04, 0.04, 0.13)
    for x, w in [(-36.6, 12.2), (32, 13)]:
        box("tar", x, 0, 0.083, w, 55, 0.18)
        for j in range(-24, 26, 6):
            box("line", x, j, 0.184, 0.12, 3, 0.015)
        for s in [-1, 1]:
            box("cement", x + s * w / 2, 0, 0.2, 0.26, 55, 0.28)
            for j in range(-24, 27, 6):
                box("iron", x + s * (w / 2 - 0.56), j, 0.182, 0.34, 0.65, 0.028)
    for x in [-29.9, 19.5]:
        for j in range(-27, 28, 3):
            box("zinc", x, j, 1, 0.046, 0.048, 2)
        for h in [0.35, 1.96]:
            box("zinc", x, 0, h, 0.04, 55, 0.051)
        for i in range(32):
            reeds(x + r(-0.32, 0.32), r(-27, 27), 0, r(0.29, 0.59))
    for x in [-24.4, -6.3, 11.6]:
        # Seats on concrete pads, drain lines and repaired platform paving.
        for y in [10, 20, -21]:
            box("cement", x, y, 0.735, 1.64, 3.55, 0.021)
            for k in [-1, 1]:
                box("iron", x, y + k * 0.96, 0.94, 0.46, 0.075, 0.41)
            for j in range(5):
                box("oak", x - 0.28 + 0.128 * j, y, 1.17, 0.115, 2.43, 0.068)
            for k in [-1, 1]:
                box("iron", x + 0.27, y + k * 0.96, 1.37, 0.046, 0.078, 0.63)
            for j in range(3):
                box("oak", x + 0.27, y, 1.36 + j * 0.14, 0.072, 2.43, 0.118)
        for y in [-24, -13, 6, 16, 25]:
            box("iron", x + 2.42, y, 0.731, 0.28, 0.53, 0.012)
            for j in range(6):
                box("zinc", x + 2.42, y - 0.22 + 0.088 * j, 0.74, 0.27, 0.016, 0.009)
    group("PlatformsTrackAndRoads")
    z = 7.74
    box("zinc", 0, 0, z - 0.46, 85.4, 5.2, 0.85)
    box("ballast", 0, 0, z - 0.024, 85.4, 5.22, 0.048)
    box("iron", 0, 0, z + 4.18, 85.4, 6.25, 0.211)
    box("oak", 0, 0, z + 4.039, 85.4, 6.14, 0.087)
    access = [-24.4, -6.3, 11.6]
    for s in [-1, 1]:
        for i in range(46):
            x = -42.7 + i * 85.4 / 45
            if not any(abs(x - a) < 1.55 for a in access):
                box("oak", x, s * 2.52, z + 2, 0.16, 0.22, 4.15)
            if i == 45:
                break
            u = x + 85.4 / 90
            if s < 0 and any(abs(u - a) < 1.86 for a in access):
                continue
            if s > 0 and any(abs(u - a) < 1.8 for a in access):
                continue
            box("pane", u, s * 2.52, z + 1.94, 1.74, 0.025, 3.88)
            for h in [0.33, 1.16, 3.86]:
                box("salt", u, s * 2.52, z + h, 1.88, 0.085, 0.064)
    for a in access:
        for s in [-1, 1]:
            for k in [-1, 1]:
                box("oak", a + s * 1.64, k * 2.52, z + 2, 0.15, 0.25, 4.15)
            post("cement", a + s * 1.52, 0, 0.72, 6.22, 0.48)
            box("zinc", a + s * 1.64, 4, 6, 0.137, 3.25, 11)
        box("glassblue", a, 4, 6.23, 3.21, 3.12, 11.06)
        box("zinc", a, 4, 11.95, 3.55, 3.39, 0.45)
        for h in np.arange(1.05, 11.71, 1.48):
            box("iron", a, 4, h, 3.34, 3.18, 0.094)
        for j in range(44):
            y = -2.6 - (j + 0.5) * 0.341
            h = z - (j + 1) * (z - 0.728) / 44
            box("cement", a, y, h - 0.108, 3.14, 0.35, 0.216)
            box("salt", a, y - 0.129, h, 3.087, 0.064, 0.022)
            if j % 4 == 0:
                for s in [-1, 1]:
                    box("zinc", a + s * 1.49, y, h + 0.46, 0.064, 0.064, 1.08)
        for s in [-1, 1]:
            for dz in [-0.22, 0.92]:
                beam(
                    "zinc",
                    (a + s * 1.49, -2.46, z + dz),
                    (a + s * 1.49, -17.67, 0.73 + dz),
                    0.093 if dz > 0 else 0.19,
                )
    for x in [-40, 40, 22]:
        for y in [-1.6, 1.6]:
            post("salt", x, y, 0.04, 6.98, 0.42)
    group("Klosterbron")
    finish("Klosterbron")


if __name__ == "__main__":
    for make in [lagan, moheda, munksjo, oland, shore, kloster]:
        make()
