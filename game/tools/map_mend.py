"""Mends what does not fit together between a place's houses and its roads, in data/<area>.json. No house is moved or reshaped. Run again it changes nothing.

- a building that lies inside another as low as itself (a part of it, drawn twice) goes
- a road's point that lies past the next one, so the road runs to and fro, goes
- a road that runs into a building ends at its wall: the generator cuts the roadway out of the house (generator.gd _clear_of_roads), and half the house with it
- a street that lies over a house's wall gives way, with all that runs beside it, so that the generator need not move the house (_off_road)
- a road that ends a few metres short of a street, with no wall between, is joined to it

Usage (from game/): python3 tools/map_mend.py vx02 [...]   (after road_join.py, road_nvdb.py and the like; needs shapely)
"""
import collections, json, math, sys
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import nearest_points
from shapely.strtree import STRtree

WIDTH = {"motorway": 8, "trunk": 8, "primary": 8, "secondary": 8, "tertiary": 7, "residential": 5.5, "unclassified": 5, "living_street": 4.5, "service": 3.5}
OPEN = ("roof", "carport", "bridge", "charging_station")  # one drives under these
ROOM = .3  # between a roadway and a wall, as the generator wants it
FULL, FAR = 6.0, 30.0  # a street gives way all the way this near the wall, and not at all so far from it
GAP = 6.0  # m between a road's end and the street it all but reaches
WORST = 1.0  # a house the generator moves less than this may as well be moved


def half(r): return (r[7] if len(r) > 7 and r[7] else WIDTH[r[0]]) / 2


def car(r): return r[0] in WIDTH and r[3] not in ("tunnel", "bridge") and len(r[1]) > 1


def parts(D):
    P = [Polygon(b[1]).buffer(0) for b in D["b"]]
    tree, gone = STRtree(P), set()
    for i, p in enumerate(P):
        for j in map(int, tree.query(p)):
            a, b = D["b"][i], D["b"][j]
            if i != j and j not in gone and p.area < P[j].area and p.intersection(P[j]).area > .95 * p.area and a[2] <= b[2] and b[0] not in OPEN: gone.add(i)
    D["b"] = [b for i, b in enumerate(D["b"]) if i not in gone]
    return len(gone)


def to_and_fro(D):
    used = collections.Counter(tuple(p) for r in D["r"] for p in r[1])
    n = 0
    for r in filter(car, D["r"]):
        i = 1
        while i < len(r[1]) - 1:
            a, b, c = r[1][i - 1:i + 2]
            u, v = (b[0] - a[0], b[1] - a[1]), (c[0] - b[0], c[1] - b[1])
            l = math.hypot(*u) * math.hypot(*v)
            if used[tuple(b)] == 1 and l and (u[0] * v[0] + u[1] * v[1]) / l < -.8 and min(math.hypot(*u), math.hypot(*v)) < 8:
                del r[1][i]
                n += 1
            else: i += 1
    return n


def at_walls(D):
    P = [Polygon(b[1]).buffer(0) for b in D["b"]]
    tree, out, n = STRtree(P), [], 0
    for r in D["r"]:
        line = LineString(r[1]) if car(r) and r[0] not in ("primary", "secondary", "tertiary") else None
        inside = [P[j] for j in tree.query(line, predicate="intersects") if D["b"][j][0] not in OPEN and (line.intersection(P[j].buffer(-2)).length > 1 or r[0] == "service" and line.intersection(P[j]).length > 4)] if line else []
        if not inside:
            out.append(r)
            continue
        n += 1
        for p in inside: line = line.difference(p.buffer(1, join_style="mitre"))
        for l in getattr(line, "geoms", [line]):
            if l.length > 6: out.append([r[0], [[round(x, 1), round(z, 1)] for x, z in l.coords]] + r[2:])
    D["r"] = [r for r in out if any(q != r[1][0] for q in r[1])]  # where two tunnels meet, one of no length was left
    return n + len(out) - len(D["r"])


def deep(r, p):  # how far the generator would have to move this house from this street
    d = LineString(r[1]).distance(p)
    return half(r) + ROOM - d


def give_way(D):
    P = [Polygon(b[1]).buffer(0) for b in D["b"]]
    tree, side = STRtree(P), D["height"]["half"]
    street = lambda r: car(r) and r[0] != "service"
    done = []
    for k, r in enumerate(D["r"]):
        if not car(r): continue
        for j in map(int, tree.query(LineString(r[1]), predicate="dwithin", distance=half(r))):
            line, p = LineString(r[1]), P[j]
            by = deep(r, p)
            if r[0] == "service" and (not line.intersects(p) or any(p.distance(Point(e)) < .5 for e in line.coords)): continue  # a yard's way runs right up to halls, and into them
            if by < WORST or D["b"][j][0] in OPEN or p.area < 1: continue
            # away from the house: square to the street where it comes nearest the house's middle
            on = nearest_points(line, p.centroid)[0]
            s = line.project(on)
            a, b = line.interpolate(max(s - 2, 0)), line.interpolate(min(s + 2, line.length))
            n = (b.y - a.y, a.x - b.x)
            l = math.hypot(*n) or 1
            if n[0] * (p.centroid.x - on.x) + n[1] * (p.centroid.y - on.y) > 0: l = -l
            if line.intersects(p): by += depth(line, p, (n[0] / l, n[1] / l))
            touch = line.intersection(p.buffer(half(r) + ROOM))
            if by > (3.5 if r[0] == "service" else 6) or touch.is_empty: continue
            def to(q):
                f = max(0.0, min(1.0, (FAR - touch.distance(Point(q))) / (FAR - FULL))) * max(0.0, min(1.0, (side - max(abs(q[0]), abs(q[1]))) / 40))
                f = f * f * (3 - 2 * f)
                return [round(q[i] + n[i] / l * by * f, 1) for i in (0, 1)] if f else q
            near = touch.buffer(FAR)
            ways = [e for e in D["r"] if e[3] not in ("tunnel", "bridge") and len(e[1]) > 1 and near.intersects(LineString(e[1]))]
            was = [e[1] for e in ways]
            held = {tuple(q) for e in D["r"] if e[3] in ("tunnel", "bridge") for q in e[1]}
            sore = lambda: {(id(e), int(h)): deep(e, P[h]) for e in ways if street(e) for h in tree.query(LineString(e[1]), predicate="dwithin", distance=half(e) + ROOM) if D["b"][h][0] not in OPEN}
            before = sore()
            for e in ways:
                fine = [e[1][0]]
                for a, b in zip(e[1], e[1][1:]):
                    m = math.ceil(math.dist(a, b) / 6) if near.intersects(LineString([a, b])) else 1
                    fine += [[a[i] + (b[i] - a[i]) * t / m for i in (0, 1)] for t in range(1, m)] + [b]
                keep = set(map(tuple, e[1]))
                new = [q if tuple(q) in held else to(q) for q in fine]
                e[1] = [q for q, f in zip(new, fine) if tuple(f) in keep or q != f]
            after = sore()
            if after.get((id(r), j), 0) > .4 or any(d > max(.35, before.get(h, 0) + .05) for h, d in after.items()):
                for e, q in zip(ways, was): e[1] = q
            else: done.append((k, r[0], r[4], j, round(by, 1)))
    return done


def loose_ends(D):
    P = [Polygon(b[1]).buffer(0) for b in D["b"]]
    walls, side, n = STRtree(P), D["height"]["half"], 0
    cars = list(filter(car, D["r"]))
    used = collections.Counter(tuple(p) for r in D["r"] for p in r[1])
    for r in cars:
        for e in (0, -1):
            q = tuple(r[1][e])
            if used[q] > 1 or max(map(abs, q)) > side - 20: continue
            o = min((o for o in cars if o is not r and "service" != (o[0] if r[0] == "service" else "")), key=lambda o: LineString(o[1]).distance(Point(q)), default=None)
            d = LineString(o[1]).distance(Point(q)) if o else 99
            if not .05 < d < GAP: continue
            line = LineString(o[1])
            s = line.project(Point(q))
            at = [round(c, 1) for c in line.interpolate(s).coords[0]]
            if at == list(q) or len(walls.query(LineString([q, at]), predicate="intersects")): continue
            i = next((i for i in range(1, len(o[1])) if LineString(o[1][:i + 1]).length >= s), len(o[1]) - 1)
            if at not in (o[1][i - 1], o[1][i]): o[1].insert(i, at)
            r[1].insert(0 if e == 0 else len(r[1]), at)
            n += 1
    return n


def depth(line, p, n):  # how far the line must go along n to clear the house
    lo, hi = 0.0, 12.0
    for _ in range(12):
        m = (lo + hi) / 2
        if Polygon([(x - n[0] * m, y - n[1] * m) for x, y in p.exterior.coords]).intersects(line): lo = m
        else: hi = m
    return hi


def mend(D): return parts(D), to_and_fro(D), at_walls(D), give_way(D), loose_ends(D)


def check():
    house = lambda x, z, w, d, kind="yes": [kind, [[x, z], [x + w, z], [x + w, z + d], [x, z + d], [x, z]], 0, "villa"]
    road = lambda cls, *p: [cls, [list(q) for q in p], "paved", "", "", 0, 0]
    D = {"height": {"half": 1000}, "b": [house(0, 0, 20, 20), house(2, 2, 9, 9), house(100, 1, 12, 10), house(300, -2, 9, 4, "roof")], "r": [
        road("service", (10, -40), (10, 60)), road("residential", (60, 0), (150, 0), (145, 0), (400, 0)), road("footway", (60, -4), (400, -4))]}
    D["r"].append(road("residential", (350, 4), (350, 90)))
    gone, turned, cut, moved, joined = mend(D)
    assert (gone, turned, cut, len(moved), joined) == (1, 1, 1, 1, 1), (gone, turned, cut, moved, joined)
    assert D["r"][-1][1][0] == [350, 0] and [350, 0] in D["r"][2][1], D["r"]
    assert [r[1] for r in D["r"][:2]] == [[[10, -40], [10, -1]], [[10, 21], [10, 60]]], D["r"][:2]
    assert deep(D["r"][2], Polygon(D["b"][1][1])) < .2 and D["r"][2][1][0] == [60, 0] and min(p[1] for p in D["r"][3][1]) < -5.5, D["r"]
    assert mend(D) == (0, 0, 0, [], 0)


if __name__ == "__main__":
    check()
    for name in sys.argv[1:]:
        D = json.load(open(f"data/{name}.json"))
        gone, turned, cut, moved, joined = mend(D)
        while len(moved) < 60 and (more := mend(D)[3]): moved += more  # a street that gave way can have come near the next house
        if gone or turned or cut or moved or joined: json.dump(D, open(f"data/{name}.json", "w"), separators=(",", ":"))
        print(f"{name}: {gone} houses inside another, {turned} points to and fro, {cut} roads stopped at a wall or of no length, {joined} ends joined, {len(moved)} gave way", *moved)
