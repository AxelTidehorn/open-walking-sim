"""Standard review viewpoints for a place, from its data file: prints one `name x z heading` per line (tests/review.sh renders them).
The same kinds of view in every place, so two places can be compared miss by miss (D-008). Local metres, heading 0 = north, 90 = east.
   python3 tools/review_views.py <area> [--audit views.jsonl]
A camera must stand outside every building footprint, CLEAR m from any wall, with a clear sightline (through no other footprint) to
its target (#65). The audit has one JSON line per view: target, the pose the old rule (14 m from building centres) would have picked
and why it was rejected, the pose chosen, its score and confidence (how many of three target points it sees), or result "none".
A building blocks a sightline only if it rises above the line from the eye to the top of the target where the line enters it, so a
church tower over a low house still counts as seen. Shortcut: heights are guessed from map levels, and terrain and trees are not
checked: a target behind a ridge or a wood is not caught; add WorldView heights if review sheets show one."""
import sys, json, math, collections

CELL = 25.0   # grid of building footprints
EYE = 1.65    # the walker's eye
STOREY = 3.0  # a building's height: STOREY per level (1 when the map says nothing) and ROOF
ROOF = 3.0
CLEAR = 2.5   # the eye at least this far from a wall
AHEAD = 20.0  # an along-the-street view must see this far before a wall
BOUND = 1200  # the place's own tile


def in_poly(p, poly):
    x, z, c = p[0], p[1], False
    for a, b in zip(poly, poly[1:]):
        if (a[1] > z) != (b[1] > z) and x < a[0] + (z - a[1]) * (b[0] - a[0]) / (b[1] - a[1]): c = not c
    return c


def seg_dist(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = 0.0 if dx == dz == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz)))
    return math.dist(p, (a[0] + t * dx, a[1] + t * dz))


def crosses(p, q, a, b):  # where along p-q (0..1) it crosses the wall a-b, or None
    o = lambda u, v, w: (v[0] - u[0]) * (w[1] - u[1]) - (v[1] - u[1]) * (w[0] - u[0])
    if not (o(p, q, a) * o(p, q, b) < 0 and o(a, b, p) * o(a, b, q) < 0): return None
    return o(a, b, p) / (o(a, b, p) - o(a, b, q))


class Footprints:  # "is the eye in or against a building" and "does a sightline pass through one", over a grid
    def __init__(self, b):
        self.polys = [(x[0], x[1], STOREY * max(x[2] if len(x) > 2 and isinstance(x[2], (int, float)) else 0, 1) + ROOF) for x in b if len(x[1]) > 3]
        self.grid = collections.defaultdict(list)
        for i, (_, p, _h) in enumerate(self.polys):
            for cx in range(math.floor(min(q[0] for q in p) / CELL), math.floor(max(q[0] for q in p) / CELL) + 1):
                for cz in range(math.floor(min(q[1] for q in p) / CELL), math.floor(max(q[1] for q in p) / CELL) + 1): self.grid[cx, cz].append(i)

    def _near(self, pts):
        ids = set()
        for p in pts:
            cx, cz = math.floor(p[0] / CELL), math.floor(p[1] / CELL)
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1): ids.update(self.grid.get((cx + dx, cz + dz), ()))
        return sorted(ids)

    def holding(self, p): return {i for i in self._near([p]) if in_poly(p, self.polys[i][1])}

    def eye(self, p):  # None if a camera can stand at p, else why not
        p = p[:2]
        for i in self._near([p]):
            k, poly, _h = self.polys[i]
            if in_poly(p, poly): return f"eye inside building {i} ({k})"
            d = min(seg_dist(p, a, b) for a, b in zip(poly, poly[1:]))
            if d < CLEAR: return f"eye {d:.2f} m from the wall of building {i} ({k})"
        return None

    def through(self, p, q, skip, top=None):  # the first building (not in skip) the sightline p-q passes through, or None;
        p = p[:2]  # with top (m above the ground at q) only one that rises above the line from the eye to q's top where it enters
        n = max(1, int(math.dist(p, q) / (CELL / 2)))
        for i in self._near([(p[0] + (q[0] - p[0]) * k / n, p[1] + (q[1] - p[1]) * k / n) for k in range(n + 1)]):
            if i in skip: continue
            _k, poly, h = self.polys[i]
            ts = [t for t in (crosses(p, q, a, b) for a, b in zip(poly, poly[1:])) if t is not None]
            if ts and (top is None or h > EYE + (top - EYE) * min(ts)): return i
        return None


def views(d):
    """[(name, x, z, heading)] and one audit record per view."""
    fp = Footprints(d["b"])
    ways = [r for r in d["r"] if r[0] in ("residential", "tertiary", "secondary", "primary", "trunk", "unclassified", "living_street", "service", "pedestrian")]
    samples = []  # (x, z, tangent heading, way) every ~5 m along every way
    for r in ways:
        p = r[1]
        for a, b in zip(p, p[1:]):
            n = max(1, int(math.dist(a, b) // 5))
            for k in range(n): samples.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n, math.atan2(b[0] - a[0], -(b[1] - a[1])), r))
    heading = lambda a, b: math.degrees(math.atan2(b[0] - a[0], -(b[1] - a[1]))) % 360
    centroid = lambda poly: (sum(q[0] for q in poly[:-1]) / (len(poly) - 1), sum(q[1] for q in poly[:-1]) / (len(poly) - 1))
    inside = lambda q: abs(q[0]) < BOUND and abs(q[1]) < BOUND
    rnd = lambda s: [round(s[0], 1), round(s[1], 1)]
    out, audit = [], []
    houses = [centroid(b[1]) for b in d["b"] if len(b[1]) > 3]
    old_ok = lambda s: all(math.dist(s[:2], h) > 14 for h in houses)  # the rule before #65: away from building centres only

    def sees(s, target, skip, top):  # how many of the target and two points 4 m to either side the eye sees
        dx, dz = target[0] - s[0], target[1] - s[1]
        L = math.hypot(dx, dz) or 1.0
        side = (-dz / L * 4, dx / L * 4)
        return sum(fp.through(s, t, skip, top) is None for t in (target, (target[0] + side[0], target[1] + side[1]), (target[0] - side[0], target[1] - side[1])))

    def why(s, target, skip, top):
        e = fp.eye(s)
        if e: return e
        i = fp.through(s, target, skip, top)
        return None if i is None else f"sightline through building {i} ({fp.polys[i][0]})"

    def look_at(name, kind, target, dist=30, top=.5, record=True, was=None, slack=None):  # stand on a way about `dist` m from the target, clear of buildings, and see its top
        skip = fp.holding(target)  # the target's own building: its facade may be the first thing hit
        was = was or target  # the target the old rule looked at
        cands = sorted((s for s in samples if inside(s) and abs(math.dist(s[:2], target) - dist) <= (slack or max(2 * dist, 30))),
                       key=lambda s: (round(abs(math.dist(s[:2], target) - dist), 3), round(s[0], 2), round(s[1], 2)))  # nearest the wanted distance, then by place
        old = next((s for s in sorted(samples, key=lambda s: abs(math.dist(s[:2], was) - dist)) if inside(s) and old_ok(s)), None)
        rec = {"name": name, "kind": kind, "target": rnd(target), "old": rnd(old) + [round(heading(old[:2], was))] if old else None,
               "old_reject": why(old, was, fp.holding(was), top) if old else None}
        if was != target: rec["old_target"] = rnd(was)
        if was == target and old and rec["old_reject"] is None: cands = [old] + cands  # a view the old rule got right stays exactly as it was
        for s in cands:
            if why(s, target, skip, top) is None:
                h = heading(s[:2], target)
                out.append((name, s[0], s[1], h))
                rec.update(pose=rnd(s) + [round(h)], score=round(abs(math.dist(s[:2], target) - dist), 1), confidence=round(sees(s, target, skip, top) / 3, 2),
                           result="same" if old and math.dist(old[:2], s[:2]) < .05 else "replaced")
                audit.append(rec)
                return True
        rec.update(pose=None, result="none")
        if record: audit.append(rec)
        return False

    def along(name, cands):  # stand on a way and look along it; cands in order of preference
        old = cands[0] if cands else None
        rec = {"name": name, "kind": "street", "old": rnd(old) + [round(math.degrees(old[2]) % 360)] if old else None}
        ahead = lambda s: (s[0] + math.sin(s[2]) * AHEAD, s[1] - math.cos(s[2]) * AHEAD)
        reason = lambda s: fp.eye(s) or (None if fp.through(s, ahead(s), set()) is None else f"wall within {AHEAD:.0f} m ahead")
        rec["old_reject"] = reason(old) if old else None
        for s in cands:
            if reason(s) is None:
                out.append((name, s[0], s[1], math.degrees(s[2]) % 360))
                rec.update(pose=rnd(s) + [round(math.degrees(s[2]) % 360)], result="same" if s is old else "replaced")
                audit.append(rec)
                return
        rec.update(pose=None, result="none")
        audit.append(rec)

    homes = [centroid(b[1]) for b in d["b"] if len(b[1]) > 3 and b[0] != "industrial"]  # the village, without its works
    cx, cz = (sum(h[0] for h in houses) / len(houses), sum(h[1] for h in houses) / len(houses)) if houses else (0, 0)
    core = sorted(houses, key=lambda h: math.dist(h, (cx, cz)))[:max(1, len(houses) // 4)]  # the densest quarter: the village itself
    mid = lambda pts: (sum(h[0] for h in pts) / len(pts), sum(h[1] for h in pts) / len(pts))
    m = mid(core) if core else (0, 0)
    # 1 the longest named road in the village, along it
    if ways:
        def reach(r): return sum(1 for s in samples if s[3] is r and math.dist(s[:2], m) < 250) if r[4] else 0  # named, longest within 250 m of the middle
        main = max(ways, key=reach)
        along("main_street", sorted((s for s in samples if s[3] is main), key=lambda s: math.dist(s[:2], m)))
    # 2 the junction of most ways nearest the middle
    deg = collections.Counter((round(q[0]), round(q[1])) for r in ways for q in (r[1][0], r[1][-1]))
    j = min((q for q, n in deg.items() if n >= 3), key=lambda q: math.dist(q, m), default=None)
    if j: look_at("junction", "junction", j, 15)
    # 3-4 churches and shops
    ch = [centroid(b[1]) for b in d["b"] if b[0] == "church" and len(b[1]) > 3]
    if ch: look_at("church", "building", min(ch, key=lambda c: math.dist(c, m)), 70, top=15)  # the tower
    shops = [p[2:4] for p in d["poi"]]
    if shops: look_at("shops", "shops", mid(sorted(shops, key=lambda s: math.dist(s, m))[:6]), 25, top=2.5)  # shop fronts
    # 5 the residential street with most houses beside it
    def beside(s): return sum(1 for h in core if abs(h[0] - s[0]) < 25 and abs(h[1] - s[1]) < 25)
    res = [s for s in samples if s[3][0] in ("residential", "living_street", "unclassified") and inside(s)]
    if res: along("houses", sorted(res[::3], key=beside, reverse=True))  # sorted is stable: ties keep the old order
    # 6 the water nearest the middle, from 14 m off; the next nearest water point if that one cannot be seen (still the same water view)
    wp = [q for w in d["river"] + d["stream"] for q in w if inside(q)] + [q for w in d["water"] for q in w[:-1] if inside(q)]
    near = sorted(wp, key=lambda q: math.dist(q, m))[:12]
    if near and not any(look_at("water", "water", w, 14, record=False, was=near[0], slack=None if w is near[0] else 20) for w in near):  # another point only from near it
        look_at("water", "water", near[0], 14)  # records the miss
    # 7 the edge of the village, looking out
    if core and homes:
        far = max(homes, key=lambda h: math.dist(h, m) if math.dist(h, (cx, cz)) < 900 else 0)
        look_at("edge", "building", far, 30, top=5)  # the house's eaves
    # 8 the railway, if any
    if d["rail"]: look_at("rail", "rail", d["rail"][0][len(d["rail"][0]) // 2], 20)
    return out, audit


if __name__ == "__main__":
    out, audit = views(json.load(open(f"data/{sys.argv[1]}.json")))
    for o in out: print(o[0], round(o[1], 1), round(o[2], 1), round(o[3]))
    if "--audit" in sys.argv:
        with open(sys.argv[sys.argv.index("--audit") + 1], "w") as f:
            for r in audit: f.write(json.dumps(r, ensure_ascii=False) + "\n")
