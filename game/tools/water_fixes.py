"""Where OpenStreetMap's waterways miss the water: corrections read by eye off Lantmäteriet's 1 m ground model (a relief map with the OSM lines on
it, 2026-12-22), in the metres of the place's first tile. build_world.py applies them to fresh OSM data, and with --water to the data as it is.

salka: at the hut the river splits round an island, a channel under each of Kungsleden's two bridges; OSM has one line, along the island, up to
30 m off above it. The stream from the east ends in a cove of the river, 60 m short of OSM's line. Both rivers are 8-12 m wide from there on
(waterway=stream in OSM).
"""
import math

NEAR = .3  # metres: OSM's nodes are found by place, so a node moved in OSM since then fails loudly
FIXES = {"salka": [
    # (the old way's kind, node to cut at, points that now end the part above, kind of the part below, points that now start it, node it goes on from)
    ("stream", (125.3, -270.9), [(60, -272), (14, -262)], "river",
     [(14, -262), (17, -228), (10, -195), (6, -166), (-7, -145), (-15, -122), (-18.5, -98), (-22, -78), (-28, -64)], (-36.5, -47.1)),
    ("stream", (88.8, 163.7), [], "river", [(88.8, 163.7), (78, 169.5)], (39.8, 173.4)),
    ("stream", (134.1, 200.9), [(120, 197), (106, 182), (97, 170), (88.8, 163.7)], None, [], None),
]}
NEW = {"salka": [
    ("river", [(6, -166), (13, -147), (18, -125), (18, -107), (12.7, -89), (0, -80), (-15, -75), (-28, -64)]),  # the east channel, 6 m east of the ground's at the bridge: OSM's bridge stands that far off
    ("water", [(92, 163), (101, 164), (106, 169), (103, 174), (107, 180), (113, 185), (120, 185), (120, 172), (125, 168), (129, 174), (131, 183), (131, 199), (128, 208),
               (118, 211), (108, 203), (99, 191), (95, 178), (91, 171), (92, 163)]),  # the cove
]}


def mend(area, ways, ox=0, oz=0):
    """[(kind, points)] of a tile whose centre is (ox, oz) -> the same with the corrections; ways cut off before a node keep as they are."""
    ways = [(k, [tuple(p) for p in pts]) for k, pts in ways]
    here = lambda pts: [(round(x - ox, 1), round(z - oz, 1)) for x, z in pts]
    def at(pts, q):
        q = here([q])[0]
        return next((i for i, p in enumerate(pts) if math.dist(p, q) < NEAR), None)
    for kind, cut, tail, below, head, on in FIXES.get(area, []):
        hit = next(((w, i) for w, (k, pts) in enumerate(ways) if k == kind and (i := at(pts, cut)) and (on is None or at(pts, on) is not None)), None)
        if not hit: raise SystemExit(f"water_fixes: {area}'s {kind} has no node at {cut} any more: check OSM, the correction may be obsolete")
        w, i = hit
        pts = ways[w][1]
        ways[w] = (kind, pts[:i + 1] + here(tail))
        if below: ways.append((below, here(head) + pts[at(pts, on):]))
    return ways + [(k, here(p)) for k, p in NEW.get(area, [])]


assert mend("moheda", [("river", [(0, 0), (1, 1)])]) == [("river", [(0, 0), (1, 1)])]
