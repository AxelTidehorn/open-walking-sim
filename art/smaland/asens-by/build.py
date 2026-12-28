"""Åsens by exterior studies. Run with Python, numpy, Pillow and trimesh 4+."""

from math import sin, cos, atan, pi, hypot
from random import Random
import numpy as np
from PIL import Image
import trimesh as tm

rng = np.random.default_rng(128)
r = Random(82).uniform
materials = {}
scene = tm.Scene()
parts = {}


def noise(x, y):
    a = rng.standard_normal((y, x)).astype("f")
    return np.asarray(Image.fromarray(a).resize((256, 256), Image.Resampling.BICUBIC))


def paint(name, colour, grain=False, moss=0, rough=0.89):
    field = noise(9, 9)
    value = 1 + 0.11 * field + 0.09 * noise(64, 64) + 0.12 * noise(256, 256)
    if grain:
        value += 0.13 * noise(170, 5) + 0.08 * noise(35, 3)
    rgb = value[:, :, None] * colour
    if grain:
        rgb[field + 0.6 * noise(120, 28) > 2.35] *= [0.55, 0.72, 0.83]
    if moss:
        mask = field + 0.6 * noise(48, 48) + 0.45 * noise(256, 256) > moss
        rgb[mask] = value[mask, None] * [149, 120, 49]
    tex = Image.fromarray(rgb.clip(0, 255).astype("uint8"))
    materials[name] = tm.visual.material.PBRMaterial(
        name=name, baseColorTexture=tex, metallicFactor=0, roughnessFactor=rough
    )


paint("red", [138, 48, 33], True)
paint("damp", [85, 36, 26], True)
paint("lime", [229, 220, 192], True)
paint("ochre", [184, 123, 54], True)
paint("pine", [117, 94, 69], True)
paint("iron", [54, 49, 44])
paint("glass", [51, 73, 81], rough=0.15)
paint("tile", [137, 80, 54], moss=1.48)
paint("lichen", [98, 74, 55], moss=0.12)
paint("stone", [117, 109, 96])
paint("grass", [101, 112, 54])
paint("sage", [142, 138, 63])
paint("gravel", [177, 155, 128])
paint("rut", [143, 123, 101])
paint("blue", [33, 78, 143])


# Author in metres, Z up. Each exposed face gets its own UV island.
def face(mat, points, scale=1):
    verts, indices, uv = parts.setdefault(mat, ([], [], []))
    i = len(verts)
    verts.extend(points)
    indices.extend((i, i + j, i + j + 1) for j in range(1, len(points) - 1))
    a, b, c = np.array([points[0], points[1], points[-1]])
    u, v = b - a, c - a
    u = u / np.linalg.norm(u)
    v = v - u * (v @ u)
    v = v / np.linalg.norm(v)
    uv.extend((np.array(points) - a) @ np.array([u, v]).T / scale + [r(0, 1), r(0, 1)])


def box(mat, x, y, z, w, d, h, roll=0, pitch=0, yaw=0):
    pts = []
    for k in (-1, 1):
        for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            a, b, c = i * w / 2, j * d / 2, k * h / 2
            b, c = b * cos(roll) - c * sin(roll), b * sin(roll) + c * cos(roll)
            a, c = a * cos(pitch) + c * sin(pitch), c * cos(pitch) - a * sin(pitch)
            pts.append(
                (
                    x + a * cos(yaw) - b * sin(yaw),
                    y + b * cos(yaw) + a * sin(yaw),
                    z + c,
                )
            )
    for ids in [
        (0, 3, 2, 1),
        (4, 5, 6, 7),
        (0, 1, 5, 4),
        (1, 2, 6, 5),
        (2, 3, 7, 6),
        (3, 0, 4, 7),
    ]:
        face(mat, [pts[i] for i in ids], 3 if mat in ("grass", "gravel", "rut") else 1)


def group(name):
    for mat, (v, f, uv) in parts.items():
        mesh = tm.Trimesh(
            v,
            f,
            process=False,
            visual=tm.visual.TextureVisuals(uv=uv, material=materials[mat]),
        )
        assert np.isfinite(uv).all() and mesh.area_faces.min() > 0
        scene.add_geometry(mesh, node_name=name + "_" + mat)
    parts.clear()


def save(name):
    global scene
    scene.apply_transform(tm.transformations.rotation_matrix(-pi / 2, [1, 0, 0]))
    scene.export(name + ".glb")
    scene = tm.Scene()


def window(x, y, z, w=1.12, h=1.32, rows=2):
    box("iron", x, y, z, w + 0.14, 0.12, h + 0.14)
    box("glass", x, y - 0.068, z, w, 0.03, h)
    for i in (-1, 0, 1):
        box("lime", x + i * w / 2, y - 0.1, z, 0.092 if i else 0.057, 0.1, h + 0.14)
    for i in range(rows + 1):
        box(
            "lime",
            x,
            y - 0.11,
            z + h * (i / rows - 0.5),
            w,
            0.083,
            0.086 if i in (0, rows) else 0.033,
        )
    box("lime", x, y - 0.14, z - h / 2 - 0.08, w + 0.24, 0.22, 0.06, roll=0.1)


def roof(w, d, h, mat):
    slope = 0.52
    length = (d / 2 + 0.38) * hypot(1, slope)
    n = round(length / 0.34)
    for side in (-1, 1):
        angle = -side * atan(slope)
        for j in range(n):
            t = (j + 0.5) * length / n
            box(
                mat,
                0,
                side * t * cos(angle),
                h + d * 0.26 - t * abs(sin(angle)),
                w + 0.72,
                length / n + 0.04,
                0.115,
                roll=angle + side * 0.075,
            )
        for i in range(round(w / 0.23) + 3):
            x = -w / 2 - 0.22 + i * 0.23
            box(
                mat,
                x,
                side * (d / 4 + 0.21),
                h + d * 0.13 - 0.033,
                0.095,
                length,
                0.086,
                roll=angle,
            )
        for end in (-1, 1):
            box(
                "pine",
                end * (w / 2 + 0.36),
                side * (d / 4 + 0.19),
                h + d * 0.13 - 0.14,
                0.09,
                length,
                0.21,
                roll=angle,
            )
        box("iron", 0, side * (d / 2 + 0.39), h - 0.27, w + 0.8, 0.13, 0.12)
        box(
            "iron",
            side * (w / 2 + 0.07),
            side * (d / 2 + 0.09),
            h / 2 - 0.08,
            0.09,
            0.09,
            h - 0.3,
        )
        box(
            "iron",
            side * (w / 2 + 0.07),
            side * (d / 2 + 0.23),
            h - 0.27,
            0.09,
            0.39,
            0.09,
        )
    box(mat, 0, 0, h + d * 0.26 + 0.06, w + 0.86, 0.23, 0.17)


def veranda():
    for s in (-1, 1):
        x = s * 0.86
        box("red", x, -3.96, 0.79, 0.64, 0.14, 0.71)
        window(x, -3.98, 1.82, 0.54, 1.21, 2)
        box("lime", s * 1.24, -3.96, 1.62, 0.15, 0.17, 2.52)
        box("red", s * 1.24, -3.47, 0.78, 0.14, 1, 0.75)
        box("glass", s * 1.24, -3.47, 1.82, 0.08, 0.91, 1.32)
        for z in (1.14, 1.8, 2.51):
            box("lime", s * 1.24, -3.47, z, 0.14, 1, 0.07)
        box("tile", s * 0.72, -3.63, 3.04, 1.66, 1.61, 0.14, pitch=s * 0.45)
        box("lime", s * 0.72, -4.43, 2.99, 1.66, 0.12, 0.17, pitch=s * 0.45)
        box("lime", s * 0.28, -4, 1.48, 0.55, 0.12, 2.14)
        window(s * 0.28, -4.06, 1.96, 0.4, 0.92)
        box("iron", s * 0.092, -4.1, 1.39, 0.05, 0.1, 0.13)
    box("lime", 0, -3.96, 2.61, 2.59, 0.18, 0.2)
    face("red", [(-1.32, -4, 2.71), (1.32, -4, 2.71), (0, -4, 3.32)])
    box("stone", 0, -3.52, 0.21, 2.68, 1.21, 0.42)


def house(name, w, d, h, door, windows):
    big = name == "Undantaget"
    small = name == "Brygghuset"
    y = -d / 2
    box("stone", 0, 0, 0.19, w, d, 0.38)
    box("damp", 0, 0, (h + 0.35) / 2, w - 0.03, d - 0.03, h - 0.35)
    for s in (-1, 1):
        for side, span in [(False, w), (True, d)]:
            n = round(span / 0.2)
            for i in range(n):
                t = span * ((i + 0.5) / n - 0.5)
                top = h + (0.52 * (d / 2 - abs(t)) if side else 0)
                base = r(0.32, 0.44)
                x0, y0 = (s * w / 2, t) if side else (t, s * d / 2)
                for bottom, upper, m in [(0.29, base, "damp"), (base, top, "red")]:
                    box(
                        m,
                        x0,
                        y0,
                        (bottom + upper) / 2,
                        span / n - 0.004,
                        r(0.05, 0.074),
                        upper - bottom,
                        yaw=side * pi / 2,
                    )
                box(
                    "red",
                    x0 if not side else x0 + s * 0.042,
                    y0 + s * 0.042 if not side else y0,
                    (top + base) / 2,
                    0.038,
                    0.045,
                    top - base,
                    yaw=side * pi / 2,
                )
        for x in (-w / 2, w / 2):
            box("lime", x, s * d / 2, (h + 0.3) / 2, 0.17, 0.17, h - 0.3)
    for x in windows:
        window(x, y - 0.07, 1.65, 1.08, 1.28)
        if big:
            window(x, y - 0.07, 3.43, 0.97, 0.45, 1)
    roof(w, d, h, "lichen" if small else "tile")
    if big:
        veranda()
        box("red", 1.33, 0, 5.75, 0.65, 0.7, 1.45)
        box("iron", 1.33, 0, 6.45, 0.8, 0.82, 0.16)
    else:
        box("lime", door, y - 0.09, 1.41, 1.39, 0.16, 2.27)
        for i in range(14):
            box("ochre", door, y - 0.19, 0.43 + i * 0.146, 1.14, 0.083, 0.142)
        if not small:
            window(door, y - 0.23, 2.12, 0.57, 0.32, 1)
        box("iron", door + 0.42, y - 0.27, 1.33, 0.16, 0.09, 0.05)
    front = y - (1.14 if big else 0.22)
    for i in range(3):
        box(
            "stone",
            door,
            front - 0.22 - i * 0.35,
            0.063 * (3 - i),
            1.63,
            0.43,
            0.126 * (3 - i),
        )
    group(name)
    for angle, span in [(pi, d), (pi / 2, w), (-pi / 2, w)]:
        positions = windows if angle == pi else [0]
        for x in positions:
            window(x, -span / 2 - 0.07, 1.65)
            if big and angle != pi:
                window(x, -span / 2 - 0.07, 4.52, 0.86, 0.89)
        rotation = np.array(
            [[cos(angle), sin(angle), 0], [-sin(angle), cos(angle), 0], [0, 0, 1]]
        )
        for vertices, _, _ in parts.values():
            vertices[:] = list(np.array(vertices) @ rotation)
        group("Windows" + str(round(angle * 180 / pi)))
    yard(w, d, door, front)
    save(name)


def yard(w, d, x, front):
    box("grass", 0, 0, -0.09, 22, 17, 0.18)
    length = 8.5 + front
    box("gravel", x, front - length / 2, 0.006, 2.14, length, 0.012)
    for i in range(300):
        a, b = r(-1.25, 1.25), r(-8.39, front - 0.15)
        size = r(0.015, 0.085)
        box(
            "stone" if i % 3 else "rut",
            x + a,
            b,
            0.014,
            size,
            size * 0.8,
            size * 0.43,
            yaw=r(0, 3),
        )
    for i in range(540):
        a, b = r(-10.8, 10.8), r(-8.35, 8.35)
        if (
            abs(a) < w / 2 + 0.03
            and abs(b) < d / 2 + 0.03
            or abs(a - x) < 1.02
            and b < 0
        ):
            continue
        for j in range(4):
            box(
                "sage" if j == 0 else "grass",
                a + r(-0.08, 0.08),
                b,
                r(0.03, 0.07),
                0.024,
                0.016,
                r(0.12, 0.24),
                pitch=r(-0.74, 0.74),
                yaw=r(0, 3),
            )
    for i in range(90):
        box(
            "gravel",
            (-1) ** i * 1.04 + x,
            r(-8.33, front - 0.2),
            0.006,
            0.17,
            r(0.13, 0.25),
            0.009,
            yaw=r(0, 3),
        )
    group("Garden")
    fence(-10, 6, 10)
    fence(-10, -6, 6, True)
    group("Fence")


def fence(x, y, n, turn=False):
    for i in range(n + 1):
        a, b = x + 2 * i * (not turn), y + 2 * i * turn
        for s in (-1, 1):
            box(
                "pine",
                a + 0.11 * s * turn,
                b + 0.11 * s * (not turn),
                0.66,
                0.08,
                0.08,
                r(1.38, 1.56),
                pitch=r(-0.08, 0.08),
            )
        if i < n:
            for j in range(5):
                box(
                    "pine",
                    a + (not turn),
                    b + turn,
                    0.34 + j * 0.17,
                    2.09,
                    0.088,
                    0.088,
                    pitch=-0.17,
                    yaw=turn * pi / 2,
                )


def parking():
    box("grass", 0, 0, -0.1, 30, 21, 0.2)
    box("gravel", 0, 0, 0.01, 26, 16, 0.02)
    box("gravel", 0, -9.25, 0.01, 6, 2.5, 0.02)
    for s in (-1, 1):
        box("rut", s * 0.77, -5, 0.022, 0.28, 11, 0.004)
        box("rut", 0, s * 0.77, 0.026, 22, 0.29, 0.004)
    for i in range(800):
        a, b = r(-13, 13), r(-8, 8)
        size = r(0.018, 0.1)
        box("stone", a, b, 0.024, size, size * 0.71, 0.024, yaw=r(0, 3))
    fence(-13, 8.5, 13)
    for a in range(-12, 13, 3):
        box("pine", a, 7.3, 0.34, 0.17, 0.17, 0.68)
    box("iron", -3.5, -8.4, 1.21, 0.07, 0.07, 2.42)
    box("blue", -3.5, -8.4, 2.16, 0.63, 0.064, 0.66)
    for x, z, w, h in [
        (-0.12, 0, 0.07, 0.44),
        (0.01, 0.19, 0.25, 0.06),
        (0.01, 0, 0.25, 0.06),
        (0.12, 0.09, 0.06, 0.22),
    ]:
        box("lime", x - 3.5, -8.44, z + 2.16, w, 0.03, h)
    group("Parking")
    save("Parking")


if __name__ == "__main__":
    house("Brygghuset", 7, 4.4, 2.92, -0.89, [1.34])
    house("Lillstugan", 12, 5.6, 3.62, 0, [-4.22, 4.22])
    house("Undantaget", 10.7, 6, 4.2, 0, [-2.99, 2.99])
    r = Random(48).uniform
    parking()
