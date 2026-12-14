"""Review viewpoints (#65) on small made-up places: a long narrow hall in front of the target, the target's own walls, a camera that
would stand inside a hall, a low house in front of a tower, a shore half behind a house, and a target walled in on every side. Run: python3 game/tests/test_review_views.py"""
import importlib.util, os, sys

spec = importlib.util.spec_from_file_location("rv", os.path.join(os.path.dirname(__file__), "..", "tools", "review_views.py"))
rv = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rv)
fail = 0


def check(ok, what):
    global fail
    if not ok: print("FAIL", what); fail += 1


def box(kind, x0, z0, x1, z1, levels=1): return [kind, [[x0, z0], [x1, z0], [x1, z1], [x0, z1], [x0, z0]], levels]
def road(z, x0=-300, x1=300, kind="residential", name=""): return [kind, [[x0, z], [x1, z]], "paved", "", name]
def place(b, r, water=()): return {"b": b, "r": r, "poi": [], "river": [], "stream": [], "water": list(water), "rail": []}
def view(out, audit, name): return next((o for o in out if o[0] == name), None), next((a for a in audit if a["name"] == name), None)


# 1 a long narrow four-storey block between the near street and the church: its centre is 32 m from the street, so the old rule saw nothing wrong
church = box("church", -10, 55, 10, 65)
hall = box("industrial", -150, 30, 150, 34, 4)
out, audit = rv.views(place([church, hall], [road(0), road(100)]))
o, a = view(out, audit, "church")
check(o is not None and abs(o[2] - 100) < 1 and a["result"] == "replaced" and "sightline through" in a["old_reject"], f"long occluder: {o} {a}")
# 2 the church's own walls are crossed by every sightline to its centre, and do not count
check(rv.Footprints([church]).through((0, 100), (0, 60), rv.Footprints([church]).holding((0, 60))) is None, "own facade blocked the view")
check(a["confidence"] == 1.0, f"confidence {a}")
# 3 the street runs into a long hall: the old rule (14 m from the hall's centre) put the camera inside it
church = box("church", 60, 65, 80, 75)  # 70 m north of x = 70, which is inside the hall but 50 m from its centre
hall = box("industrial", 40, -6, 200, 6)
out, audit = rv.views(place([church, hall], [road(0, 0, 300)]))
o, a = view(out, audit, "church")
check(a["old_reject"] and "inside" in a["old_reject"], f"old camera not inside the hall: {a}")
check(o is not None and rv.Footprints([hall]).eye(o[1:3]) is None, f"new camera in or against the hall: {o}")
# 4 a shore half hidden by a house: still a view, at less than full confidence somewhere along the street
lake = [[-30, 30], [30, 30], [30, 60], [-30, 60], [-30, 30]]
house = box("house", 1, 12, 8, 20)
fp = rv.Footprints([house])
check(0 < sum(fp.through((0, 0), t, set()) is None for t in [(0, 30), (4, 30), (-4, 30)]) < 3, "the house should hide part of the shore")
out, audit = rv.views(place([house], [road(0)], [lake]))
o, a = view(out, audit, "water")
check(o is not None and a["result"] in ("same", "replaced") and fp.eye(o[1:3]) is None, f"no water view: {o} {a}")
# 5 a church walled in on all four sides: no view, said as such, and nothing printed for review.sh to render
church = box("church", -10, 55, 10, 65)
walls = [box("industrial", -40, 40, 40, 44, 6), box("industrial", -40, 76, 40, 80, 6), box("industrial", -44, 40, -40, 80, 6), box("industrial", 40, 40, 44, 80, 6)]
out, audit = rv.views(place([church] + walls, [road(0), road(120)]))
o, a = view(out, audit, "church")
check(o is None and a["result"] == "none" and a["pose"] is None, f"walled-in church got a view: {o} {a}")
# 6 a one-storey house in front of the church does not hide its tower (Vrigstad's church view)
low = box("house", -150, 30, 150, 34)
out, audit = rv.views(place([church, low], [road(0), road(100)]))
o, a = view(out, audit, "church")
check(o is not None and abs(o[2]) < 1 and a["result"] == "same", f"a low house hid the tower: {o} {a}")
# 7 the same input gives the same views, whatever order the buildings come in
b = [box("church", -10, 55, 10, 65), box("industrial", -150, 30, 150, 34, 4), box("house", 60, 10, 70, 20)]
r = [road(0), road(100)]
check(rv.views(place(b, r))[0] == rv.views(place(b[::-1], r))[0], "order of buildings changed the views")

print("PASS" if fail == 0 else f"FAILED: {fail}")
sys.exit(1 if fail else 0)
