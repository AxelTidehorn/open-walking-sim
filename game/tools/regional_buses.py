"""Rebuild the Somewhere exterior props with Blender 4.3.
blender -b -t 2 -P game/tools/regional_buses.py
"""

import itertools
from math import cos, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parents[1] / "assets/buses"
# Metres, Godot coordinates. +Z forward, -X kerb side. Axles listed front first.
FLEET = [
    ("jonkoping", 13.0, [3.65, -3.50], "500", "JÖNKÖPING", "ecebe2", "d72136"),
    ("kronoberg", 14.8, [4.52, -2.72, -4.31], "145", "VÄXJÖ", "00744e", "005036"),
    ("skane", 12.2, [3.32, -2.98], "130", "LUND", "ffc62c", "ed9d10"),
    # The coaches' boards are blank: traffic.gd writes each bus's line and destination on them (Board_* nodes).
    ("jonkoping_coach", 14.85, [4.54, -2.72, -4.31], "", "", "ecebe2", "d72136"),
    ("kronoberg_coach", 14.55, [4.43, -2.69, -4.25], "", "", "00744e", "005036"),
    ("coach", 14.55, [4.43, -2.69, -4.25], "", "", "e4e8e6", "4b5560"),  # no county's: for a county with no livery of its own
]
INK, RUBBER, SEAM = "10151e", "242732", "515961"
GLASS, SKY, SEAT = "293b4b", "42576a", "1a2734"
STEEL, LIGHT, WHITE = "9da6ac", "d8dedb", "fff9dd"
RED, AMBER, LED = "ee303d", "ff9927", "ffbf52"
W = 1.275


def blender(p):
    x, y, z = p
    return Vector((x, -z, y))


class Part:
    def __init__(self):
        self.vertices, self.faces, self.paint = [], [], []

    def face(self, color, points, outward):
        v = list(map(blender, points))
        if (v[1] - v[0]).cross(v[2] - v[0]).dot(blender(outward)) < 0:
            v.reverse()
        n = len(self.vertices)
        self.vertices.extend(v)
        self.faces.append(range(n, n + len(v)))
        self.paint.extend([color] * len(v))

    def box(self, color, center, size):
        for i in range(3):
            for sign in (-1, 1):
                normal = [0] * 3
                normal[i] = sign
                corners = []
                for a, b in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
                    p = list(center)
                    for j, k in enumerate([sign, a, b]):
                        axis = (i + j) % 3
                        p[axis] += size[axis] * k / 2
                    corners.append(p)
                self.face(color, corners, normal)

    def finish(self, name, location=(0, 0, 0)):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.materials.append(bpy.data.materials["BusPaint"])
        colors = mesh.color_attributes.new(name="Paint", type="BYTE_COLOR", domain="POINT")
        for entry, hex_code in zip(colors.data, self.paint):
            entry.color_srgb = tuple(v / 255 for v in bytes.fromhex(hex_code)) + (1,)
        obj = bpy.data.objects.new(name, mesh)
        obj.location = blender(location)
        bpy.context.collection.objects.link(obj)
        return obj


def rect(left, bottom, right, top):
    return [(left, bottom), (right, bottom), (right, top), (left, top)]


# Five columns by seven rows. Join consecutive lit pixels for each row.
FONT = {
    "0": [14, 17, 19, 21, 25, 17, 14],
    "1": [4, 12, 4, 4, 4, 4, 14],
    "3": [30, 1, 1, 14, 1, 1, 30],
    "4": [2, 6, 10, 18, 31, 2, 2],
    "5": [31, 16, 16, 30, 1, 1, 30],
    " ": [0] * 7,
    "A": [14, 17, 17, 31, 17, 17, 17],
    "Ä": [10, 0, 14, 17, 31, 17, 17],
    "B": [30, 17, 17, 30, 17, 17, 30],
    "D": [30, 17, 17, 17, 17, 17, 30],
    "E": [31, 16, 16, 30, 16, 16, 31],
    "G": [14, 17, 16, 23, 17, 17, 14],
    "I": [14, 4, 4, 4, 4, 4, 14],
    "J": [7, 2, 2, 2, 2, 18, 12],
    "K": [17, 18, 20, 24, 20, 18, 17],
    "L": [16, 16, 16, 16, 16, 16, 31],
    "N": [17, 25, 25, 21, 19, 19, 17],
    "O": [14, 17, 17, 17, 17, 17, 14],
    "Ö": [10, 0, 14, 17, 17, 17, 14],
    "P": [30, 17, 17, 30, 16, 16, 16],
    "R": [30, 17, 17, 30, 20, 18, 17],
    "S": [15, 16, 16, 14, 1, 1, 30],
    "T": [31, 4, 4, 4, 4, 4, 4],
    "U": [17, 17, 17, 17, 17, 17, 14],
    "V": [17, 17, 17, 17, 17, 10, 4],
    "X": [17, 17, 10, 4, 10, 17, 17],
    "Å": [4, 10, 4, 14, 17, 31, 17],
}


def lettering(draw, label, x, y, pitch, color=LED, width=1):
    dx = pitch * width
    x -= (len(label) * 6 - 1) * dx / 2
    for char in label:
        for i, row in enumerate(FONT[char]):
            start = None
            for j in range(6):
                if (row << j) & 16:
                    if start is None:
                        start = j
                elif start is not None:
                    draw(
                        color, rect(x + start * dx, y + (2.5 - i) * pitch, x + j * dx, y + (3.5 - i) * pitch)
                    )
                    start = None
        x += 6 * dx


def wheel():
    p = Part()

    # Revolved tyre, steel dish and raised cap. Both faces so the mesh can be shared.
    def ring(x, radius, i, count=20):
        angle = tau * i / count
        return (x, radius * cos(angle), radius * sin(angle))

    for sign in (-1, 1):
        x, r = 0, 0.51
        for color, depth, radius in [
            (RUBBER, 0.12, 0.51),
            ("333640", 0.158, 0.47),
            (RUBBER, 0.158, 0.346),
            (INK, 0.153, 0.326),
            (LIGHT, 0.17, 0.312),
            (STEEL, 0.17, 0.279),
            (SEAM, 0.136, 0.241),
            (STEEL, 0.136, 0.14),
            (LIGHT, 0.18, 0.113),
            (STEEL, 0.18, 0),
        ]:
            d = sign * depth
            for i in range(20):
                pts = [ring(x, r, i), ring(x, r, i + 1), ring(d, radius, i + 1)]
                if radius:
                    pts.append(ring(d, radius, i))
                angle = tau * (i + 0.5) / 20
                p.face(
                    color,
                    pts,
                    (sign * (r - radius), (depth - abs(x)) * cos(angle), (depth - abs(x)) * sin(angle)),
                )
            x, r = d, radius
        for i in range(8):
            _, y, z = ring(0, 0.204, i, 8)
            p.face(
                INK,
                [(x, y + b, z + c) for x, b, c in [ring(sign * 0.14, 0.037, j, 6) for j in range(6)]],
                (sign, 0, 0),
            )
    return p


def body(p, h, axles, paint, skirt, jlt, kron):
    # The lower shell follows each arch. The chassis sits inboard of the wheels.
    p.box(INK, (0, 0.81, 0), (1.72, 0.87, 2 * h - 0.32))
    for s in (-1, 1):

        def side(c, pts, s=s):
            p.face(c, [(s * W, y, z) for z, y in pts], (s, 0, 0))

        last = -h + 0.18
        for z in sorted(axles):
            for c, a, b in [(skirt, 0.29, 0.49), (paint, 0.49, 1.22)]:
                side(c, rect(last, a, z - 0.596, b))
            outer = [(z + 0.596 * cos(i * pi / 12), 0.51 + 0.596 * sin(i * pi / 12)) for i in range(13)]
            inner = [(z + 0.556 * cos(i * pi / 12), 0.51 + 0.556 * sin(i * pi / 12)) for i in range(13)]
            for (a, b), (c, d) in itertools.pairwise(outer):
                side(paint, [(a, b), (c, d), (c, 1.22), (a, 1.22)])
            for path in [outer, inner]:
                path.insert(0, (path[0][0], 0.29))
                path.append((path[-1][0], 0.29))
            for i in range(len(inner) - 1):
                side(SEAM if jlt else INK, [outer[i], outer[i + 1], inner[i + 1], inner[i]])
                a, b = inner[i : i + 2]
                p.face(
                    INK,
                    [(s * x, y, t) for x, (t, y) in [(W, a), (W, b), (0.85, b), (0.85, a)]],
                    (0, 0.51 - (a[1] + b[1]) / 2, z - (a[0] + b[0]) / 2),
                )
            last = z + 0.596
        for c, a, b in [(skirt, 0.29, 0.49), (paint, 0.49, 1.22)]:
            side(c, rect(last, a, h - 0.18, b))
        side(paint, rect(-h + 0.18, 1.22, h - 0.18, 1.39))
        side(INK, rect(-h + 0.18, 1.39, h - 0.18, 2.98))
        side(INK if jlt else paint, rect(-h + 0.18, 2.98, h - 0.18, 3.10))

    # Chamfered corners, flat windscreen and crowned roof.
    def rim(y, width, end):
        return [
            (sx * (width - a), y, sz * (end - b))
            for sx, sz in [(1, 1), (-1, 1), (-1, -1), (1, -1)]
            for a, b in ([(0, 0.18), (0.18, 0)] if sx == sz else [(0.18, 0), (0, 0.18)])
        ]

    prev = rim(0.29, W, h)
    p.face(INK, prev, (0, -1, 0))
    for y, width, end, c in [
        (0.49, W, h, skirt),
        (1.17, W, h, paint),
        (1.39, W, h, paint),
        (2.98, W, h, INK),
        (3.10, W, h, INK if jlt else paint),
        (3.19, W - 0.085, h - 0.085, paint),
        (3.23, W - 0.24, h - 0.19, LIGHT if jlt else paint),
    ]:
        cur = rim(y, width, end)
        for i in range(8):
            j = (i + 1) % 8
            if prev[i][0] == prev[j][0] and y <= 3.10:
                continue
            x, _, z = prev[i]
            p.face(INK if y == 1.39 and z > 0 else c, [prev[i], prev[j], cur[j], cur[i]], (x, 0, z))
        prev = cur
    p.face(LIGHT if jlt else paint, prev, (0, 1, 0))
    # Roof equipment, including the raised forward gas pod on the bogie.
    for z, length, rise in [(h - 3.5, 5.9, 0.45), (-3.2, 2.7, 0.15)] if kron else [(-1.9, 3.65, 0.24)]:
        a, b = z - length / 2, z + length / 2
        profile = [(a, 3.20), (a + 0.52, 3.23 + rise), (b - 0.58, 3.23 + rise), (b, 3.20)]
        for s in (-1, 1):
            p.face(paint, [(s * 0.99, y, t) for t, y in profile], (s, 0, 0))
        for u, v in itertools.pairwise(profile):
            p.face(
                paint if kron else LIGHT,
                [(x, y, t) for x, (t, y) in [(-0.99, u), (0.99, u), (0.99, v), (-0.99, v)]],
                (0, 1, 0),
            )
        if z < 0:
            for x in (-0.46, 0.46):
                p.box(SEAM, (x, 3.24 + rise, z), (0.68, 0.03, 1.22))
                for i in range(6):
                    p.box(INK, (x, 3.26 + rise, z - 0.5 + i * 0.20), (0.62, 0.015, 0.082))
    for z in (1.2, -h + 1.23):
        p.box(STEEL, (0, 3.25, z), (0.78, 0.06, 0.65))


def flank(p, s, h, axles, paint, skirt, jlt, kron, line):
    def draw(c, pts, d=0.005):
        p.face(c, [(s * (W + d), y, z) for z, y in pts], (s, 0, 0))

    def panel(c, a, b, u, v, d=0.005):
        draw(c, rect(a, b, u, v), d)

    # Reflections and the tops of pairs of seats are painted into the glazing.
    door = -0.22 if kron else -0.60
    spans = [(-h + 0.64, door - 0.74), (door + 0.74, h - 1.84)] if s < 0 else [(-h + 0.64, h - 1.84)]
    for left, right in spans:
        n = round((right - left) / 1.52)
        size = (right - left) / n
        for i in range(n):
            a, b = left + size * i + 0.025, left + size * (i + 1) - 0.025
            panel(GLASS, a, 1.58, b, 2.935)
            draw(SKY, [(a, 2.57), (b, 2.46), (b, 2.935), (a, 2.935)], 0.009)
            panel("607180", a, 2.85, b, 2.89, 0.012)
            for x in (a + 0.24, b - 0.36):
                draw(
                    SEAT,
                    [
                        (x - 0.13, 1.58),
                        (x - 0.19, 1.94),
                        (x - 0.14, 1.99),
                        (x + 0.09, 1.99),
                        (x + 0.14, 1.92),
                        (x + 0.17, 1.58),
                    ],
                    0.01,
                )
            panel(SEAT, a, 1.58, b, 1.71, 0.014)
    if s < 0:
        for mid, width, count in [(h - 1, 1.35, 1), (door, 1.46, 2)]:
            panel(INK, mid - width / 2, 0.27, mid + width / 2, 2.98, 0.016)
            for i in range(count):
                a = mid - width / 2 + i * width / count + 0.049
                b = a + width / count - 0.098
                panel(GLASS, a, 0.63, b, 2.71, 0.022)
                panel(SKY, a, 2.41, b, 2.71, 0.026)
                panel(SEAT, a, 0.63, b, 1.36, 0.026)
                panel(AMBER, a + 0.025, 0.44, b - 0.025, 0.48, 0.024)
                panel(STEEL, a + 0.04, 0.54, b - 0.04, 0.57, 0.024)
                panel("ddad53", a + 0.09, 0.81, a + 0.12, 2.28, 0.031)
                panel(INK, a, 1.34, b, 1.405, 0.033)
                panel("b7d5df", b - 0.19, 1.52, b - 0.05, 1.69, 0.035)
                panel(SEAM, a, 0.30, b, 0.327, 0.023)
        panel("156eb2", door + 0.76, 1.413, door + 0.94, 1.596, 0.023)
        panel(WHITE, door + 0.82, 1.45, door + 0.88, 1.55, 0.026)
    else:
        panel(GLASS, h - 1.78, 1.29, h - 0.25, 2.76)
        panel(SKY, h - 1.78, 2.41, h - 0.25, 2.76, 0.01)
        panel(INK, h - 1.24, 1.29, h - 1.19, 2.76, 0.015)

    # Engine slats and luggage hatches.
    for i in range(8):
        panel(SEAM if jlt else INK, -h + 0.32, 0.53 + i * 0.085, -h + 1.66, 0.57 + i * 0.085)
    for z in (-h + 1.79, axles[1] + 0.76, door - 0.78, door + 0.78, axles[0] - 0.75, h - 1.72):
        panel("969d9d" if jlt else skirt, z, 0.31, z + 0.017, 1.386, 0.009)
        panel(SEAM, z + 0.05, 1.235, z + 0.18, 1.27, 0.011)
    for z in (-h + 0.37, axles[1] + 0.97, axles[0] - 0.94, h - 1.87):
        panel(INK, z, 0.513, z + 0.165, 0.61, 0.018)
        panel(AMBER, z + 0.018, 0.53, z + 0.147, 0.59, 0.022)
    if kron:
        # Abstract fields and forest skyline, broken around doors and wheels.
        for start, end in [
            (-h + 1.86, axles[-1] - 0.65),
            (axles[1] + 0.65, door - 0.76),
            (door + 0.76, axles[0] - 0.65),
        ]:
            for i in range(int((end - start) / 0.155)):
                z = start + i * 0.155
                top = 0.56 + 0.08 * cos(z * 4) + 0.065 * (i % 4)
                panel(["129760", "0a8654", "43a745"][i % 3], z, 0.51, z + 0.145, top, 0.013)
                if i % 5 == 1:
                    draw("005940", [(z - 0.13, top), (z + 0.05, top + 0.33), (z + 0.22, top)], 0.017)
    if not jlt and not kron:
        for i in range(3):
            z = -h + 1.85 + i * 0.28
            draw("e35b2d", [(z, 0.51), (z + 0.18, 0.51), (z + 0.57, 1.38), (z + 0.39, 1.38)], 0.013)

    # Region marks and side route repeater.
    def mark(c, pts):
        draw(c, [(-s * x, y) for x, y in pts], 0.04)

    x = -s * (axles[0] + door) / 2
    if jlt:
        lettering(mark, "JLT", x, 0.975, 0.041, "ab1e37")
        mark(skirt, [(x + 0.45, 0.86), (x + 0.48, 1.12), (x + 0.62, 1.07), (x + 0.68, 0.98)])
    elif kron:
        lettering(mark, "KRONOBERG", x, 1.04, 0.023, WHITE)
        mark("8ec841", [(x - 0.98, 1.16), (x - 0.78, 1.15), (x - 0.67, 0.96), (x - 0.84, 0.93)])
    else:
        lettering(mark, "SKÅNE", x, 1, 0.031, INK)
    z = h - 2.36
    panel(INK, z - 0.42, 1.735, z + 0.42, 2.12, 0.025)
    lettering(mark, line, -s * z, 1.93, 0.038)

    # Mirror arm and housing.
    p.box(INK, (s * 1.41, 2.82, h - 0.33), (0.37, 0.064, 0.071))
    p.box(INK, (s * 1.566, 2.704, h - 0.17), (0.058, 0.276, 0.37))
    p.box(INK, (s * 1.566, 2.36, h - 0.018), (0.208, 0.56, 0.14))
    p.box(STEEL, (s * 1.566, 2.38, h - 0.095), (0.175, 0.46, 0.017))
    p.box(paint, (s * 1.566, 2.53, h + 0.054), (0.186, 0.14, 0.012))


def coach_flank(p, s, h, axles, paint, skirt, jlt, kron, line):
    """High luggage deck, flush single-leaf doors and a continuous band of tinted glass."""

    def draw(c, pts, d=0.005):
        p.face(c, [(s * (W + d), y, z) for z, y in pts], (s, 0, 0))

    def panel(c, a, b, u, v, d=0.005):
        draw(c, rect(a, b, u, v), d)

    def mark(c, pts):
        draw(c, [(-s * x, y) for x, y in pts], 0.04)

    # Rise behind the cab and sweep up into the solid rear pillar.
    front = h - 1.89
    rear = -h + 1.05
    panel(paint, -h + 0.18, 1.39, front, 1.83)
    draw(paint, [(front, 1.39), (front + 0.46, 1.39), (front, 1.83)])
    draw(paint, [(-h + 0.18, 1.83), (rear, 1.83), (rear - 0.57, 2.98), (-h + 0.18, 2.98)])
    if kron:
        panel("16a575", rear, 1.757, front, 1.812, 0.009)
    else:
        panel(skirt, rear, 1.775, front, 1.811, 0.009)
    # Panoramic windows with a narrow seal, blinds, curtains and paired headrests.
    n = 6
    for i in range(n):
        a = rear + i * (front - rear) / n + 0.026
        b = rear + (i + 1) * (front - rear) / n - 0.026
        rake = 0.48 if i == 0 else 0
        draw("223343", [(a, 1.91), (b, 1.91), (b, 2.917), (a - rake, 2.917)], 0.011)
        draw("3d5668", [(a - 0.64 * rake, 2.56), (b, 2.45), (b, 2.917), (a - rake, 2.917)], 0.014)
        panel("617282", a, 2.844, b, 2.89, 0.016)
        if i:
            draw(
                "53606c",
                [(a, 1.925), (a + 0.076, 1.925), (a + 0.046, 2.27), (a + 0.146, 2.84), (a, 2.84)],
                0.017,
            )
        for q in range(2):
            z = a + 0.39 + q * (b - a) * 0.49
            draw(
                INK,
                [(z - 0.15, 1.91), (z - 0.21, 2.18), (z - 0.175, 2.29), (z + 0.057, 2.29), (z + 0.122, 1.91)],
                0.02,
            )
            panel("576574", z - 0.174, 2.22, z + 0.044, 2.296, 0.023)
    # Driver's quarter-light and the entrance.
    draw(
        GLASS,
        [
            (front + 0.055, 1.848),
            (front + 0.515, 1.39),
            (h - 0.25, 1.39),
            (h - 0.25, 2.74),
            (front + 0.055, 2.74),
        ],
        0.013,
    )
    draw(SKY, [(front + 0.055, 2.40), (h - 0.25, 2.32), (h - 0.25, 2.74), (front + 0.055, 2.74)], 0.017)
    door = axles[1] + 1.33
    if s < 0:
        for mid, width in [(h - 1.33, 1.0), (door, 0.94)]:
            a, b = mid - width / 2, mid + width / 2
            panel(INK, a, 0.3, b, 2.79, 0.03)
            panel(paint, a + 0.038, 0.49, b - 0.038, 1.15, 0.034)
            panel(skirt, a + 0.038, 0.35, b - 0.038, 0.49, 0.034)
            panel(GLASS, a + 0.065, 1.208, b - 0.065, 2.704, 0.034)
            panel(SKY, a + 0.065, 2.395, b - 0.065, 2.704, 0.038)
            panel(SEAT, a + 0.065, 1.208, b - 0.065, 1.69, 0.038)
            panel(INK, a + 0.12, 0.69, b - 0.12, 1.086, 0.038)
            panel(SKY, a + 0.15, 0.72, b - 0.15, 1.055, 0.042)
            panel(STEEL, a + 0.04, 0.328, b - 0.04, 0.369, 0.042)
            panel(AMBER, a + 0.107, 1.33, a + 0.133, 2.27, 0.043)
            panel(WHITE, a + 0.18, 1.45, a + 0.31, 1.56, 0.043)
    else:
        panel(INK, h - 1.08, 1.392, h - 1.024, 2.78, 0.024)

    # Three recessed luggage lids between the axles.
    left = door + 0.55 if s < 0 else axles[1] + 0.67
    right = axles[0] - 0.67
    seam = "003e33" if kron else "92999d"
    for i in range(3):
        a = left + (right - left) * i / 3
        b = a + (right - left) / 3 - 0.012
        panel(seam, a, 0.513, b, 1.408, 0.011)
        panel(paint, a + 0.016, 0.543, b - 0.016, 1.387, 0.013)
        x = (a + b) / 2
        panel(INK, x - 0.11, 1.247, x + 0.11, 1.321, 0.021)
        panel(STEEL, x - 0.081, 1.278, x + 0.081, 1.298, 0.025)
        panel("08865c" if kron else LIGHT, a + 0.02, 0.556, b - 0.02, 0.597, 0.016)
        if kron:
            for j in range(10):
                z = a + 0.04 + (b - a - 0.12) * j / 10
                top = 0.68 + 0.089 * cos(z * 4) + 0.065 * (j % 3)
                panel(["13945e", "0d8555", "50a845"][j % 3], z, 0.60, z + 0.117, top, 0.017)
                if j % 4 == 1:
                    draw("005940", [(z - 0.098, top), (z + 0.052, top + 0.268), (z + 0.188, top)], 0.018)
    for i in range(10):
        panel(seam, -h + 0.365, 0.59 + i * 0.087, -h + 1.79, 0.638 + i * 0.087)
    for z in (-h + 0.32, left + 0.05, right - 0.25, h - 1.83):
        panel(INK, z, 0.551, z + 0.16, 0.63, 0.026)
        panel(AMBER, z + 0.018, 0.568, z + 0.142, 0.612, 0.029)
    x = -s * (left + right) / 2
    if jlt:
        lettering(mark, "JLT", x, 1.036, 0.042, "aa142b")
        mark(skirt, [(x + 0.45, 0.897), (x + 0.48, 1.172), (x + 0.62, 1.13), (x + 0.68, 1.046)])
        draw(skirt, [(-h + 0.18, 0.49), (-h + 1.83, 0.49), (-h + 0.18, 0.592)], 0.019)
    elif kron:
        lettering(mark, "KRONOBERG", x, 1.096, 0.021, WHITE)
        mark("90c941", [(x - 0.93, 1.18), (x - 0.76, 1.18), (x - 0.65, 1.015), (x - 0.81, 0.99)])
    z = front - 0.56
    panel(INK, z - 0.42, 1.931, z + 0.42, 2.27, 0.028)
    lettering(mark, line, -s * z, 2.106, 0.033)
    # Long coach mirrors mounted above the swept screen.
    p.box(INK, (s * 1.41, 2.84, h - 0.39), (0.37, 0.074, 0.085))
    p.box(INK, (s * 1.553, 2.829, h + 0.015), (0.105, 0.103, 0.827))
    p.box(INK, (s * 1.553, 2.51, h + 0.36), (0.212, 0.601, 0.159))
    p.box(STEEL, (s * 1.553, 2.51, h + 0.273), (0.17, 0.518, 0.019))
    p.box(paint, (s * 1.553, 2.557, h + 0.445), (0.195, 0.482, 0.025))


def ends(p, h, paint, skirt, jlt, kron, line, city, coach):
    def front(c, pts, d=0.009):
        p.face(c, [(x, y, h + d) for x, y in pts], (0, 0, 1))

    def back(c, pts, d=0.009):
        p.face(c, [(-x, y, -h - d) for x, y in pts], (0, 0, -1))

    front(GLASS, [(-1.07, 1.32), (-0.84, 1.225), (0.84, 1.225), (1.07, 1.32), (1.07, 2.58), (-1.07, 2.58)])
    front(SKY, [(-1.07, 2.12), (0.25, 2.28), (1.07, 2.11), (1.07, 2.58), (-1.07, 2.58)], 0.013)
    front("566a79", [(-0.99, 1.36), (-0.73, 1.32), (-0.2, 2.58), (-0.43, 2.58)], 0.017)
    front(
        SEAT, [(-1.07, 1.32), (-0.84, 1.225), (0.84, 1.225), (1.07, 1.32), (1.07, 1.53), (-1.07, 1.44)], 0.021
    )
    front(INK, rect(-1.098, 2.58, 1.098, 2.998), 0.015)
    lettering(lambda c, pts: front(c, pts, 0.024), line, -0.764, 2.79, 0.037)
    lettering(lambda c, pts: front(c, pts, 0.024), city, 0.329, 2.79, min(0.033, 1.345 / (6 * len(city) - 1)))
    for x in (-0.99, 0.99):
        front(AMBER, rect(x - 0.05, 3.012, x + 0.05, 3.062))
    for x in (-0.93, 0.025):
        front(INK, [(x, 1.24), (x + 0.035, 1.24), (x + 0.58, 1.54), (x + 0.55, 1.56)], 0.027)
        front(INK, [(x + 0.13, 1.56), (x + 0.88, 1.45), (x + 0.88, 1.49), (x + 0.13, 1.60)], 0.031)

    if jlt:
        front(
            paint, [(-1.095, 1.16), (1.095, 1.16), (1.095, 1.32), (0.73, 1.18), (-0.73, 1.18), (-1.095, 1.32)]
        )
        front(INK, [(-0.61, 0.50), (0.61, 0.50), (0.47, 0.597), (-0.47, 0.597)])
        lettering(front, "JLT", 0, 1.03, 0.024, "b72539")
        front(STEEL, [(-0.41, 1.02), (0.04, 0.77), (0.35, 0.91), (0.04, 0.72)])
    elif kron:
        if coach:
            front(
                INK,
                [(-0.55, 0.54), (0.55, 0.54), (0.603, 0.702), (0.28, 0.65), (-0.28, 0.65), (-0.603, 0.702)],
            )
        else:
            front(
                INK, [(-0.7, 0.54), (0.7, 0.54), (0.79, 0.736), (0.28, 0.65), (-0.28, 0.65), (-0.79, 0.736)]
            )
        lettering(front, "KRONOBERG", 0, 1.019, 0.021, WHITE)
        front(LIGHT, [(-0.81, 0.85), (0.0, 0.71), (0.81, 0.85), (0, 0.755)], 0.013)
    else:
        front(INK, rect(-1.09, 0.61, 1.09, 0.96))
        front(STEEL, rect(-0.61, 0.75, 0.61, 0.799), 0.017)
        if not coach:
            lettering(front, "SKÅNE", 0, 1.07, 0.021, INK)
    for s in (-1, 1):

        def lamp(c, pts, d, s=s):
            if coach:
                lift = 0.055 if jlt else 0.028
                pts = [(x, y + lift * (x - 0.68) / 0.40) for x, y in pts]
            front(c, [(s * x, y) for x, y in pts], d)

        if coach:
            # Swept housing, upper running light and an amber corner lens.
            lamp(
                INK,
                [
                    (0.66, 0.815),
                    (1.052, 0.815),
                    (1.087, 0.78),
                    (1.087, 0.608),
                    (1.055, 0.576),
                    (0.735, 0.576),
                    (0.66, 0.66),
                ],
                0.018,
            )
            lamp(
                "d4eef4",
                [(0.684, 0.792), (1.044, 0.792), (1.061, 0.775), (1.061, 0.757), (0.722, 0.757)],
                0.025,
            )
            lamp(
                AMBER, [(1.018, 0.736), (1.061, 0.736), (1.061, 0.631), (1.037, 0.607), (1.018, 0.607)], 0.026
            )

            # Faceted inboard reflector and round outboard projector.
            lamp(
                STEEL, [(0.704, 0.733), (0.838, 0.733), (0.838, 0.605), (0.761, 0.605), (0.704, 0.665)], 0.023
            )
            lamp(WHITE, [(0.714, 0.709), (0.82, 0.709), (0.82, 0.63), (0.768, 0.63), (0.714, 0.677)], 0.027)
            for radius, color, depth in [(0.074, STEEL, 0.022), (0.059, GLASS, 0.026), (0.043, WHITE, 0.031)]:
                lamp(
                    color,
                    [(0.926 + radius * cos(i * pi / 6), 0.673 + radius * sin(i * pi / 6)) for i in range(12)],
                    depth,
                )
            continue
        if jlt:
            lamp(
                INK,
                [
                    (0.72, 0.56),
                    (0.78, 0.76),
                    (1.083, 1.23),
                    (1.083, 1.08),
                    (0.926, 0.77),
                    (1.09, 0.823),
                    (1.03, 0.63),
                ],
                0.018,
            )
        else:
            lamp(INK, [(0.669, 0.62), (0.716, 0.83), (1.087, 0.964), (1.087, 0.635)], 0.018)
        lamp(WHITE, [(0.80, 0.65), (0.84, 0.72), (1.035, 0.779), (1.001, 0.686)], 0.026)
        lamp(AMBER, rect(0.99, 0.597, 1.048, 0.637), 0.027)
        lamp(SEAM, rect(0.82, 0.379, 0.997, 0.448), 0.014)

    back(GLASS, rect(-1.024, 1.54, 1.024, 2.86))
    back(SKY, rect(-1.024, 2.27, 1.024, 2.86), 0.015)
    back(INK, rect(-0.385, 2.43, 0.385, 2.862), 0.02)
    lettering(lambda c, pts: back(c, pts, 0.029), line, 0, 2.642, 0.039)
    back(RED, rect(-0.38, 2.925, 0.38, 2.977))
    for i in range(5):
        back(SEAM if jlt else INK, rect(-0.787, 1.017 + i * 0.07, 0.787, 1.051 + i * 0.07))
    for s in (-1, 1):
        x = s * 0.992
        back(INK, rect(x - 0.098, 0.51, x + 0.098, 1.51), 0.019)
        for c, y, t in [(RED, 0.56, 0.86), (LIGHT, 0.89, 0.97), (AMBER, 1, 1.11), (RED, 1.14, 1.46)]:
            back(c, rect(x - 0.067, y, x + 0.067, t), 0.026)
        back(RED, rect(x - 0.08, 3.015, x + 0.08, 3.079))
    for end, y in [(front, 0.48), (back, 0.742)]:
        end(INK, rect(-0.282, y - 0.075, 0.282, y + 0.075), 0.035)
        end(LIGHT, rect(-0.26, y - 0.057, 0.26, y + 0.057), 0.04)
        end("3251a5", rect(-0.26, y - 0.057, -0.21, y + 0.057), 0.044)


def build(name, length, axles, line, city, paint, skirt):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = bpy.data.materials.new("BusPaint")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.73
    vertex = nodes.new("ShaderNodeVertexColor")
    vertex.layer_name = "Paint"
    material.node_tree.links.new(vertex.outputs["Color"], shader.inputs["Base Color"])
    h = length / 2
    jlt, kron = name.startswith("jonkoping"), name.startswith("kronoberg")
    coach = name.endswith("coach")
    p = Part()
    body(p, h, axles, paint, skirt, jlt, kron and not coach)
    for s in (-1, 1):
        if coach:
            coach_flank(p, s, h, axles, paint, skirt, jlt, kron, line)
        else:
            flank(p, s, h, axles, paint, skirt, jlt, kron, line)
    ends(p, h, paint, skirt, jlt, kron, line, city, coach)
    if coach:
        # Lift the roof and rake the cab and windscreen together above the bumper.
        # Blender -Y is the vehicle's forward axis, Z is height.
        def rake(v):
            rise = max(0, v.z - 1.17)
            # Only rake the nose and quarter-light ahead of the vertical door jamb.
            if -v.y > h - 0.65:
                v.y += rise * (0.265 if jlt else 0.205)
            v.z += rise * (0.155 if jlt else 0.135)
            return v

        for v in p.vertices:
            rake(v)
        # Where traffic.gd writes the line: the board's centre, facing out (+Z), up the board (+Y).
        for board, centre, out in [
            ("Board_F", (0, 2.789, h + 0.03), (0, 0, 1)),
            ("Board_B", (0, 2.646, -h - 0.04), (0, 0, -1)),
            ("Board_L", (W + 0.04, 2.1, h - 2.45), (1, 0, 0)),
            ("Board_R", (-W - 0.04, 2.1, h - 2.45), (-1, 0, 0)),
        ]:
            c = rake(blender(centre))
            up = (rake(blender((centre[0], centre[1] + 0.1, centre[2]))) - c).normalized()
            x = up.cross(blender(out)).normalized()
            # Columns x, -out, up: the glTF exporter turns an empty's Z up into Godot's Y up.
            m = Matrix((x, -x.cross(up), up)).transposed().to_4x4()
            m.translation = c
            marker = bpy.data.objects.new(board, None)
            marker.matrix_world = m
            bpy.context.collection.objects.link(marker)
    p.finish("Body")
    tyre = wheel().finish("Wheel")
    for i, z in enumerate(axles):
        for s, side in [(-1, "R"), (1, "L")]:
            obj = tyre.copy()
            obj.name = f"Wheel_{i + 1}_{side}"
            obj.location = blender((1.066 * s, 0.51, z))
            bpy.context.collection.objects.link(obj)
    bpy.data.objects.remove(tyre, do_unlink=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")), export_vertex_color="MATERIAL", export_animations=False
    )


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    for spec in FLEET:
        build(*spec)
