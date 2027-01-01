"""North Munksjön. Local XY in metres east/north, Z up. See README for attribution."""

from pathlib import Path
import sys, json
from math import sin, cos, pi, hypot, atan2
import numpy as np
from PIL import Image, ImageDraw
import shapely as sh

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / "waterfront"))
from places import (
    b,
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
    masonry,
)

D = json.loads((here / "map.json").read_text())
lake = sh.Polygon(D["lake"])
earth = sh.box(*D["bounds"]) - lake
footprints = {
    int(i): sh.orient_polygons(sh.Polygon(p)) for i, (_, _, p) in D["buildings"].items()
}
piers = {319307947, 319307948, 319307949}
atoll = {310249113, 310249114, 310249115}
courts = {137461556, 152482274, 1172653883, 137461564, 840259047, 840259049}
campus = {
    23118740,
    137540886,
    99189274,
    99189275,
    168352973,
    269011464,
    269011467,
    269011472,
    269011475,
    307173763,
    577538755,
    1239941013,
    1252112083,
    1252112084,
    1252112085,
    1252112086,
}
MALL = 310249115
HIGH = 1172653883
POLICE = 137461556
COURT = 152482274
SPIRA = 151297446
TECH = 168352973
paint("honey", (192, 139, 68), True)
paint("violet", (115, 73, 137))
paint("light", (211, 211, 198))
paint("cafe", (168, 81, 39), True)
paint("bronze", (123, 103, 71))
paint("silver", (168, 178, 184))
paint("deck", (150, 127, 99), True)
paint("slate", (91, 101, 108))
paint("office", (54, 76, 88), False, 0, 0.2)
paint("asphalt", (77, 75, 73))
paint("canopy", (37, 37, 35))
masonry("brown", [114, 73, 56], 9, 23, 1.3)


# Each texture covers one bay and one floor. Align repetitions to the edges.
def bay(key, color, style):
    paint(key, color)
    im = Image.new("RGB", (256, 256), color)
    draw = ImageDraw.Draw(im)
    if style == "brick":
        for j in range(32):
            draw.line((0, j * 8, 256, j * 8), fill=(143, 103, 87))
            for k in range(9):
                draw.line(
                    (k * 32 + (j % 2) * 16, j * 8, k * 32 + (j % 2) * 16, j * 8 + 8),
                    fill=(141, 97, 77),
                )
    if style == "wood":
        for j in range(16):
            draw.line((0, j * 16, 256, j * 16), fill=(108, 60, 37), width=2)
    a, c, w, h = {
        "brick": (88, 68, 80, 113),
        "ribbon": (0, 68, 256, 95),
        "glass": (3, 10, 250, 224),
        "wood": (17, 29, 222, 171),
        "stone": (55, 43, 146, 153),
        "house": (72, 49, 112, 148),
    }[style]
    draw.rectangle((a - 5, c - 6, a + w + 5, c + h + 7), fill=(47, 53, 55))
    draw.rectangle((a, c, a + w, c + h), fill=(79, 102, 115))
    draw.rectangle((a, c, a + w, c + 13), fill=(52, 68, 78))
    for k in range(1, 4 if w > 180 else 2):
        u = a + k * w // (4 if w > 180 else 2)
        draw.line((u, c, u, c + h), fill=(169, 174, 172), width=4)
    draw.line((a - 7, c + h + 4, a + w + 7, c + h + 4), fill=(172, 172, 162), width=6)
    f = np.asarray(im).astype(float)
    streak = np.maximum(b.noise(64, 3), 0)
    f *= (
        1
        + (0.043 * b.noise(256, 256) + 0.062 * b.noise(12, 9) - 0.13 * streak)[
            :, :, None
        ]
    )
    b.materials[key].baseColorTexture = Image.fromarray(
        np.clip(f, 0, 255).astype("uint8")
    )


for key, color, style in [
    ("PoliceBrick", (112, 70, 55), "brick"),
    ("Faculty", (211, 149, 58), "ribbon"),
    ("Pavilion", (177, 79, 34), "wood"),
    ("Atrium", (172, 169, 153), "glass"),
    ("Cladding", (188, 181, 164), "stone"),
    ("LightWall", (210, 205, 186), "house"),
    ("RustWall", (160, 88, 64), "house"),
    ("DarkWall", (108, 108, 102), "ribbon"),
    ("CampusWhite", (218, 216, 203), "ribbon"),
    ("BlueWall", (73, 88, 104), "stone"),
]:
    bay(key, color, style)


def surface(m, p, z, scale=3):
    for tri in sh.get_parts(sh.constrained_delaunay_triangles(p)):
        if tri.area > 1e-6:
            face(
                m,
                [
                    (x, y, z)
                    for x, y in list(sh.orient_polygons(tri).exterior.coords)[:3]
                ],
                scale,
            )


def edges(p):
    v = list(sh.orient_polygons(p).exterior.coords)
    for (x, y), (u, vv) in zip(v, v[1:]):
        length = hypot(u - x, vv - y)
        if length < 0.001:
            continue
        yield x, y, atan2(vv - y, u - x), length


def facade(p, z, h, m, levels=1, pitch=3, detail=None):
    for x, y, a, L in edges(p):

        def pt(u, d, t):
            return (x + cos(a) * u + sin(a) * d, y + sin(a) * u - cos(a) * d, t)

        def panel(mat, u, d, t, w, dep, height):
            box(mat, *pt(u, d, t), w, dep, height, yaw=a)

        count = max(1, round(L / pitch))
        face(m, [pt(0, 0, z), pt(L, 0, z), pt(L, 0, z + h), pt(0, 0, z + h)], 3)
        if m[0].isupper():
            b.parts[m][2][-4:] = [(0, 0), (count, 0), (count, levels), (0, levels)]
        if not detail or L < 2:
            continue
        if detail == "pier":
            panel("coal", L / 2, 0.32, 4.05, L, 0.72, 0.16)
            for j in range(count):
                u = (j + 0.5) * L / count
                panel("zinc", u, 0.14, 2, 0.09, 0.26, 4)
                if L > 20:
                    panel("office", u, 0.08, 2, L / count - 0.15, 0.17, 3.54)
                    panel("silver", u, 0.18, 3.04, L / count, 0.08, 0.096)
            if L > 20 and sin(a) < 0 and cos(a) > 0:
                for j in range(5):
                    u = (j + 0.5) * L / 5
                    panel("cafe", u, 0.23, 3.8, L / 5 - 0.16, 0.49, 0.38)
                    panel("coal", u, 0.71, 3.27, L / 5 - 0.19, 1.4, 0.098)
                    for t in [-1, 1]:
                        beam(
                            "zinc",
                            pt(u + t * 2.58, 0.2, 3.82),
                            pt(u + t * 2.58, 1.39, 3.26),
                            0.062,
                        )
                panel("glassblue", L / 2, 0.39, 6.12, L * 0.73, 0.85, 2.4)
                for j in range(12):
                    panel(
                        "zinc",
                        L * (0.135 + j * 0.73 / 11),
                        0.84,
                        6.13,
                        0.063,
                        0.12,
                        2.51,
                    )
                panel("light", L / 2, 0.44, 7.44, L * 0.75, 0.95, 0.18)
        if detail == "fins" and z < 1:
            for j in range(count):
                u = (j + 0.5) * L / count
                panel("light", u, 0.073, 1.92, L / count * 0.54, 0.19, 3.28)
        if detail == "fins":
            for j in range(count + 1):
                panel("oak", j * L / count, 0.25, z + h / 2, 0.34, 0.66, h)
            for j in range(levels + 1):
                panel("bronze", L / 2, 0.26, z + j * h / levels, L, 0.59, 0.19)
        if detail == "diamonds":
            for j in range(count):
                for k in range(levels):
                    u = j * L / count
                    w = L / count
                    v = z + k * h / levels
                    for s in [0, 1]:
                        beam(
                            "silver",
                            pt(u + s * w, 0.32, v),
                            pt(u + (1 - s) * w, 0.32, v + h / levels),
                            0.18,
                        )
        if detail == "balconies":
            for j in range(count):
                if j % 3 != 1:
                    continue
                for k in range(levels):
                    u = (j + 0.5) * L / count
                    v = z + 0.16 + k * h / levels
                    panel("cement", u, 0.71, v, 2.73, 1.52, 0.17)
                    panel("glassblue", u, 1.45, v + 0.58, 2.69, 0.071, 1.01)
                    panel("silver", u, 1.46, v + 1.09, 2.78, 0.086, 0.061)
                    for s in [-1, 1]:
                        panel("silver", u + s * 1.3, 0.73, v + 1.08, 0.052, 1.48, 0.06)
        if detail == "ribs":
            for j in range(count + 1):
                panel(
                    "roof" if j % 5 == 1 else "salt",
                    j * L / count,
                    0.12,
                    z + h / 2,
                    0.34,
                    0.45,
                    h,
                )
        if detail == "bands":
            for k in range(levels + 1):
                panel("cement", L / 2, 0.09, z + h * k / levels, L, 0.26, 0.184)


def cap(p, z):
    surface("tar", p, z)
    for x, y, a, L in edges(p):
        box(
            "zinc",
            x + cos(a) * L / 2,
            y + sin(a) * L / 2,
            z + 0.065,
            L,
            0.181,
            0.22,
            yaw=a,
        )
    if p.area > 340:
        v = p.representative_point()
        if p.contains(sh.box(v.x - 2, v.y - 1, v.x + 2, v.y + 1)):
            box("zinc", v.x, v.y, z + 0.51, 4, 2, 1.01)
            for j in range(6):
                box("iron", v.x, v.y - 1.025, z + 0.19 + 0.114 * j, 3.68, 0.083, 0.05)


def building(i):
    p = footprints[i]
    _, levels, _ = D["buildings"][str(i)]
    n = int(float(levels or (5 if p.area > 600 else 3 if p.area > 140 else 1)))
    facade(p, -0.04, 0.45, "ballast")
    if i in piers:
        facade(p, 0.41, 7.62, "Pavilion", 2, 3, "pier")
        cap(p, 8.03)
    elif i in atoll:
        facade(p, 0.41, 7.75, "Atrium", 2, 3, "bands")
        surface("coal", p, 8.16)
        n = 6 if i == MALL else 5
        facade(
            p,
            8.16,
            3.2 * (n - 2),
            "Cladding" if i != 310249113 else "DarkWall",
            n - 2,
            3.3,
            "balconies" if i == MALL else "bands",
        )
        cap(p, 8.16 + 3.2 * (n - 2))
    elif i == HIGH:
        facade(p, 0.41, 12.39, "Atrium", 3, 2.38, "fins")
        cap(p, 12.8)
        # Recessed upper floors along the lake elevation.
        q = sh.affinity.scale(sh.affinity.rotate(p, 19.5), 0.76, 0.81)
        q = sh.affinity.rotate(q, -19.5)
        facade(q, 12.8, 11.67, "Atrium", 3, 2.06, "fins")
        cap(q, 24.47)
    elif i == COURT:
        facade(p, 0.41, 22.2, "Atrium", 6, 3, "diamonds")
        cap(p, 22.61)
    elif i == SPIRA:
        facade(p, 0.41, 16.3, "Atrium", 4, 2.7, "ribs")
        cap(p, 16.71)
        q = sh.affinity.scale(p, 0.65, 0.78)
        facade(q, 16.71, 7.4, "light", 2, 3, "ribs")
        cap(q, 24.11)
    else:
        n = {POLICE: 4, 269011464: 3, 1239941013: 15, 840259047: 4, 310249114: 5}.get(
            i, n
        )
        m = {
            POLICE: "PoliceBrick",
            TECH: "Faculty",
            269011464: "RustWall",
            1239941013: "BlueWall",
            137540886: "CampusWhite",
            840259047: "DarkWall",
            269011472: "Atrium",
            99189275: "CampusWhite",
            269011467: "RustWall",
            28785933: "DarkWall",
        }.get(i, ["Cladding", "LightWall", "RustWall", "DarkWall"][i % 4])
        h = n * (3.92 if i in campus | courts else 3.28)
        facade(
            p,
            0.41,
            h,
            m,
            n,
            2.38 if i == POLICE else 3.3,
            "bands" if i in campus | courts else None,
        )
        cap(p, h + 0.41)


def patch(m, g, z):
    if not g.is_empty:
        surface(m, sh.set_precision(g, 0.02), z)


def streetscape():
    built = sh.union_all(list(footprints.values()))
    totals = {}
    for kind, x, y in D["points"]:
        point = sh.Point(x, y)
        if built.distance(point) < 1.02 or not earth.contains(point):
            continue
        totals[kind] = totals.get(kind, 0) + 1
        if kind == "tree":
            h = r(4.5, 9.3)
            post("soot", x, y, 0.03, h * 0.72, 0.16, 0.085, 6)
            for j in range(4):
                a = j * 2.39
                lump(
                    ["leaf", "grass", "coalpine", "leaf"][j],
                    x + 0.11 * h * cos(a),
                    y + 0.11 * h * sin(a),
                    h * (0.58 + j * 0.085),
                    h * 0.181,
                    h * 0.18,
                    h * 0.218,
                )
        elif kind == "bench":
            for j in range(5):
                box("oak", x, y - 0.22 + j * 0.11, 0.48, 1.96, 0.102, 0.056)
            for s in [-1, 1]:
                box("iron", x + s * 0.76, y, 0.27, 0.078, 0.49, 0.5)
        else:
            for j in range(6):
                for s in [-1, 1]:
                    post("zinc", x + j * 0.56, y + s * 0.36, 0, 0.92, 0.032)
                box("zinc", x + j * 0.56, y, 0.92, 0.067, 0.78, 0.067)
    print(totals)
    group("TreesAndBenches")
    for _, m, p in D["land"]:
        if m != "asphalt":
            continue
        lot = sh.Polygon(p).buffer(-0.6).difference(built)
        if lot.area < 40:
            continue
        x, y, a, L = max(edges(lot.minimum_rotated_rectangle), key=lambda edge: edge[3])
        for j in range(int(L / 2.57)):
            for k in range(0, int(L), 11):
                u = 1 + j * 2.57

                def pos(t):
                    return x + u * cos(a) - t * sin(a), y + u * sin(a) + t * cos(a)

                if lot.contains(sh.LineString([pos(k + 0.2), pos(k + 5)])):
                    beam(
                        "line",
                        (*pos(k + 0.2), 0.052),
                        (*pos(k + 5), 0.052),
                        0.103,
                        0.013,
                    )
    group("Bays")
    # Bring the short, level approaches of the existing bridge down to grade.
    a = atan2(-22.69, 266.76)
    for s in [-1, 1]:

        def at(u, d, z):
            return (
                221.45 + u * s * cos(a) - d * sin(a),
                -160.025 + u * s * sin(a) + d * cos(a),
                z,
            )

        beam("tar", at(151, 0, 4.35), at(174, 0, -0.074), 15.18, 0.37)
        for t in [-1, 1]:
            beam(
                "cement", at(151, 5.83 * t, 4.54), at(174, 5.83 * t, 0.056), 3.29, 0.34
            )
            beam("zinc", at(151, 7.36 * t, 5.61), at(174, 7.36 * t, 1.12), 0.111)
            for j in range(11):
                x, y, z = at(151 + 2.3 * j, 7.36 * t, 4.54 - 0.447 * j)
                post("iron", x, y, z, 1.08, 0.044)
            v = [at(151, 7.5 * t, 0), at(174, 7.5 * t, 0), at(151, 7.5 * t, 4.46)]
            face("cement", v if s * t == 1 else v[::-1])
    group("Approaches")


def terrain():
    surface("pavers", earth, 0, 3.8)
    surface("water", lake, -1.62, 10)
    group("ShoreAndLake")
    for x, y, a, L in edges(lake):
        if x <= -324 or y <= -393 and L > 75:
            continue
        box(
            "granite",
            x + cos(a) * L / 2,
            y + sin(a) * L / 2,
            -0.81,
            L + 0.04,
            0.3,
            1.66,
            yaw=a,
        )
        if x > 361 and -350 < y < 94 or x < 150 and y < -89:
            for j in range(int(L * 1.6)):
                u = j * 0.605
                k = r(0.59, 1.32)
                lump(
                    "stone" if j % 3 else "basalt",
                    x + u * cos(a) - 0.45 * sin(a),
                    y + u * sin(a) + 0.45 * cos(a),
                    -0.92,
                    k,
                    k,
                    k * 0.91,
                )
    group("Quay")
    for j, m in enumerate(["grass", "asphalt", "pavers", "deck"]):
        polygons = [sh.make_valid(sh.Polygon(p)) for _, mat, p in D["land"] if mat == m]
        g = sh.union_all(polygons)
        patch(m, g if m == "deck" else g.intersection(earth), 0.019 + j * 0.013)
    for i, m, p in D["land"]:
        if m == "deck":
            for x, y, a, L in edges(sh.Polygon(p)):
                box(
                    "wood",
                    x + cos(a) * L / 2,
                    y + sin(a) * L / 2,
                    -0.33,
                    L,
                    0.168,
                    0.77,
                    yaw=a,
                )
                for j in range(int(L / 3)):
                    post(
                        "iron",
                        x + cos(a) * (j + 0.5) * 3,
                        y + sin(a) * (j + 0.5) * 3,
                        -1.71,
                        1.72,
                        0.126,
                    )
    group("ParksAndPiers")
    roads = [[], [], []]
    for k, p in D["roads"]:
        if k in ["construction", "proposed", "platform", "elevator"]:
            continue
        level = (
            0
            if k in ["cycleway", "footway", "path", "pedestrian", "steps", "bridleway"]
            else 2 if k in ["primary", "secondary", "tertiary"] else 1
        )
        width = {
            "cycleway": 2.8,
            "footway": 1.72,
            "path": 2.1,
            "pedestrian": 4.7,
            "steps": 2.33,
            "service": 3.66,
            "primary": 9.2,
            "secondary": 7.9,
            "tertiary": 7.2,
        }.get(k, 5.6)
        roads[level].append(sh.LineString(p).buffer(width / 2, quad_segs=2))
    for j, parts in enumerate(roads):
        union = sh.union_all(parts).intersection(earth)
        patch(["cement", "asphalt", "tar"][j], union, 0.069 + j * 0.015)
        if j:
            patch(
                "salt",
                union.boundary.buffer(0.115, quad_segs=1).intersection(earth),
                0.074 + j * 0.015,
            )
    group("PathsAndStreets")
    streetscape()
    save("Mark")


def promenade():
    for i in sorted(piers):
        x, y, a, L = next(edges(footprints[i]))

        def at(u, d):
            return x + u * cos(a) + d * sin(a), y + u * sin(a) - d * cos(a)

        for j in range(7):
            u = 2.2 + 4.25 * j
            xx, yy = at(u, 2.38)
            post("iron", xx, yy, 0.066, 0.74, 0.075)
            post("oak", xx, yy, 0.79, 0.081, 0.58, n=12)
            for s in [-1, 1]:
                box("coal", *at(u + s * 0.84, 2.38), 0.358, 0.42, 0.49, 0.59, yaw=a)
                box("wood", *at(u + s * 1.04, 2.38), 0.72, 0.065, 0.51, 0.5, yaw=a)
            if j % 2 == 1:
                post("iron", xx, yy, 0.86, 1.66, 0.044)
                post("canopy", xx, yy, 2.49, 0.62, 1.98, 0.067, 8)
            box("iron", *at(u, 4.14), 0.59, 3.93, 0.068, 1.12, yaw=a)
            for k in range(17):
                box(
                    "zinc",
                    *at(u - 1.91 + k * 0.235, 4.14),
                    0.63,
                    0.036,
                    0.103,
                    1.18,
                    yaw=a
                )
            if j in [0, 6]:
                box("oak", *at(u, 4.43), 0.34, 2.09, 0.49, 0.56, yaw=a)
                for k in range(6):
                    lump("leaf", *at(u - 0.81 + k * 0.32, 4.43), 0.76, 0.29, 0.26, 0.38)
        for j in range(20):
            box("wood", *at(L / 2, 5 + j * 0.174), 0.112, L, 0.024, 0.024, yaw=a)
    for y in range(14, 86, 11):
        x = 374 + max(0, (y - 46) * 0.215)
        tree(x, y, 0.022, 6.42)
        for j in range(5):
            box("wood", x - 1.31 + j * 0.109, y, 0.524, 0.096, 3.56, 0.061)
        for dy in [-1, 1]:
            box("cement", x - 1.12, y + dy, 0.25, 0.55, 0.49, 0.51)
    for x, y in [(380, 22), (379, 32), (380, 42), (382, 54), (385, 61)]:
        post("coal", x, y, 0.04, 2.56, 0.059)
        post("canopy", x, y, 2.57, 0.58, 2, 0.07, 10)
        post("oak", x, y, 0.78, 0.08, 0.88)
    group("OutdoorDining")


def plaza():
    for x, y in [
        (161, -12),
        (169, 3),
        (146, 15),
        (179, -31),
        (170, -47),
        (152, -87),
        (142, -99),
    ]:
        # Do not place furniture inside footprints or in the lake.
        point = sh.Point(x, y)
        if not earth.contains(point) or any(
            t.distance(point) < 1.9 for t in footprints.values()
        ):
            continue
        tree(x, y, 0.02, 6.72)
        box("granite", x + 1.1, y, 0.34, 0.86, 4.59, 0.66)
        box("wood", x + 1.1, y, 0.7, 0.9, 4.61, 0.083)
    for j in range(3):
        x = 151 + j * 1.49
        y = -74 + j * 3
        box("cement", x, y, 0.22, 1.24, 2.89, 0.44, yaw=-0.48)
        for k in range(10):
            lump(
                "violet", x + r(-0.37, 0.37), y + r(-1.06, 1.06), 0.5, 0.34, 0.37, 0.31
            )
    # Enclosed link across the street.
    beam("silver", (101, -40, 11.73), (115, -59, 11.73), 3.12, 3.63)
    group("JusticePlaza")


def district(name, ids, extra=None):
    for i in sorted(ids):
        building(i)
        group("Way" + str(i))
    if extra:
        extra()
    save(name)


if __name__ == "__main__":
    terrain()
    district("Atollen", piers | atoll, promenade)
    district("Rattscentrum", courts, plaza)
    district("Campus", campus)
    district("Spira", {SPIRA})
    district("Kvarter", set(footprints) - piers - atoll - campus - courts - {SPIRA})
