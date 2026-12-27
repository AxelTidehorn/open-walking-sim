class_name Region
# What an untyped house looks like where it stands (#120, Experiment, D-012). OSM says only "yes" for nearly every house, so the look is a default,
# never a fact: a mapped type, a named place (ARCH) and floors from the map win. Two things decide it:
#   the region: data/regions.json says which facades and roofs are common there. Where the place lies picks it (at); a place out of every profile's reach
#   keeps the general look (Bräcke, held out).
#   the age of the block: houses near a church or station and out among the fields are old, the rest comes in districts, so neighbours belong together.
# A profile: at = known places [lat, lon], reach_km around each, base = the profile it fills its gaps from, look = what is drawn here, basis = how well each part of
# the look is known (counted, described, guess), plan = how the place is laid out (README: what of it is drawn), records = the evidence in experiments/09-regional-data/catalog.json.
enum {OLD, MID, LATE}  # before 1940, 1940s-50s, 1960s-70s
const FARMSTEAD := 60.0  # metres from a hembygdsgård's point to its houses

const RED := "#8a3a30"
const EARTH := 111.2  # km per degree of latitude
static var _all := {}  # all(), read once
const FLATS := [["#cfc3a4", "plaster"], ["#d8d4c8", "plaster"], ["#c9a878", "plaster"], ["#8c5040", "brick"], ["#c8b070", "brick"]]  # small blocks of flats, our guess
const PORCH := [.6, .3, .0]  # a gabled porch roof, per age
const DORMER := [.3, .15, .0]
const OUTHOUSE := [.6, .35, .1]  # a woodshed on a plot where the map shows no outbuilding, per age: our guess
const RISE := [.8, .8, .5]  # the ridge over the eaves as a share of half the width: steep, then low
const HOUSE := ["yes", "house", "detached", "residential", "semidetached_house", "farm", "garage", "shed"]
const DWELLING := ["villa", "linked", "row", "flats"]  # Lantmäteriet's purposes (tools/lm_buildings.py), a building row's fourth value
const DISTRICT := 260.0  # metres between the points the districts' age is drawn at
const CORE := 160.0  # within this of a church or station it is old


static func all() -> Dictionary:  # the profiles, each look filled in from its base
	if _all.is_empty():
		var P: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/regions.json")).profiles
		for r in P.values(): if r.has("base"): r.look = r.get("look", {}).merged(P[r.base].look); r.plan = r.get("plan", {}).merged(P[r.base].get("plan", {}))
		_all = P  # last: worlds are built on threads
	return _all


static func at(lat: float, lon: float) -> String:  # the most local profile that reaches here (a works village before its province), then the nearest; "" for none
	var best := ""
	var key := [INF, INF]
	for name in all():
		var r: Dictionary = _all[name]
		for q in r.at.values():
			var d := Vector2((lat - q[0]) * EARTH, (lon - q[1]) * EARTH * cos(deg_to_rad(lat))).length()
			if d <= r.reach_km and [r.reach_km, d] < key: best = name; key = [r.reach_km, d]
	return best


static func of(place: String) -> String:
	return at(Areas.ALL[place].lat, Areas.ALL[place].lon) if Areas.ALL.has(place) else ""


static func plan(place: String) -> Dictionary: return all().get(of(place), {}).get("plan", {})


# The plan's storeys and plot_m2 are [least, most] for the old houses. In a works street (layout works_street) the company built alike, so a block shares its pick.
static func storeys(plan: Dictionary, c: Vector2) -> float:  # in half storeys
	var s: Array = plan.storeys
	return s[0] + int(_pick(plan, c, 137) * ((s[1] - s[0]) * 2 + 1)) / 2.0


static func plot_size(plan: Dictionary, c: Vector2) -> float: return lerpf(plan.plot_m2[0], plan.plot_m2[1], _pick(plan, c, 138))


static func _pick(plan: Dictionary, c: Vector2, channel: int) -> float:
	var p := (c / DISTRICT).floor() if plan.get("layout", "") == "works_street" else c
	return WorldGenerator._hash(p.x, p.y, channel)


# Per building of B: {} (the general look) or {region, known (Lantmäteriet says so), age, x, z (whose hash picks the facade: an outbuilding takes its house's), kind = "house", "row", "flats",
# "shed" or "barn"}. Lantmäteriet's purpose decides the kind; where it has none (some 2-9 % of the buildings) it is guessed from size and surroundings.
static func looks(g: WorldGenerator, D: Dictionary) -> Array:
	var area: Dictionary = D.get("area", {})
	var name := String(area.get("name", "")).to_lower()
	var region: Dictionary = all().get(of(name), {}).get("look", {})
	var res := []
	if region.is_empty():
		for e in D.b: res.append({})
		return res
	var oa: Array = area.get("origin", [0, 0])
	var org := Vector2(oa[0], oa[1])
	var k := Pick.key(name, "house age")
	var cores: Array[Vector2] = []
	var at: Array[Vector2] = []
	var size: Array[float] = []
	var near := {}  # 50 m cell -> buildings of 60 m² and up
	for i in D.b.size():
		var poly := WorldGenerator.pts(D.b[i][4].get("raw", D.b[i][1]) if D.b[i].size() > 4 else D.b[i][1])  # raw: as mapped, before it was turned by hand
		if poly[0] == poly[-1]: poly.remove_at(poly.size() - 1)
		var c := Vector2.ZERO
		for q in poly: c += q / poly.size()
		at.append(c)
		size.append(WorldGenerator.area(poly))
		if D.b[i][0] in ["church", "train_station"]: cores.append(c)
		if size[i] >= 60.0:
			var cell := Vector2i((c / 50.0).floor())
			if not near.has(cell): near[cell] = []
			near[cell].append(i)
	var farmsteads: Array[Vector2] = []  # a parish's old houses, moved together to a hembygdsgård; the map calls them public
	for q in D.get("poi", []):
		if q[0] == "station": cores.append(Vector2(q[2], q[3]))
		if String(q[1]).to_lower().contains("hembygdsg"): farmsteads.append(Vector2(q[2], q[3]))
	for i in D.b.size():
		var use: String = D.b[i][3] if D.b[i].size() > 3 else ""
		if use in ["", "public"] and D.b[i][0] in HOUSE and size[i] <= 300.0 and farmsteads.any(func(q: Vector2) -> bool: return q.distance_to(at[i]) < FARMSTEAD):
			res.append({region = region, kind = "house" if size[i] >= 60.0 else "shed", known = true, museum = true, x = at[i].x, z = at[i].y, age = OLD})
			continue
		if not (D.b[i][0] in HOUSE or (D.b[i][0] == "apartments" and use == "flats")) or use in ["industry", "business", "public"]: res.append({}); continue
		var c := at[i]
		var A := size[i]
		var others := 0  # within 100 m
		var host := -1  # the nearest house a small building can belong to
		var hd := 30.0
		var home := false  # a dwelling beside a big building: a farm
		for dx in range(-2, 3): for dz in range(-2, 3):
			for j in near.get(Vector2i((c / 50.0).floor()) + Vector2i(dx, dz), []):
				var d := c.distance_to(at[j])
				if j == i or d > 100.0: continue
				others += 1
				var of: String = D.b[j][3] if D.b[j].size() > 3 else ""
				if of != "" and not of in DWELLING: continue  # a known shed is nobody's house
				if d < hd and size[j] <= 300.0: hd = d; host = j
				if d < 80.0 and size[j] <= 250.0 and (of != "" or size[j] < A): home = true
		var fields := 0
		if others <= 6: for dx in range(-100, 101, 25): for dz in range(-100, 101, 25): if g.cover_at(c.x + dx, c.y + dz) == 3: fields += 1
		var farm := others <= 6 and fields >= 16  # a fifth of the ground within 100 m is ploughed
		var out := use in ["shed", "farm"]  # Småland's barns are mostly "komplementbyggnad" too, so size and fields tell them apart
		var barn := use == "farm" or (farm and home and A >= (100.0 if out else 180.0) and not use in DWELLING)
		var kind := "barn" if barn else "shed" if out or (use == "" and A < 60.0 and host >= 0) else use if use in ["row", "flats"] else "house"
		var h := at[host] if kind == "shed" and host >= 0 else c
		res.append({region = region, kind = kind, known = use != "", x = h.x, z = h.y, age = OLD if farm or others <= 3 else age_at(k, h + org, h, cores)})
	return res


static func age_at(k: int, world: Vector2, p: Vector2, cores: Array[Vector2]) -> int:
	for c in cores: if p.distance_to(c) < CORE: return OLD
	var q := world / DISTRICT
	var i := q.floor()
	var f := q - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var u := func(dx: int, dz: int) -> float: return Pick.unit(k, int(i.x) + dx, int(i.y) + dz, 0)
	var a: float = lerpf(lerpf(u.call(0, 0), u.call(1, 0), f.x), lerpf(u.call(0, 1), u.call(1, 1), f.x), f.y)
	a += (Pick.at(k, world, 1.0, 1) - .5) * .12  # a house here and there was built before or after its street
	return OLD if a < .3 else MID if a < .5 else LATE


static func facade(look: Dictionary, u: float) -> Array:  # [colour, class]
	if look.has("museum"): return [RED, "wood"]
	if look.kind == "flats": return FLATS[int(u * FLATS.size())]
	if look.kind == "barn": return look.region.get("barn", [RED, "wood"])
	var table: Array = look.region.shed if look.kind == "shed" and look.region.has("shed") else look.region.facades[look.age]
	for f in table: if u < f[0]: return [f[1], f[2]]
	return [RED, "wood"]
