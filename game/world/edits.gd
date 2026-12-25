class_name Edits
# Corrections made by hand to a place's map (D-013, Experiment): data/edits/<place>.json, kept apart from the map data and laid over it before the
# generator sees it, so they outlive a new download. The map's buildings have no ids: an edit finds its house by where the house stands and how
# big it is, and one that finds none is reported, never guessed at.
#   {"version": 1, "houses": [{"at": [x, z], "area": m2, "remove": true, "kind": "shed", "floors": 2, "colour": "red", "turn": degrees,
#     "front": [x, z], "plot": [[x, z], ...], "fence": "hedge", "opening": {"at": [x, z], "kind": "drive"}}]}  (only what is changed)
#   and beside "houses", each left out when empty:
#   "roads": [{"at": [x, z] halfway along, "length": m, "remove": true, "kind": "main", "surface": "cobble", "width": m, "walk": "both", "walk_surface": "sett", "trees": "left", "parking": "right", "islands": "left"}]
#   "lots": [{"at": [x, z], "area": m2, "remove": true, "shape": [[x, z], ...]}]   the map's own car parks
#   "drawn": [{"kind": "parking", "shape": [[x, z], ...]}]   new ones, ground laid with asphalt, gravel or stones ("asphalt", "gravel", "cobble", "sett", "sett_square"), and new foot and cycle ways (with a "surface" as a road's, asphalt if left out)
# Left and right are along the way as the map has it drawn; the editor shows which is which. Points are in the map's metres. front is a point on the wall the door is on, as the house stands before it is turned.

const NEAR := 4.0  # metres between the edit's point and the house's middle
const LIKE := .35  # how much smaller or larger it may have become
const KINDS := {villa = ["Villa", "yes", "villa"], row = ["Radhus", "yes", "row"], flats = ["Flerfamiljshus", "apartments", "flats"], shed = ["Uthus", "yes", "shed"],
	farm = ["Ladugård", "yes", "farm"], business = ["Butik", "retail", "business"], public = ["Offentligt", "yes", "public"], industry = ["Industri", "industrial", "industry"]}  # name, and the map's own type and use
const COLOURS := {red = ["Faluröd", "#8a3a30", "wood"], yellow = ["Gul", "#cbb882", "wood"], white = ["Vit", "#d6d2c6", "wood"], ochre = ["Ockra", "#b58a4c", "wood"],
	grey = ["Grå", "#7c8c98", "wood"], brick = ["Tegel", "#8c5040", "brick"], plaster = ["Puts", "#a8a49a", "plaster"]}
const FLOORS := 8
const FENCES := {picket = "Staket", hedge = "Häck", low_hedge = "Låg häck", panel = "Stängsel", none = "Inget"}
const OPENINGS := {drive = "Infart", gate = "Grind", none = "Ingen"}

const ROADS := {main = ["Huvudgata", "tertiary"], street = ["Villagata", "residential"], calm = ["Gångfartsgata", "living_street"], country = ["Landsväg", "unclassified"],
	service = ["Infart", "service"], gravel = ["Grusväg", "track"], cycle = ["Cykelväg", "cycleway"], foot = ["Gångväg", "footway"]}  # name, and the map's own class
const SIDES := {none = "Ingen", right = "Höger", left = "Vänster", both = "Båda"}
const ISLANDS := {right = "Först höger", left = "Först vänster"}  # by turns from there
const BESIDE := ["walk", "walk_surface", "trees", "parking", "islands"]  # what the generator is told of a road apart from the map's own fields
const SURFACES := {paved = "Asfalt", unpaved = "Grus", cobble = "Kullersten", sett = "Gatsten", sett_square = "Kvadratisk gatsten"}  # the map data's own words
const RINGS := ["parking", "asphalt", "gravel", "cobble", "sett", "sett_square"]  # drawn as an outline, not a line
const DRAWN := {parking = "Parkering", asphalt = "Asfaltsyta", gravel = "Grusyta", cobble = "Kullersten", sett = "Gatsten", sett_square = "Kvadratisk gatsten", footway = "Gångväg", cycleway = "Cykelväg"}
const LISTS := ["houses", "roads", "lots", "drawn"]
const MOST := 1 << 20  # bytes in a file: thousands of edits. One from somebody else could be anything
const CORNERS := 500  # in one shape

static var folder := "user://edits"  # variables so the tests keep off the player's own
static var shipped := "res://data/edits"


# What one makes is saved under user:// (a finished game cannot write to itself) and laid over the file that ships with the place.
static func path(place: String) -> String: return "%s/%s.json" % [folder, place]


static func none() -> Dictionary: return {houses = [], roads = [], lots = [], drawn = []}


static func read(place: String) -> Dictionary:  # none() filled in, and error: one's own file is there but cannot be read, and must not be written over
	var ship := _file("%s/%s.json" % [shipped, place])
	var mine := _file(path(place))
	if mine.error: return none().merged({error = true})
	return _merged(mine, ship).merged({error = false})


static func _file(file: String) -> Dictionary:  # its lists, base (what shipped with the place when it was saved), and whether it is there and is damaged
	var o := none().merged({base = none(), place = "", there = FileAccess.file_exists(file), error = false})
	if not o.there: return o
	var json := JSON.new()  # parse_string would print an error for a damaged file
	var f := FileAccess.open(file, FileAccess.READ)
	var ok: bool = f != null and f.get_length() <= MOST and json.parse(FileAccess.get_file_as_string(file)) == OK and json.data is Dictionary and json.data.get("version") == 1.0 and json.data.get("houses") is Array and json.data.get("base", {}) is Dictionary and json.data.get("place", "") is String
	if ok:
		o.place = json.data.get("place", "")
		for to in [[o, json.data], [o.base, json.data.get("base", {})]]:
			for l in LISTS: to[0][l] = to[1].get(l, [])
			ok = ok and LISTS.all(func(l: String) -> bool: return to[0][l] is Array) and to[0].houses.all(valid) and to[0].roads.all(valid_road) and to[0].lots.all(valid_lot) and to[0].drawn.all(valid_drawn)
	if ok: return o
	push_warning("edits: cannot read " + file)
	return none().merged({base = none(), place = "", there = true, error = true})


# One's own edits over those that ship with the place, which others may have added to since: what one has changed, put back or rubbed out stays so, the rest follows the place
static func _merged(mine: Dictionary, ship: Dictionary) -> Dictionary:
	var o := none()
	for l in LISTS:
		var base: Array = mine.base[l]
		var own: Array = mine[l].filter(func(e: Dictionary) -> bool: return not e in base)
		var decided: Array = own + base.filter(func(e: Dictionary) -> bool: return not e in mine[l])
		o[l] = own + ship[l].filter(func(e: Dictionary) -> bool: return not decided.any(func(d: Dictionary) -> bool: return _same(d, e)))
	return o


# Somebody else's file laid over one's own edits. new: [list, edit, it is about something one has changed oneself] of each edit in it that one does not
# have; all: one's own with them, where both are about one thing theirs or one's own (first). What only shipped with the place is not theirs.
# shortcut: by whole houses and roads, not field by field; two drawings of one yard both stay
static func joined(mine: Dictionary, theirs: Dictionary, ship: Dictionary, theirs_first: bool) -> Dictionary:
	mine = JSON.parse_string(JSON.stringify(mine))  # as read from a file: 3 storeys picked in the editor are not equal to 3.0
	var o := {all = mine.duplicate(true), new = []}
	for l in LISTS:
		for e: Dictionary in theirs[l]:
			if e in ship[l] or e in mine[l]: continue
			var clash: bool = mine[l].any(func(m: Dictionary) -> bool: return _same(m, e))
			o.new.append([l, e, clash])
			if clash and not theirs_first: continue
			o.all[l] = o.all[l].filter(func(m: Dictionary) -> bool: return not _same(m, e)) + [e.duplicate(true)]
	return o


static func _same(a: Dictionary, b: Dictionary) -> bool:  # they mean one house, road or car park; a drawn thing is only like itself
	return a.at == b.at and a.get("area", a.get("length")) == b.get("area", b.get("length")) if a.has("at") else a == b


static func valid_road(e: Variant) -> bool:
	return e is Dictionary and _is_point(e.get("at")) and _is_number(e.get("length")) and e.length > 0 and e.get("remove", false) is bool and e.get("kind", "main") in ROADS \
		and _is_number(e.get("width", 5)) and e.get("width", 5) >= 2.5 and e.get("width", 5) <= 9 and e.get("islands", "left") in ISLANDS and e.get("surface", "paved") in SURFACES and e.get("walk_surface", "cobble") in WorldGenerator.STONES \
		and ["walk", "trees", "parking"].all(func(f: String) -> bool: return e.get(f, "none") in SIDES)


static func valid_lot(e: Variant) -> bool:
	return e is Dictionary and _is_point(e.get("at")) and _is_number(e.get("area")) and e.area > 0 and e.get("remove", false) is bool and (not e.has("shape") or _is_ring(e.shape))


static func valid_drawn(e: Variant) -> bool:
	if not (e is Dictionary and e.get("kind") in DRAWN and e.get("shape") is Array): return false
	if e.kind in RINGS: return _is_ring(e.shape)
	if not e.get("surface", "paved") in SURFACES: return false
	return e.shape.size() >= 2 and e.shape.size() <= CORNERS and e.shape.all(_is_point)


static func _is_number(v: Variant) -> bool: return (v is float or v is int) and is_finite(v)


static func _is_ring(v: Variant) -> bool: return v is Array and v.size() >= 3 and v.size() <= CORNERS and v.all(_is_point) and not Geometry2D.triangulate_polygon(WorldGenerator.pts(v)).is_empty()


static func valid(e: Variant) -> bool:
	if not (e is Dictionary and _is_point(e.get("at")) \
		and _is_number(e.get("area")) and e.area > 0 and e.get("remove", false) is bool and e.get("kind", "villa") in KINDS and e.get("colour", "red") in COLOURS \
		and (e.get("floors", 1) is float or e.get("floors", 1) is int) and e.get("floors", 1) >= 1 and e.get("floors", 1) <= FLOORS): return false


	if not (e.get("front", [0, 0]) is Array and _is_point(e.get("front", [0, 0]))) or not _is_number(e.get("turn", 0)) or not e.get("fence", "none") in FENCES: return false
	if e.has("opening") and not (e.opening is Dictionary and _is_point(e.opening.get("at")) and e.opening.get("kind") in OPENINGS): return false
	return not e.has("plot") or _is_ring(e.plot)


static func _is_point(v: Variant) -> bool: return v is Array and v.size() == 2 and v.all(_is_number)


static func turned(p: PackedVector2Array, about: Vector2, degrees: float) -> PackedVector2Array:
	return Transform2D(deg_to_rad(degrees), about) * (Transform2D(0.0, -about) * p)


static func text_of(all: Dictionary, more := {}) -> String:  # as a file. Without more it is what ships with a place, and what one hands on
	var out := {version = 1, houses = all.houses}
	for l in LISTS: if not all.get(l, []).is_empty(): out[l] = all[l]
	return JSON.stringify(out.merged(more), "\t")


static func save(place: String, all: Dictionary) -> bool:  # never leaves half a file under the real name
	if not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder) != OK: return false
	var ship := _file("%s/%s.json" % [shipped, place])
	var out := {}
	if ship.there and not ship.error: out.base = {houses = ship.houses, roads = ship.roads, lots = ship.lots, drawn = ship.drawn}  # to tell one's own from the place's later (_merged)
	var text := text_of(all, out)
	var part := path(place) + ".part"
	var f := FileAccess.open(part, FileAccess.WRITE)
	if not f: return false
	f.store_string(text)
	f.close()
	return FileAccess.get_file_as_string(part) == text and DirAccess.rename_absolute(part, path(place)) == OK


static func key(house: Array) -> Dictionary:  # what an edit remembers a house of the map data by
	var p := WorldGenerator.pts(house[1])
	if p.size() > 1 and p[0] == p[-1]: p.remove_at(p.size() - 1)
	var c := WorldGenerator._centre(p)
	return {at = [snappedf(c.x, .1), snappedf(c.y, .1)], area = snappedf(maxf(WorldGenerator.area(p), .1), .1)}


static func road_key(road: Array) -> Dictionary:
	var p := WorldGenerator.pts(road[1])
	var l := WorldGenerator._length(p)
	var c := p[0]
	var s := l / 2
	for i in p.size() - 1:
		var d := p[i].distance_to(p[i + 1])
		if s <= d and d > 0: c = p[i].lerp(p[i + 1], s / d); break
		s -= d
	return {at = [snappedf(c.x, .1), snappedf(c.y, .1)], length = snappedf(maxf(l, .1), .1)}


static func find(keys: Array, e: Dictionary, size := "area") -> int:  # the house an edit means, -1 if it is gone. keys: key() of every building
	var best := -1
	var bd := NEAR
	for i in keys.size():
		var d := Vector2(keys[i].at[0], keys[i].at[1]).distance_to(Vector2(e.at[0], e.at[1]))
		if d <= bd and absf(keys[i][size] / e[size] - 1.0) <= LIKE and (d < bd or best < 0): bd = d; best = i
	return best


static func lay(D: Dictionary, all: Dictionary, part := false) -> Array:  # changes the map data D; returns the edits that found nothing. part: D is a piece of the place, so that is no fault
	var lost := _houses(D, all.houses) + _ways(D, all.get("roads", [])) + _lots(D, all.get("lots", []))
	for e: Dictionary in all.get("drawn", []):
		if e.kind in RINGS: D.areas.append([e.kind, e.shape + [e.shape[0]], true])  # true: by hand, so what the land cover grows there gives way
		else: D.r.append([e.kind, e.shape, e.get("surface", "paved"), "", ""])
	if lost.size() and not part: push_warning("edits: %d found nothing on the map" % lost.size())
	return lost


static func _ways(D: Dictionary, roads: Array) -> Array:
	var lost := []
	var gone := {}
	var keys: Array = D.r.map(road_key) if roads.size() else []
	for e: Dictionary in roads:
		var i := find(keys, e, "length")
		if i < 0: lost.append(e); continue
		if e.get("remove", false): gone[i] = true; continue
		var r: Array = D.r[i]
		while r.size() < 10: r.append("" if r.size() < 5 else 0)
		if e.has("kind"):
			r[0] = ROADS[e.kind][1]
			r[2] = "unpaved" if e.kind == "gravel" else "paved"
		if e.has("surface"): r[2] = e.surface
		if r[3] != "tunnel":
			if e.has("width"): r[7] = e.width
			elif e.has("islands"): r[7] = 9.0  # room to wind in
			elif e.has("kind"): r[7] = 0.0  # its class's own
		var hand := {}
		for f in BESIDE: if e.has(f): hand[f] = e[f]
		if hand.size(): r.append(hand)
	if gone.size(): D.r = range(D.r.size()).filter(func(i: int) -> bool: return not gone.has(i)).map(func(i: int) -> Array: return D.r[i])
	return lost


static func lots(D: Dictionary) -> Array: return range(D.areas.size()).filter(func(i: int) -> bool: return D.areas[i][0] == "parking")  # rows of D.areas


static func _lots(D: Dictionary, edits: Array) -> Array:
	var lost := []
	var gone := {}
	var rows := lots(D)
	var keys: Array = rows.map(func(i: int) -> Dictionary: return key(D.areas[i]))
	for e: Dictionary in edits:
		var k := find(keys, e)
		if k < 0: lost.append(e)
		elif e.get("remove", false): gone[rows[k]] = true
		elif e.has("shape"): D.areas[rows[k]] = ["parking", e.shape + [e.shape[0]], true]
	if gone.size(): D.areas = range(D.areas.size()).filter(func(i: int) -> bool: return not gone.has(i)).map(func(i: int) -> Array: return D.areas[i])
	return lost


static func _houses(D: Dictionary, houses: Array) -> Array:
	if houses.is_empty(): return []
	var lost := []
	var gone := {}
	var keys: Array = D.b.map(key)
	for e: Dictionary in houses:
		var i := find(keys, e)
		if i < 0: lost.append(e); continue
		if e.get("remove", false): gone[i] = true; continue
		var b: Array = D.b[i]
		while b.size() < 5: b.append(0.0 if b.size() == 2 else "" if b.size() == 3 else {})
		var hand: Dictionary = b[4]  # what the generator is told apart from the map's own fields
		if e.has("kind"):
			b[0] = KINDS[e.kind][1]
			b[3] = KINDS[e.kind][2]
		if e.has("floors"): b[2] = float(e.floors)
		if e.has("colour"): hand.paint = [COLOURS[e.colour][1], COLOURS[e.colour][2]]
		var mid := WorldGenerator._centre(WorldGenerator.pts(b[1]).slice(0, -1))
		if e.has("front"): hand.front = turned([Vector2(e.front[0], e.front[1])], mid, e.get("turn", 0))[0]
		if e.has("turn"):
			hand.raw = b[1]
			b[1] = Array(turned(WorldGenerator.pts(b[1]), mid, e.turn)).map(func(q: Vector2) -> Array: return [q.x, q.y])
		if e.has("plot"): hand.plot = WorldGenerator.pts(e.plot)
		for f in ["fence", "opening"]: if e.has(f): hand[f] = e[f]
	D.b = range(D.b.size()).filter(func(i: int) -> bool: return not gone.has(i)).map(func(i: int) -> Array: return D.b[i])
	return lost
