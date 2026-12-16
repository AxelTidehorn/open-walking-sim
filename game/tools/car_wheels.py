"""Finish a Meshy bake: cut wheel wells and store one reusable wheel at the origin."""
import math
import struct
from pathlib import Path

import numpy as np

# Rear and front axle z, hub x, rolling radius, tyre width (metres), spoke count.
AXLES = {
    "coupe":    (-1.20, 1.35, .741, .344, .222, 5),
    "estate00": (-1.25, 1.44, .836, .355, .228, 6),
    "estate90": (-1.18, 1.35, .750, .327, .202, 8),
    "hatch00":  (-1.21, 1.24, .777, .337, .202, 5),
    "sedan240": (-1.10, 1.39, .765, .354, .208, 10),
    "sedan90":  (-1.13, 1.29, .720, .326, .202, 6),
    "suv00":    (-1.35, 1.47, .774, .391, .244, 5),
}


def split(poly, normal, offset):
    """Split a convex polygon at a plane, preserving winding on both sides."""
    outside, inside = [], []
    a = poly[-1]
    da = a @ normal - offset
    for b in poly:
        db = b @ normal - offset
        # A vertex on the plane must also close the outside polygon.
        if (da > 0) != (db > 0):
            cross = a + (b - a) * (da / (da - db))
            outside.append(cross)
            inside.append(cross)
        (outside if db > 0 else inside).append(b)
        a, da = b, db
    return outside, inside


def cut(tris, side, z, inner, radius, opening):
    # A polygonal arch with vertical sides down to the road. Keep whole triangles
    # outside the opening, splitting only those that actually cross the boundary.
    arc = np.linspace(0, math.pi, 15)
    planes = [([-side, 0, 0], -inner), ([0, 0, 1], z+opening), ([0, 0, -1], opening-z)]
    for a in (arc[:-1] + arc[1:]) / 2:
        y, u = math.sin(a), math.cos(a)
        planes.append(([0, y, u], radius*y + z*u + opening*math.cos(arc[1]/2)))
    return partition(tris, planes)[0]


def partition(tris, planes):
    """Split at the trim boundary so no whole triangle straddles two materials."""
    normals, limits = map(np.array, zip(*planes))
    keep = (tris @ normals.T > limits).all(axis=1).any(axis=1)
    left, inside = [], []
    for poly in tris[~keep]:
        for normal, limit in zip(normals, limits):
            out, poly = split(poly, normal, limit)
            left.extend([out[0], out[i-1], out[i]] for i in range(2, len(out)))
            if len(poly) < 3:
                break
        inside.extend([poly[0], poly[i-1], poly[i]] for i in range(2, len(poly)))
    outside = np.concatenate([tris[keep], np.asarray(left).reshape(-1, 3, 3)])
    return outside, np.asarray(inside).reshape(-1, 3, 3)


def recolour(parts, src, dst, planes):
    parts[src], patch = partition(parts[src], planes)
    parts[dst] = np.concatenate([parts[dst], patch])


def band(dst, a, b):
    for i in range(1, len(a)):
        dst.extend([[a[i-1], a[i], b[i]], [a[i-1], b[i], b[i-1]]])


def liner(dst, side, z, inner, outer, radius, opening):
    # Dark backing and return inside the cut edge. The open bottom clears the road.
    def arch(x):
        return [(side*x, radius + opening*math.sin(a), z + opening*math.cos(a))
                for a in np.linspace(0, math.pi, 15)]
    back = arch(inner)
    band(dst, back, arch(outer))
    dst.extend([back[0], back[i-1], back[i]] for i in range(2, len(back)))


def wheel(radius, width, spokes):
    tyre, alloy = [], []
    half = width / 2

    def point(x, r, a):
        return x, radius*r*math.cos(a), radius*r*math.sin(a)

    def ring(x, r):
        return [point(x, r, a) for a in np.linspace(0, math.tau, 21)]

    band(tyre, ring(-half*.8, 1), ring(half*.8, 1))
    for side in (-1, 1):
        x = half * side
        band(tyre, ring(x*.8, 1), ring(x, .92))
        band(tyre, ring(x, .92), ring(x, .64))
        band(alloy, ring(x, .64), ring(x*.96, .56))
        face = ring(x*.96, .56)
        tyre.extend([face[0], face[i-1], face[i]] for i in range(2, len(face)-1))
        cap = ring(x*1.08, .20)
        alloy.extend([cap[0], cap[i-1], cap[i]] for i in range(2, len(cap)-1))
        for i in range(spokes):
            a = math.tau*i/spokes
            spread = 1.1/spokes
            band(alloy, [point(x*1.04, .15, a+s*.29) for s in (-1, 1)],
                 [point(x, .59, a+s*spread) for s in (-1, 1)])
    return tyre, alloy


# Plate centres (height, signed depth), then door handles (half-width, height, Z positions).
# Place each fitting on the measured skin, including the recessed tailgate panels.
FITTINGS = {
    "coupe":    ((.433, 2.198), (.747, -2.093), (.824, .797, -.32)),
    "estate00": ((.577, 2.309), (.794, -2.224), (.976, .916, -.014, -.892)),
    "estate90": ((.504, 2.258), (.776, -2.195), (.857, .846, .065, -.837)),
    "hatch00":  ((.510, 2.009), (.815, -1.908), (.854, .888, -.294)),
    "sedan240": ((.506, 2.276), (.770, -2.239), (.869, .951, -.008, -.748)),
    "sedan90":  ((.466, 2.209), (.515, -2.209), (.825, .799, -.04, -.83)),
    "suv00":    ((.661, 2.309), (.887, -2.169), (.818, 1.02, .087, -.85)),
}


def trim(parts, model):
    front, rear, (x, y, *doors) = FITTINGS[model]
    black, plates = [], []
    for h, z in (front, rear):
        def frame(w, r, depth):
            return [(u, h+v, z+math.copysign(1, z)*depth)
                    for u, v in [(-w, -r), (w, -r), (w, r), (-w, r), (-w, -r)]]
        rim = frame(.258, .064, 0)
        face = frame(.244, .051, .003)
        band(black, frame(.258, .064, -.075), rim)
        band(black, rim, face)
        plates.extend([face[:3], [face[0], face[2], face[3]]])

    # Replace patchy bits of old handles with matched, chamfered pulls.
    a, b, c = parts[2].mean(1).T
    old = (abs(a) > x-.07) & (abs(b-y) < .053) & (np.min(abs(c[:, None]-doors), axis=1) < .124)
    parts[0] = np.concatenate([parts[0], parts[2][old]])
    for side in (-1, 1):
        for z in doors:
            def pull(inset, length, height):
                return [(side*(x-inset), y+v, z+u) for u, v in
                        [(-length, -height), (length, -height), (length, height),
                         (-length, height), (-length, -height)]]
            face = pull(0, .076, .015)
            band(black, pull(.047, .102, .028), face)
            black.extend([face[:3], [face[0], face[2], face[3]]])

    if model == "coupe":
        # Follow the shallow crown of the nose between the headlamps.
        def lip(h, w, depth):
            return [(w*t, h, 2.118 - .27*(h-.55) - abs(t)*.016 + depth)
                    for t in (-1, 0, 1)]
        lower, upper = lip(.556, .265, 0), lip(.676, .305, 0)
        band(black, lower, upper)
        bottom, top = lip(.556, .265, -.022), lip(.676, .305, -.022)
        band(black, lower, bottom)
        band(black, upper, top)
        for i in (0, 2):
            band(black, [lower[i], upper[i]], [bottom[i], top[i]])
    parts[2] = np.concatenate([parts[2][~old], black])
    parts[4] = np.asarray(plates)


def pillar(parts, z, width):
    # Split the side glass itself so the post follows its slope without z-fighting.
    glass, posts = [], []
    for tri in parts[1]:
        if abs(tri[:, 0].mean()) < .50:
            glass.append(tri)
            continue
        poly = tri
        for sign in (-1, 1):
            out, poly = split(poly, np.array([0, 0, sign]), z*sign+width/2)
            glass.extend([out[0], out[i-1], out[i]] for i in range(2, len(out)))
            if len(poly) < 3:
                break
        posts.extend([poly[0], poly[i-1], poly[i]] for i in range(2, len(poly)))
    parts[1] = np.asarray(glass)
    parts[2] = np.concatenate([parts[2], posts])


def estate_centre_posts(parts):
    # The original B-pillars contain both glass and trim, with a folded sliver
    # inside the right window. Replace the patch on each side as a single skin.
    def patch(tris):
        x, y, z = tris.transpose(2, 0, 1)
        return ((abs(x) > .70) & (y > 1) & (y < 1.54) & (z > -.60) & (z < 0)).all(axis=1)

    glass, trim = parts[1], parts[2]
    window, post = patch(glass), patch(trim)
    faces = np.concatenate([glass[window], trim[post]])
    if len(faces) != 10:  # a different source mesh needs its own boundary
        return
    parts[1] = glass[~window]
    parts[2] = trim[~post]
    posts = []
    for side in (-1, 1):
        vertices = np.unique(faces[faces[:, 0, 0]*side > 0].reshape(-1, 3), axis=0)
        # Keep the shared roof and sill vertices, dropping the interior fold.
        edge = vertices[vertices[:, 2] > -.40]
        lower = sorted(edge[edge[:, 1] < 1.25], key=lambda v: v[2])
        upper = sorted(edge[edge[:, 1] > 1.25], key=lambda v: v[2])
        if len(lower) != 3 or len(upper) != 3:
            raise ValueError("Unexpected estate00 pillar boundary")
        for row, x, y, z in [(lower, .914, 1.030, -.244), (upper, .778, 1.494, -.386)]:
            for i, old in enumerate(row):
                new = (side*x, y, z + .076*i)
                for tris in parts[:3]:
                    tris[(tris == old).all(axis=2)] = new
                row[i] = new
        # Keep the same outward winding as the surrounding glass.
        band(posts, lower[:: -side], upper[:: -side])
    parts[2] = np.concatenate([parts[2], posts])


# Height limits for the black bumper returns, from the end of the car to
# the wheel opening. Front and rear differ on the same body.
BUMPERS = {
    "coupe":    ((0, .195), (0, .343)),
    "estate00": ((.510, .648), (0, .651)),
    "estate90": ((0, .582), (0, .634)),
    "hatch00":  ((0, .583), (0, .631)),
    "sedan240": ((0, .632), (0, .646)),
    "sedan90":  ((0, .548), (0, .596)),
    "suv00":    ((0, .498), (0, .539)),
}


# Rear lamp sections (height, inner X, outer X). The coupe and estate90
# have a separate inboard lens on the boot lid across a narrow panel gap.
INNER_LIGHTS = {
    "coupe":    [(.658, .332, .458), (.748, .312, .458), (.769, .332, .458)],
    "estate90": [(.69, .321, .53), (.888, .321, .53)],
}

TAIL_LIGHTS = {
    "coupe":    [(.658, .47, .683), (.68, .47, .708), (.756, .47, .692),
                 (.837, .47, .624), (.851, .47, .575)],
    "estate90": [(.69, .546, .739), (.713, .546, .757), (.866, .546, .757),
                 (.888, .546, .741)],
}


# Existing corner vertices in the source meshes, from bumper to roof.
# At each level the first point belongs to the tailgate or rear window,
# the second to the quarter panel. The SUV has an extra point on the lid.
PILLAR_EDGES = {
    "estate00": [(.746, .705, -2.178), (.894, .705, -2.183),
                 (.748, 1.003, -2.161), (.882, 1.003, -2.154),
                 (.744, 1.057, -2.136), (.875, 1.06, -2.136),
                 (.664, 1.548, -1.995), (.741, 1.536, -1.995)],
    "suv00": [(.635, .821, -2.175), (.760, .816, -2.137),
              (.644, .991, -2.165), (.668, 1.109, -2.149), (.739, 1.109, -2.111),
              (.666, 1.185, -2.125), (.720, 1.173, -2.104),
              (.590, 1.431, -1.971), (.618, 1.428, -1.964),
              (.524, 1.575, -1.818), (.521, 1.588, -1.790)],
}

# Height, inner and outer X, rear depth. Use the same planes on both sides.
PILLAR_ROWS = {
    "estate00": [(.705, .746, .897, -2.181), (1.003, .746, .884, -2.154),
                 (1.06, .735, .875, -2.136), (1.537, .65, .744, -1.995)],
    "suv00": [(.819, .584, .767, -2.157), (.964, .584, .756, -2.143),
              (1.109, .598, .745, -2.129), (1.188, .613, .717, -2.114),
              (1.428, .517, .603, -1.94), (1.568, .461, .5365, -1.8385)],
}


def pillar_lights(parts, model):
    # Replace the corner itself. Move shared vertices in the surrounding
    # panels as well, so the lens stops exactly at the glass and wing seams.
    vertices = np.unique(parts[0].reshape(-1, 3), axis=0)
    rows = PILLAR_ROWS[model]
    lamps, seals = [], []
    for side in (-1, 1):
        source = np.array(PILLAR_EDGES[model])*[side, 1, 1]
        # The original left cluster is offset outwards by 19 mm.
        if model == "estate00" and side < 0:
            source[:6, 0] -= .019
        distance = np.linalg.norm(vertices[:, None]-source, axis=2)
        old = vertices[distance.argmin(axis=0)]
        if distance.min(axis=0).max() > .028 or len(np.unique(old, axis=0)) != len(old):
            raise ValueError(f"Unexpected {model} rear corner")
        new = [(side*x, y, z) for y, a, b, z in rows for x in (a, b)]
        if model == "suv00":
            del new[3]  # outer midpoint lies on the straight quarter-panel edge
        patch = np.zeros(parts[0].shape[:2], dtype=bool)
        for before, after in zip(old, new):
            patch |= (parts[0] == before).all(axis=2)
            for tris in parts[:4]:
                tris[(tris == before).all(axis=2)] = after
        remove = patch.all(axis=1)
        if remove.sum() != len(old)-2:
            raise ValueError(f"Unexpected {model} lamp topology")
        parts[0] = parts[0][~remove]

        # A narrow dark bevel sits between the sheet metal and the lens.
        previous = None
        for j, (y, a, b, z) in enumerate(rows):
            inset = .008 if j == 0 else -.008 if j == len(rows)-1 else 0
            edge = [(side*a, y, z), (side*(a+.008), y+inset, z+.005),
                    (side*(b-.008), y+inset, z+.005), (side*b, y, z)]
            if inset:
                rim = edge[::side if j == 0 else -side]
                seals.extend([rim[:3], [rim[0], rim[2], rim[3]]])
            if previous:
                for i, dst in enumerate((seals, lamps, seals)):
                    band(dst, previous[i:i+2][::-side], edge[i:i+2][::-side])
            previous = edge
    if model == "suv00":
        suv_tailgate(parts, rows)
    parts[2] = np.concatenate([parts[2], seals])
    parts[5] = np.array(lamps)


def suv_tailgate(parts, rows):
    # The glass and the two uprights share a straight rake. Level the
    # inner rows too, including the vertices shared with the roof and lid.
    for tris in parts[:2]:
        x, y, z = tris.transpose(2, 0, 1)
        for height, _, _, depth in rows[-3:]:
            row = (abs(x) < .41) & (abs(y-height) < .032) & (z < -1.82)
            y[row] = height
            z[row] = depth
    # Bring the old plate recess up to the plane of the tailgate.
    x, y, z = parts[0].transpose(2, 0, 1)
    panel = (abs(x) < .5) & (y > .69) & (y < 1.18) & (z < -2.1)
    heights, _, _, depths = zip(*rows)
    z[panel] = np.interp(y[panel], heights, depths)
    # Continue the hatch down to the bumper without raised corner wedges.
    ledge = (abs(x) < .8) & (y > .69) & (y < .815) & (z < -2.14)
    z[ledge] = -2.157
    y[ledge] = .695
    lip = (abs(y-.686) < .004) & (z < -2.24)
    z[lip] = -2.268
    corner = (ledge | lip) & (abs(abs(x)-.663) < .034)
    x[corner] = np.sign(x[corner])*.66
    # Dark handle above the plate.
    recolour(parts, 0, 2, [([0, 0, 1], -2.1), ([0, 1, 0], 1.028),
                           ([0, -1, 0], -.999), ([1, 0, 0], .186),
                           ([-1, 0, 0], .186)])
    # The lower glass seal follows the full width of the window.
    recolour(parts, 1, 2, [([0, 0, 1], -2.05), ([0, 1, 0], 1.207)])


def sedan_rear(parts):
    # The original plate recess and bumper lip share skewed triangles.
    # Level both edges of the bumper and replace the panel between them
    # and the boot lid, retaining the shared vertices on the wings.
    for i in (0, 2):
        x, y, z = parts[i].transpose(2, 0, 1)
        end = z < -2.1
        panel = end & (y > .63) & (y < .91)
        corners = panel & (abs(x) > .75)
        x[corners] = np.sign(x[corners])*.792
        y[panel & (y < .66)] = .646
        y[panel & (y > .88)] = .895
        z[panel] = -2.23
        bumper = end & (y < .63)
        z[bumper] = -2.297
        # Bring the side returns in line with the rear face.
        edge = (z < -1.8) & (abs(x) > .835) & (y < .63)
        x[edge] = np.sign(x[edge])*.87
        y[edge | bumper] = np.where(y[edge | bumper] > .55, .646, .434)
        apron = (abs(z+1.94) < .02) & (y < .4)
        outer = apron & (abs(x) > .7)
        x[outer] = np.sign(x[outer])*.823
        y[apron] = .376
        z[apron] = -2.245
        y[(z < -1.8) & (abs(x) > .8) & (abs(y-.637) < .01)] = .646
        parts[i] = parts[i][~panel.all(axis=1)]

    # Two rows of three lenses with a clear reverse lens in the top row.
    # Draw the dividers as part of the panel so no faces overlap.
    cells = {0: [], 2: [], 3: [], 5: []}

    def strip(material, left, right, low, high):
        band(cells[material], [(left, low, -2.23), (left, high, -2.23)],
             [(right, low, -2.23), (right, high, -2.23)])

    strip(0, -.792, .792, .646, .662)
    strip(2, -.792, .792, .662, .679)
    strip(2, -.792, .792, .866, .895)
    strip(0, -.324, .324, .679, .866)
    edges = [.324, .346, .478, .49, .622, .634, .774, .792]
    for side in (-1, 1):
        for j, (a, b) in enumerate(zip(edges, edges[1:])):
            left, right = sorted((side*a, side*b))
            if j % 2 == 0:
                strip(2, left, right, .679, .866)
            else:
                strip(5, left, right, .679, .767)
                strip(2, left, right, .767, .779)
                strip(3 if j == 3 else 5, left, right, .779, .866)
    for i, faces in cells.items():
        parts[i] = np.concatenate([parts[i], faces])


def split_lights(parts, model):
    for sections in (TAIL_LIGHTS[model], INNER_LIGHTS[model]):
        for side in (-1, 1):
            for (low, a, b), (high, c, d) in zip(sections, sections[1:]):
                left = (c-a)/(high-low)
                right = (d-b)/(high-low)
                planes = [([0, 0, 1], -1.90), ([0, 1, 0], high), ([0, -1, 0], -low),
                          ([-side, left, 0], left*low-a), ([side, -right, 0], b-right*low)]
                recolour(parts, 0, 5, planes)


def tail_lights(parts, model):
    # The baked lamp part mixes original body triangles with freestanding
    # lens covers. Restore only the connected skin before cutting flush lights.
    skin = set(map(tuple, np.vstack(parts[:4]).reshape(-1, 3)))
    lamps = parts[5]
    while len(lamps):
        joined = np.array([any(tuple(v) in skin for v in tri) for tri in lamps])
        if not joined.any():
            break
        parts[0] = np.concatenate([parts[0], lamps[joined]])
        skin.update(map(tuple, lamps[joined].reshape(-1, 3)))
        lamps = lamps[~joined]
    parts[5] = lamps[:0]
    x, y, z = parts[2].mean(1).T
    housing = (abs(x) > .39) & (z < -1.90) & (y > .67) & (y < 1.55)
    parts[0] = np.concatenate([parts[0], parts[2][housing]])
    parts[2] = parts[2][~housing]
    if model == "sedan240":
        sedan_rear(parts)
        return
    if model in PILLAR_ROWS:
        pillar_lights(parts, model)
    else:
        split_lights(parts, model)

    # Clear inserts use the existing silver trim material and stay unlit.
    if model == "estate00":
        recolour(parts, 5, 3, [([0, 1, 0], .775)])
        recolour(parts, 5, 3, [([0, -1, 0], -1.17), ([0, 1, 0], 1.26)])
    elif model == "suv00":
        for side in (-1, 1):
            recolour(parts, 5, 3, [([0, -1, 0], -.882), ([0, 1, 0], .978),
                                   ([-side, 0, 0], 0), ([side, 0, 0], .666)])
    elif model == "coupe":
        # High clear shoulder on the wing, lower reversing light on the lid.
        recolour(parts, 5, 3, [([0, -1, 0], -.785)])
        for side in (-1, 1):
            recolour(parts, 5, 3, [([0, -1, 0], -.723), ([-side, 0, 0], 0),
                                   ([side, 0, 0], .458)])
    elif model == "estate90":
        # Dark dividers across both halves, with a clear inboard lens.
        for h in (.757, .823):
            recolour(parts, 5, 2, [([0, -1, 0], .005-h), ([0, 1, 0], h+.005)])
        for side in (-1, 1):
            recolour(parts, 5, 3, [([0, -1, 0], -.762), ([0, 1, 0], .818),
                                   ([-side, 0, 0], -.338), ([side, 0, 0], .506)])


# Sill and moulding heights, then the door skin profile (height, half-width).
DOORS = {
    "coupe":    ((.275,), ((.57, .798), (.79, .796))),
    "estate00": ((.258, .58, .657), ((.58, .955), (.66, .955), (.93, .936))),
    "estate90": ((.235, .363, .533, .60), ((.53, .837), (.8, .835), (.86, .825))),
    "hatch00":  ((.534, .613), ((.53, .84), (.76, .843))),
    "sedan240": ((.595, .655), ((.59, .872), (.88, .872))),
    "sedan90":  ((.217, .329), ((.577, .818), (.726, .818))),
    "suv00":    ((.375, .52), ((.52, .811), (.81, .812), (1.05, .805))),
}


def straighten(parts, model):
    rear, front, track, radius, _, _ = AXLES[model]
    levels, profile = DOORS[model]
    heights, widths = zip(*profile)
    # Apply the same displacement on both sides of each material seam.
    for tris in parts[:4]:
        x, y, z = tris.transpose(2, 0, 1)
        door = (abs(x) > track-.02) & (z > rear+radius*.8) & (z < front-radius*.8)
        for h in levels:
            y[door & (abs(y-h) < .021)] = h
        target = np.sign(x)*np.interp(y, heights, widths)
        flat = door & (y >= heights[0]) & (y <= heights[-1]) & (abs(x-target) < .015)
        x[flat] = target[flat]
        # Lower the spikes where the posts meet the window headers.
        if model == "estate00":
            post = (abs(z+1.013) < .105) & (abs(abs(x)-.774) < .02) & (abs(y-1.496) < .04)
            x[post], y[post] = np.sign(x[post])*.774, 1.496
        elif model == "suv00":
            # Level the remnants of the old tyres with the rocker panel.
            y[(abs(x) > .58) & (abs(z+.9) < .04) & (y < .375)] = .375
            post = ((abs(z+.18) < .09) | (abs(z+.93) < .09)) & (abs(abs(x)-.55) < .018) & (abs(y-1.59) < .048)
            x[post], y[post] = np.sign(x[post])*.556, 1.587
            pane = np.sign(x)*(.746 - .435*(y-1.15))
            window = (z > -1.12) & (z < .35) & (y > 1.13) & (y < 1.6) & (abs(x-pane) < .03)
            x[window] = pane[window]


def bumpers(parts, model):
    rear, front, _, radius, _, _ = AXLES[model]
    for sign, axle, (bottom, top) in zip((1, -1), (front, rear), BUMPERS[model]):
        # Start inside the opening so the strip reaches the curved edge.
        recolour(parts, 0, 2, [([0, 0, -sign], -abs(axle)-radius*.7),
                               ([0, 1, 0], top), ([0, -1, 0], -bottom)])


def tidy(parts, model):
    # Local corrections to misclassified surfaces in the seven source bakes.
    def move(src, dst, mask):
        parts[dst] = np.concatenate([parts[dst], parts[src][mask]])
        parts[src] = parts[src][~mask]

    x, y, z = parts[2].mean(1).T
    if model in ("sedan90", "estate90", "coupe"):
        # The drawn rear lenses already cover the end face. Remove the dark
        # triangular leftovers where the old lamp texture wrapped onto paint.
        move(2, 0, (abs(x) > .40) & (z < -1.78) & (y > .665) & (y < .94))
        x, y, z = parts[2].mean(1).T
    if model == "estate00":  # roof rails
        move(2, 0, (abs(x) > .6) & (y > 1.54) & (z < -1.94))
        move(1, 2, parts[1][:, :, 1].min(axis=1) > 1.54)
        x, y, z = parts[1].mean(1).T
        move(1, 0, (abs(x) > .64) & (z < -2) & (y > 1.3))
    elif model == "suv00":  # blot in the rear window
        parts[2] = parts[2][~((z < -2) & (y > 1.28) & (abs(x) < .24))]
    elif model == "estate90":
        # Two bright patches on the lower valance belong to the bumper.
        x, y, z = parts[3].mean(1).T
        move(3, 2, (z < -1.9) & (y < .5))
        # Flatten the dimple left by the old badge above the number plate.
        body = parts[0]
        x, y, z = body.transpose(2, 0, 1)
        patch = (abs(x) < .14) & (y > .72) & (y < .97) & (z < -2.13)
        z[patch] = -2.17 + .13*(y[patch]-.80)
    elif model == "sedan90":  # fragmented strip on the rear doors
        move(2, 0, (abs(x) > .77) & (y > .54) & (y < .85) & (z > -1.32) & (z < 0))
    elif model == "coupe":  # mismatched vent and flecks by the windscreen
        # Match the narrow strip between the two side panes to the new post.
        x, y, z = parts[0].mean(1).T
        move(0, 2, (abs(x) > .56) & (y > .94) & (abs(z+.48) < .036))
        x, y, z = parts[2].mean(1).T
        vent = (abs(x) > .76) & (y > .62) & (y < .78) & (z > .65) & (z < 1)
        corner = (abs(x) > .71) & (z > 1.82) & (y > .51) & (y < .74)
        move(2, 0, vent | corner)
        x, y, z = parts[3].mean(1).T
        move(3, 0, ((z > .65) & (z < 1.07)) | ((abs(x) > .71) & (z > 1.82)))
    elif model == "sedan240":  # chrome triangles extending down the wings
        x, y, z = parts[3].mean(1).T
        move(3, 0, (abs(x) > .76) & (z > 1.85))
    elif model == "hatch00":  # replace the broken lenses with paired round lamps
        move(2, 0, (abs(x) > .79) & (y > .17) & (y < .45) & (abs(z) < .79))
        # Collapse the uneven double edge running along the bottom of the door.
        for surfaces in (parts[0], parts[2]):
            x, y, z = surfaces.transpose(2, 0, 1)
            seam = (abs(x) > .78) & (abs(y-.367) < .01) & (abs(z) < .78)
            x[seam] = np.sign(x[seam])*.815
            y[seam] = .367
        parts[2] = np.concatenate([parts[2], parts[6]])
        lenses = []
        for side in (-1, 1):
            for x in (.44, .635):
                face = [(side*(x+.088*math.cos(a)), .705+.088*math.sin(a), 1.905)
                        for a in np.linspace(0, math.tau, 13)]
                band(lenses, face, [(a, b, 1.847) for a, b, _ in face])
                lenses.extend([face[0], face[i-1], face[i]] for i in range(2, len(face)-1))
        parts[6] = np.array(lenses)


def finish(path):
    path = Path(path)
    if path.stem not in AXLES:
        return
    rear, front, track, radius, width, spokes = AXLES[path.stem]
    with path.open("rb") as f:
        parts = []
        for _ in range(7):
            count, = struct.unpack("<I", f.read(4))
            parts.append(np.fromfile(f, "<f4", count*3).reshape(-1, 3, 3))
        if f.read(1):
            raise ValueError("Expected a fresh seven-part bake")
    tidy(parts, path.stem)
    if path.stem == "estate00":
        estate_centre_posts(parts)
    if path.stem in TAIL_LIGHTS or path.stem in PILLAR_ROWS or path.stem == "sedan240":
        tail_lights(parts, path.stem)
    if path.stem in DOORS:
        straighten(parts, path.stem)
    if path.stem == "sedan90":
        pillar(parts, -.195, .085)
    if path.stem == "coupe":
        pillar(parts, -.48, .083)
    if path.stem in FITTINGS:
        trim(parts, path.stem)
    inner = track - width/2 - radius*.56  # clearance at full steering lock
    opening = radius + .056
    wells = []
    for z in (rear, front):
        for side in (-1, 1):
            for i in (0, 2, 3):
                parts[i] = cut(parts[i], side, z, inner, radius, opening)
            liner(wells, side, z, inner, track+width/2-.022, radius, opening)
    if path.stem in BUMPERS:
        bumpers(parts, path.stem)
    if path.stem == "sedan240":
        # Narrow bright strip across the top of the rear bumper.
        recolour(parts, 2, 3, [([0, 0, 1], -2.29), ([0, -1, 0], -.628),
                               ([0, 1, 0], .647)])
    parts[2] = np.concatenate([parts[2], wells])
    with path.open("wb") as f:
        for tris in [*parts, *wheel(radius, width, spokes)]:
            triangles = np.asarray(tris, dtype="<f4").reshape(-1, 3, 3)
            a, b, c = triangles.transpose(1, 0, 2)
            tris = triangles[np.linalg.norm(np.cross(b-a, c-a), axis=1) > 1e-8]
            f.write(struct.pack("<I", len(tris)*3))
            f.write(tris.tobytes())
        f.write(struct.pack("<4f", rear, front, track, radius))
