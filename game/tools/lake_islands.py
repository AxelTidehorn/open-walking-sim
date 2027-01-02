"""The islands in a square's lakes, into data/<area>.json as "islands": [ring, ...]. build_world.py reads only a lake's outer shore, so its islands lay under water with
their houses standing in the lake (Helgasjön by Växjö). The heights know them: in Lantmäteriet's model a lake is level, and what stands out of it, all round, is an island.

The sea's islands are the coast's own in OSM, which build_world.py has written: islands that are there already stay (Kalmar).

Usage (from game/): python3 tools/lake_islands.py vx07 [...]            (after building a square; needs numpy and scikit-image; run again it changes nothing)
"""
import json, sys
import numpy as np
from skimage.draw import polygon2mask
from skimage.measure import approximate_polygon, find_contours, label, points_in_poly

OVER = 4  # dm above the lake: reeds and waves in the model are less
LEAST = 8  # grid points, 5 m apart: 200 m2, or
SKERRY = 3  # where a house stands on it, and then LOW dm above the lake is enough (Spånen by Alvesta)
LOW = 1


def islands(ring, dm, x0, step, houses=()):
    """Rings of the islands in a lake, each [[x, z], ...] with the first point last too; dm: heights, rows along z; houses: a point in each"""
    inside = polygon2mask(dm.shape, (np.array(ring)[:, ::-1] - x0) / step)
    if inside.sum() < 50: return []
    over = np.where(inside, dm - np.median(dm[inside]), 0.0)
    inside, over = np.pad(inside, 1, mode="edge"), np.pad(over, 1)  # an island that goes on past the heights' edge ends there
    homes = {(round((z - x0) / step) + 1 + j, round((x - x0) / step) + 1 + i) for x, z in houses for i in (-1, 0, 1) for j in (-1, 0, 1)}
    near = ~inside  # a point by the shore belongs to the shore
    for ax in (0, 1):
        for by in (1, -1): near |= np.roll(~inside, by, ax)
    near[:4] = near[-4:] = near[:, :4] = near[:, -4:] = False  # the lakes too are cut there
    lands, low = (label(over > dm, connectivity=1) for dm in (OVER, LOW))
    out, done = [], np.zeros(over.shape, bool)
    for own in [lands == k for k in range(1, lands.max() + 1)] + [low == k for k in sorted({low[h] for h in homes if max(h) < len(low)} - {0})]:
        if (own & done).any() or own.sum() < (SKERRY if any(own[h] for h in homes if max(h) < len(own)) else LEAST) or (own & near).sum() * 40 > own.sum(): continue  # the shore itself; a whole headland that the lake's line leaves out stays
        done |= own
        reach = own.copy()  # the island and the point next to it, where the height falls to the lake's
        for ax in (0, 1):
            for by in (1, -1): reach |= np.roll(own, by, ax)
        line = max(find_contours(np.where(reach, over, 0.0), OVER / 2), key=lambda c: np.ptp(c[:, 0]) * np.ptp(c[:, 1]))
        line = approximate_polygon(line, .2)
        out.append([[round(float((q[1] - 1) * step + x0), 1), round(float((q[0] - 1) * step + x0), 1)] for q in line])
    return [r for r in out if len(r) > 3 and r[0] == r[-1]]


def main(name):
    D = json.load(open(f"data/{name}.json"))
    H = D["height"]
    dm = np.array(H["dm"], float).reshape(H["n"], H["n"])
    edge = -H["x0"]
    homes = [b[1][0] for b in D["b"] if max(map(abs, b[1][0])) < edge]
    had = lambda w: [r for r in D.get("islands", []) if points_in_poly([r[0]], [p[:2] for p in w])[0]]
    found = [r for w in D["water"] for r in had(w) or islands([p[:2] for p in w], dm, H["x0"], H["step"], homes)]
    print(name, len(found), "islands in", len(D["water"]), "lakes")
    if found == D.get("islands", []): return
    D["islands"] = found
    json.dump(D, open(f"data/{name}.json", "w"), separators=(",", ":"))


def check():
    dm = np.full((60, 60), 10.0)
    dm[:5] = dm[:, :5] = dm[-5:] = dm[:, -5:] = 40
    dm[20:26, 30:34] = 30  # an island
    dm[40:45, 30:34] = 30  # another
    dm[4:12, 40:43] = 30  # a headland
    got = islands([[20, 20], [275, 20], [275, 275], [20, 275], [20, 20]], dm, 0, 5)
    assert len(got) == 2 and got[0] != got[1] and min(p[0] for p in got[0]) < 150 < 165 < max(p[0] for p in got[0]), got
    dm[30:34, 15:19] = 13; dm[31, 16] = 16  # a skerry, too low to count but for a house on it
    assert [len(islands([[20, 20], [275, 20], [275, 275], [20, 275], [20, 20]], dm, 0, 5, h)) for h in ((), [(85, 160)])] == [2, 3]


if __name__ == "__main__":
    check()
    for a in sys.argv[1:]: main(a)
