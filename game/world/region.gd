class_name Region
# What an untyped house looks like where it stands (#120, Experiment, D-012). OSM says only "yes" for nearly every house, so the look is a default,
# never a fact: a mapped type, a named place (ARCH) and floors from the map win. Two things decide it:
#   the region (Areas.ALL[..].region): which facades and roofs are common. A place with no region keeps the general look (Bräcke, held out).
#   the age of the block: houses near a church or station and out among the fields are old, the rest comes in districts, so neighbours belong together.
# Sources: experiments/09-regional-data/catalog.json, record ids given per line. The records name traits, not how common they are: every share below is
# our own guess, to be replaced when Lantmäteriet's building types are read.
enum {OLD, MID, LATE}  # before 1940, 1940s-50s, 1960s-70s

const RED := "#8a3a30"
const ALL := {
	# r4_jonkoping_farms (red houses and outbuildings), se_jonkoping_catalog_house (one storey, yellow brick, tile), r4_moheda_housing (older farms, 1960s-70s villas).
	# Metal on barns, red tile on houses: Nässjö's kulturmiljöprogram, Malmbäck parish (read as a search extract only)
	smaland = {
		facades = [[[.6, RED, "wood"], [.75, "#cbb882", "wood"], [.9, "#d6d2c6", "wood"], [1.0, "#b58a4c", "wood"]],
			[[.2, RED, "wood"], [.4, "#d6d2c6", "wood"], [.6, "#cbb882", "wood"], [.85, "#cfc3a4", "plaster"], [1.0, "#8c5040", "brick"]],
			[[.25, "#d6d2c6", "wood"], [.5, "#8c5040", "brick"], [.7, "#b58a4c", "wood"], [.85, "#7c8c98", "wood"], [1.0, RED, "wood"]]],
		tile = [.75, .8, .5], black = [.8, .92, .9],  # roofs per age: up to tile red tile, up to black black tile, the rest sheet metal
		brick = [0.0, 0.0, .5], box = [0.0, 0.0, .45], barn_metal = .7, no_gutter = 0.0},
	# timber panel in varied colours, metal roofs, basements, a few brick villas: the plan for Nyborg, Jokkmokk 2024 (search extract only); grey metal
	# roofs: se_northern_sweden_building_21 (community clue)
	norrbotten_inland = {
		facades = [[[.35, RED, "wood"], [.65, "#cbb882", "wood"], [.9, "#d6d2c6", "wood"], [1.0, "#8fa08c", "wood"]],
			[[.3, "#cbb882", "wood"], [.55, "#d6d2c6", "wood"], [.7, "#7c8c98", "wood"], [.85, "#8fa08c", "wood"], [1.0, RED, "wood"]],
			[[.25, "#d6d2c6", "wood"], [.45, "#b58a4c", "wood"], [.65, "#7c8c98", "wood"], [.8, RED, "wood"], [.95, "#cbb882", "wood"], [1.0, "#8c5040", "brick"]]],
		tile = [.08, .08, .08], black = [.12, .15, .25],
		brick = [0.0, 0.0, .06], box = [0.0, 0.0, .4], barn_metal = 1.0, no_gutter = .5},  # old houses without gutters: r11_se_croft_gutter
}
const FLATS := [["#cfc3a4", "plaster"], ["#d8d4c8", "plaster"], ["#c9a878", "plaster"], ["#8c5040", "brick"], ["#c8b070", "brick"]]  # small blocks of flats, our guess
const PORCH := [.6, .3, .0]  # a gabled porch roof, per age
const DORMER := [.3, .15, .0]
const RISE := [.8, .8, .5]  # the ridge over the eaves as a share of half the width: steep, then low
const HOUSE := ["yes", "house", "detached", "residential", "semidetached_house", "farm", "garage", "shed"]
const DWELLING := ["villa", "linked", "row", "flats"]  # Lantmäteriet's purposes (tools/lm_buildings.py), a building row's fourth value
const DISTRICT := 260.0  # metres between the points the districts' age is drawn at
const CORE := 160.0  # within this of a church or station it is old


# Per building of B: {} (the general look) or {region, known (Lantmäteriet says so), age, x, z (whose hash picks the facade: an outbuilding takes its house's), kind = "house", "row", "flats",
# "shed" or "barn"}. Lantmäteriet's purpose decides the kind; where it has none (some 2-9 % of the buildings) it is guessed from size and surroundings.
static func looks(g: WorldGenerator, D: Dictionary) -> Array:
	var area: Dictionary = D.get("area", {})
	var name := String(area.get("name", "")).to_lower()
	var region: String = Areas.ALL.get(name, {}).get("region", "")
	var res := []
	if region == "":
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
		var poly := WorldGenerator.pts(D.b[i][1])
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
	for q in D.get("poi", []): if q[0] == "station": cores.append(Vector2(q[2], q[3]))
	for i in D.b.size():
		var use: String = D.b[i][3] if D.b[i].size() > 3 else ""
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
		res.append({region = ALL[region], kind = kind, known = use != "", x = h.x, z = h.y, age = OLD if farm or others <= 3 else age_at(k, h + org, h, cores)})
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
	if look.kind == "flats": return FLATS[int(u * FLATS.size())]
	for f in look.region.facades[look.age]: if u < f[0]: return [f[1], f[2]]
	return [RED, "wood"]
