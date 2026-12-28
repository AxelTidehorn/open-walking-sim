"""Småland school and sports exteriors. Local metres, camera looking along +Y."""

from pathlib import Path
import sys
from math import atan, hypot, pi, sin, cos
import numpy as np
from PIL import Image
from matplotlib.textpath import TextPath
from matplotlib.font_manager import FontProperties
import shapely as sh
import trimesh as tm

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "asens-by"))
import build as b
from build import paint, box, face, group, save, r

for key, rgb in {
    "ochrewood": [224, 193, 142],
    "ivory": [241, 236, 215],
    "concrete": [155, 149, 139],
    "old": [119, 110, 94],
    "cream": [210, 194, 163],
    "bronze": [72, 55, 49],
    "zinc": [132, 142, 146],
    "navy": [47, 50, 68],
    "black": [27, 29, 37],
    "lobby": [217, 197, 162],
    "bluegrey": [87, 107, 129],
    "asphalt": [81, 79, 77],
    "felt": [65, 64, 62],
}.items():
    paint(key, rgb, key in ("ochrewood", "bronze"))
    # Keep pronounced grain on trim, subtler variation across large panels.
    tex = b.materials[key]
    amount = 0.37 if key in ["ochrewood", "cream", "ivory", "navy"] else 0.62
    tex.baseColorTexture = Image.blend(
        Image.new("RGB", (256, 256), tuple(rgb)), tex.baseColorTexture, amount
    )
paint("brick", [103, 95, 90])
y, x = np.indices((512, 512))
u = (x + 32 * ((y // 20) % 2)) % 512
val = b.rng.uniform(0.78, 1.14, (26, 8))[y // 20, u // 64]
val[(y % 20 < 2) | (u % 64 < 3)] = 1.34
val += 0.104 * b.rng.standard_normal(x.shape)
b.materials["brick"].baseColorTexture = Image.fromarray(
    (val[:, :, None] * [109, 103, 103]).clip(0, 255).astype("uint8")
)
b.materials["glazing"] = tm.visual.material.PBRMaterial(
    name="glazing",
    baseColorFactor=[38, 63, 85, 32],
    alphaMode="BLEND",
    roughnessFactor=0.18,
    metallicFactor=0.06,
    doubleSided=True,
)
b.materials["light"] = tm.visual.material.PBRMaterial(
    name="light",
    baseColorFactor=[250, 242, 219, 255],
    emissiveFactor=[0.95, 0.85, 0.67],
    metallicFactor=0,
    roughnessFactor=0.5,
)


def sign(text, x, y, z, width, mat):
    path = TextPath(
        (0, 0), text, size=12, prop=FontProperties(family="DejaVu Sans", weight="bold")
    )
    bounds = path.get_extents()
    k = width / bounds.width
    shape = sh.Polygon()
    for loop in path.to_polygons():
        shape = shape.symmetric_difference(
            sh.Polygon((loop - (bounds.min + bounds.max) / 2) * k).buffer(0)
        )
    for tri in sh.get_parts(sh.constrained_delaunay_triangles(shape)):
        pts = list(sh.orient_polygons(tri).exterior.coords)[:3]
        face(mat, [(x + i, y - 0.052, z + j) for i, j in pts])
    for ring in sh.get_rings(sh.get_parts(sh.orient_polygons(shape))):
        for a, c in zip(ring.coords, ring.coords[1:]):
            face(
                mat,
                [
                    (x + i, t, z + j)
                    for (i, j), t in [(a, y), (c, y), (c, y - 0.052), (a, y - 0.052)]
                ],
            )


def glass(x, y, z, w, h, frame="ivory", rows=2, cols=2):
    box("black", x, y, z, w + 0.095, 0.15, h + 0.09)
    for i in range(cols):
        u = x + w * ((i + 0.5) / cols - 0.5)
        box(
            "bluegrey" if r(0, 1) < 0.43 else "glass",
            u,
            y - 0.079,
            z,
            w / cols,
            0.022,
            h,
        )
    for i in range(cols + 1):
        box(frame, x + w * (i / cols - 0.5), y - 0.113, z, 0.062, 0.105, h + 0.1)
    for j in range(rows + 1):
        box(frame, x, y - 0.114, z + h * (j / rows - 0.5), w, 0.11, 0.06)
    box("zinc", x, y - 0.14, z - h / 2 - 0.078, w + 0.19, 0.24, 0.046, roll=0.1)


def foundation(w, d):
    box("concrete", 0, 0, 0.26, w + 0.12, d + 0.12, 0.52)
    for i in range(round(4 * w)):
        box(
            "old",
            r(-w / 2, w / 2),
            -d / 2 - 0.067,
            0.076,
            r(0.05, 0.46),
            0.023,
            r(0.09, 0.24),
        )


def drains(w, d, h, mat):
    for s in [-1, 1]:
        x = s * (w / 2 - 0.31)
        box(mat, x, -d / 2 - 0.172, h / 2 + 0.18, 0.115, 0.115, h - 0.17)
        box(mat, x, -d / 2 - 0.27, 0.22, 0.115, 0.32, 0.115, roll=0.49)
        for z in np.arange(0.6, h, 1.9):
            box("iron", x, -d / 2 - 0.164, z, 0.15, 0.15, 0.046)
        box("old", x, -d / 2 - 0.48, 0.033, 0.52, 0.45, 0.05)


def pitched(x, y, w, d, h, slope, cross=False):
    a = atan(slope)
    run = d / 2 + 0.35
    for s in [-1, 1]:
        offset = s * run / 2
        u, v = (x + offset, y) if cross else (x, y + offset)
        z = h + (d / 2 - run / 2) * slope
        for mat, dx, dz, span in [
            ("tile", 0, 0, w + 0.57),
            ("ivory", w / 2 + 0.32, -0.044, 0.125),
            ("ivory", -w / 2 - 0.32, -0.044, 0.125),
        ]:
            if cross:
                box(mat, u, v + dx, z + dz, run / cos(a), span, 0.153, pitch=s * a)
            else:
                box(mat, u + dx, v, z + dz, span, run / cos(a), 0.153, roll=-s * a)
        if cross:
            if s == 1:
                face(
                    "ochrewood",
                    [
                        (x - d / 2, y - w / 2, h),
                        (x + d / 2, y - w / 2, h),
                        (x, y - w / 2, h + d * slope / 2),
                    ],
                )
        else:
            face(
                "ochrewood",
                [
                    (x + s * w / 2, y - s * d / 2, h),
                    (x + s * w / 2, y + s * d / 2, h),
                    (x + s * w / 2, y, h + d * slope / 2),
                ],
            )
            box("zinc", x, y + run * s, h - 0.23, w + 0.8, 0.135, 0.145)
            for i in range(round(w / 0.235)):
                box(
                    "tile",
                    x - w / 2 + 0.1 + i * 0.235,
                    v,
                    z + 0.101,
                    0.091,
                    run / cos(a),
                    0.083,
                    roll=-s * a,
                )


def mansarp():
    foundation(21, 9)
    box("ochrewood", 0, 0, 2.77, 21, 9, 4.55)
    for j in range(26):
        box("ochrewood", 0, -4.51, 0.59 + j * 0.172, 20.8, 0.046, 0.16, roll=0.09)
    for s in [-1, 1]:
        box("ivory", 10.46 * s, -4.48, 2.7, 0.18, 0.18, 4.52)
        box("ivory", 0, 4.56 * s, 4.54, 21.12, 0.14, 0.12)
        box("red", s * 2.39, 0, 7.44, 0.44, 0.63, 1.39)
        box("damp", s * 2.39, 0, 8.07, 0.58, 0.76, 0.17)
    for x in [-8.05, -5.12]:
        glass(x, -4.59, 2.06, 1.24, 2.26, rows=3)
    pitched(0, 0, 21, 9, 5, 0.59)
    drains(21, 9, 4.95, "ivory")
    group("School")
    box("ochrewood", 0, -3.04, 5.57, 5, 3.8, 2.17)
    for i in range(28):
        box("ochrewood", -2.44 + i * 0.18, -4.96, 5.57, 0.167, 0.08, 2.14)
    glass(0, -5.04, 5.7, 1.87, 1.02, cols=3)
    pitched(0, -3.04, 3.8, 5, 6.65, 0.53, True)
    box("ivory", 0, -5.32, 6.94, 0.092, 0.13, 1.73)
    group("Dormer")
    box("concrete", 0, -5.61, 0.22, 6.5, 2.23, 0.44)
    box("bronze", -0.88, -4.64, 1.61, 1.32, 0.19, 2.38)
    glass(-0.88, -4.77, 2.44, 1.05, 0.51, "bronze", 1, 2)
    box("zinc", -0.49, -4.82, 1.42, 0.055, 0.092, 0.32)
    for x in [-2.84, -1, 1, 2.84]:
        box("ivory", x, -6.47, 1.91, 0.145, 0.145, 3.06)
        for s in [-1, 1]:
            box("ivory", x + 0.27 * s, -6.47, 3.02, 0.087, 0.092, 0.78, pitch=s * 0.76)
    for s in [-1, 1]:
        for z in [0.54, 1.27]:
            box("ivory", 1.92 * s, -6.47, z, 1.85, 0.088, 0.085)
        for x in [1.46, 2.37]:
            for t in [-1, 1]:
                box("ivory", s * x, -6.47, 0.9, 0.071, 0.074, 1.13, pitch=t * 0.9)
    for i in range(3):
        box("concrete", 0, -6.9 - 0.33 * i, 0.071 * (3 - i), 2, 0.35, 0.142 * (3 - i))
    pitched(0, -5.7, 2.31, 6.3, 3.39, 0.42, True)
    box("ivory", 0, -6.88, 3.4, 6.4, 0.16, 0.13)
    sign("MÅNSARPS SKOLA", 0, -6.91, 3.78, 3.43, "black")
    sign("18   96", 0, -6.91, 4.21, 0.95, "black")
    group("Porch")
    box("grass", 0, 0, -0.076, 30, 24, 0.15)
    box("asphalt", 0, -9.65, 0.008, 2.56, 4.7, 0.016)
    for s in [-1, 1]:
        for i in range(7):
            box("iron", s * (1.4 + 2 * i), -9.16, 0.65, 0.054, 0.054, 1.3)
        for z in [0.08, 1.22]:
            box("iron", 7.4 * s, -9.16, z, 12, 0.037, 0.036)
        for i in range(100):
            box("zinc", s * (1.4 + 0.12 * i), -9.16, 0.65, 0.013, 0.013, 1.13)
    group("FenceAndPath")
    save("Mansarp")


def flat(x, y, w, d, h, mat):
    box("concrete", x, y, 0.29, w + 0.07, d + 0.07, 0.58)
    box(mat, x, y, h / 2 + 0.26, w, d, h - 0.52)
    box("felt", x, y, h + 0.01, w + 0.14, d + 0.14, 0.12)
    box("zinc", x, y - d / 2 - 0.069, h - 0.035, w + 0.22, 0.15, 0.117)


def sanda():
    foundation(64.93, 13.04)
    flat(0, 0, 65, 13, 9.42, "cream")
    for z in [3.19, 6.81]:
        box("bronze", 0, -6.54, z, 64.51, 0.11, 2.32)
        for i in range(52):
            x = -31.875 + 1.25 * i
            glass(x, -6.67, z, 1.016, 1.91, "bronze", 1, 1)
            box("bronze", x, -6.81, z + 0.42, 1.04, 0.086, 0.055)
    for x in [-21, -13, -5, 3, 11, 19, 27]:
        box("old", x, -6.52, 4.92, 0.025, 0.04, 8.77)
    for x in [9, 16, -24]:
        box("felt", x, 1, 9.79, 0.93, 0.91, 0.74)
        box("zinc", x, 1, 10.17, 1.1, 1.12, 0.115)
    sign(
        "SANDAGYMNASIET    SANDA IDROTTSHÖGSTADIUM", -13.48, -6.61, 8.71, 34.4, "black"
    )
    sign(
        "SANDAGYMNASIET    SANDA IDROTTSHÖGSTADIUM", -13.48, -6.69, 8.76, 34.4, "ivory"
    )
    group("TeachingBlock")
    flat(12, -11.8, 39, 10.51, 4.54, "cream")
    for j in range(10):
        box("cream", 12, -17.086, 0.67 + j * 0.135, 38.93, 0.069, 0.123)
    for i in range(17):
        if i not in (4, 10, 16):
            glass(-5.3 + i * 2.15, -17.15, 2.72, 1.45, 2.04, "ivory", 1, 1)
    for x in [5, 29]:
        box("zinc", x, -17.32, 2.27, 0.1, 0.11, 4.54)
        box("old", x, -17.41, 0.063, 0.76, 0.56, 0.11)
    box("concrete", 12, -17.24, 4.21, 39.46, 1.12, 0.19)
    # Mineral runs below the low wing's metal sills.
    for i in range(17):
        if i not in (4, 10, 16):
            for side in (-1, 1):
                x = -5.3 + i * 2.15 + 0.68 * side
                length = r(0.17, 0.62)
                face(
                    "concrete",
                    [
                        (x, -17.129, 1.6 - length),
                        (x + 0.028, -17.129, 1.61),
                        (x - 0.035, -17.129, 1.61),
                    ],
                )
    group("LowWing")
    box("grass", 0, -8, -0.091, 83, 43, 0.18)
    box("asphalt", -20, -8.51, 0.009, 25, 3.19, 0.018)
    box("asphalt", 12, -18.54, 0.009, 39, 2.9, 0.018)
    for i in range(25):
        box("iron", -36 + 3 * i, -21, 0.71, 0.07, 0.07, 1.42)
    for z in [0.09, 1.28]:
        box("iron", 0, -21, z, 72, 0.047, 0.044)
    for i in range(360):
        box("iron", -36 + i * 0.2, -21, 0.68, 0.012, 0.012, 1.2)
    for j in range(7):
        box("iron", 0, -21, 0.19 + j * 0.15, 72, 0.011, 0.011)
    group("FieldEdge")
    save("Sanda")


def hall():
    # Keep the glazed entrance hollow so its stair is visible.
    for s in [-1, 1]:
        flat(s * 12.44, 0, 14.4, 18, 11.02, "brick")
        for z, h in [(2.63, 4.06), (7.94, 1.88)]:
            glass(s * 12.44, -9.1, z, 14.21, h, "black", 2, 9)
        box("navy", s * 4.67, -9.81, 6.1, 1.26, 2, 12.2)
        for j in range(8):
            box("black", s * 4.67, -10.817, 1.47 * j + 1.14, 1.27, 0.026, 0.021)
        box("light", s * 4.64, -10.89, 2.43, 0.17, 0.13, 0.14)
        box("black", s * 4.65, -10.9, 1.6, 0.35, 0.14, 0.48)
    flat(0, 2.93, 10.53, 12.13, 11.04, "concrete")
    box("navy", 0, -7.11, 10.93, 8.26, 7.44, 2.54)
    box("black", 0, -7.11, 12.24, 10.74, 7.65, 0.13)
    sign("IDROTTSHUSET", 0, -10.87, 10.46, 7.93, "light")
    group("Hall")
    for s in [-1, 1]:
        box("lobby", s * 4.01, -6, 4.85, 0.13, 5.72, 9.66)
    box("lobby", 0, -3.23, 4.83, 8, 0.24, 9.63)
    for j in range(3):
        z = j * 3.23
        box("concrete", 0, -5.25, z + 0.095, 8.06, 4.16, 0.19)
        for x in [-1.42, 2.1]:
            box("light", x, -6.66, z + 3.1, 1.18, 0.88, 0.082)
        glass(1.37, -3.42, z + 1.42, 1.74, 2.42, "navy", 1, 2)
    for j in range(2):
        for flight in [0, 1]:
            signx = 1 - 2 * flight
            y = -7.84 - 1.36 * flight
            base = 0.19 + 3.23 * j + 1.615 * flight
            for i in range(10):
                x = signx * (-2.54 + 0.34 * i)
                h = (i + 1) * 0.1615
                box("old", x, y, base + h - 0.115, 0.343, 1.36, 0.23)
                box("black", x, y - 0.65, base + h + 0.44, 0.031, 0.033, 0.91)
            box(
                "black",
                -0.995 * signx,
                y - 0.65,
                base + 1.81,
                3.83,
                0.061,
                0.053,
                pitch=-0.443 * signx,
            )
        box("concrete", 1.58, -8.5, base - 0.077, 1.84, 2.73, 0.155)
        box("concrete", -3.34, -8.5, base + 1.55, 1.28, 2.73, 0.128)
    box("concrete", 0, -9, 0.075, 8, 3.54, 0.15)
    for z in [3.42, 6.65]:
        for x in np.arange(-3.9, -2.61, 0.12):
            box("black", x, -9.84, z + 0.48, 0.027, 0.039, 0.96)
        box("black", -3.32, -9.84, z + 0.98, 1.38, 0.05, 0.058)
    group("Stair")
    for x in [-4, -2.61, 0.17, 2.6, 4]:
        box("black", x, -10.73, 4.84, 0.113, 0.19, 9.68)
    for z in [0.18, 2.6, 3.36, 5.18, 6.52, 8.16, 9.66]:
        box("black", 0, -10.72, z, 8.09, 0.17, 0.104)
    for s in [-1, 1]:
        box("navy", s * 3.3, -10.73, 2.95, 1.39, 0.18, 0.66)
        box("zinc", s * 2.81, -10.88, 1.25, 0.04, 0.05, 0.69)
    box("navy", 0, -10.72, 0.34, 5.26, 0.24, 0.54)
    face(
        "glazing",
        [(-4, -10.68, 0.04), (4, -10.68, 0.04), (4, -10.68, 9.69), (-4, -10.68, 9.69)],
    )
    group("CurtainWall")
    box("asphalt", 0, -3, -0.08, 46, 30, 0.16)
    for j in range(8):
        for i in range(24):
            x = -6.9 + i * 0.6 + 0.29 * (j % 2)
            box(
                "concrete" if r(0, 1) > 0.14 else "old",
                x,
                -10.93 - j * 0.58,
                0.017,
                0.594,
                0.572,
                0.034,
            )
    for x in [-5.47, 5.47]:
        box("black", x, -11.34, 0.039, 0.41, 0.42, 0.015)
        for j in range(9):
            box("zinc", x - 0.172 + j * 0.043, -11.34, 0.051, 0.018, 0.39, 0.01)
    group("Apron")
    save("Idrottshuset")


if __name__ == "__main__":
    mansarp()
    sanda()
    hall()
