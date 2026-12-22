class_name Edits
# Corrections made by hand to a place's map (D-013, Experiment): data/edits/<place>.json, kept apart from the map data and laid over it before the
# generator sees it, so they outlive a new download. The map's buildings have no ids: an edit finds its house by where the house stands and how
# big it is, and one that finds none is reported, never guessed at.
#   {"version": 1, "houses": [{"at": [x, z], "area": m2, "remove": true, "kind": "shed", "floors": 2, "colour": "red", "turn": degrees,
#     "front": [x, z], "plot": [[x, z], ...], "fence": "hedge", "opening": {"at": [x, z], "kind": "drive"}}]}  (only what is changed)
# Points are in the map's metres. front is a point on the wall the door is on, as the house stands before it is turned.

const NEAR := 4.0  # metres between the edit's point and the house's middle
const LIKE := .35  # how much smaller or larger it may have become
const KINDS := {villa = ["Villa", "yes", "villa"], row = ["Radhus", "yes", "row"], flats = ["Flerfamiljshus", "apartments", "flats"], shed = ["Uthus", "yes", "shed"],
	farm = ["Ladugård", "yes", "farm"], business = ["Butik", "retail", "business"], public = ["Offentligt", "yes", "public"], industry = ["Industri", "industrial", "industry"]}  # name, and the map's own type and use
const COLOURS := {red = ["Faluröd", "#8a3a30", "wood"], yellow = ["Gul", "#cbb882", "wood"], white = ["Vit", "#d6d2c6", "wood"], ochre = ["Ockra", "#b58a4c", "wood"],
	grey = ["Grå", "#7c8c98", "wood"], brick = ["Tegel", "#8c5040", "brick"], plaster = ["Puts", "#a8a49a", "plaster"]}
const FLOORS := 8
const FENCES := {picket = "Staket", hedge = "Häck", low_hedge = "Låg häck", panel = "Stängsel", none = "Inget"}
const OPENINGS := {drive = "Infart", gate = "Grind", none = "Ingen"}

static var folder := "user://edits"  # variables so the tests keep off the player's own
static var shipped := "res://data/edits"


# What one makes is saved under user:// (a finished game cannot write to itself) and read before the file that ships with the place.
static func path(place: String) -> String: return "%s/%s.json" % [folder, place]


static func read(place: String) -> Dictionary:  # {houses, error}: error is a file that is there but cannot be read, which must not be written over
	for file: String in [path(place), "%s/%s.json" % [shipped, place]]:
		if not FileAccess.file_exists(file): continue
		var json := JSON.new()  # parse_string would print an error for a damaged file
		var bad: bool = json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary or json.data.get("version") != 1.0 or not json.data.get("houses") is Array
		if not bad: bad = not json.data.houses.all(valid)
		if bad: push_warning("edits: cannot read " + file)
		return {houses = [] if bad else json.data.houses, error = bad}
	return {houses = [], error = false}


static func valid(e: Variant) -> bool:
	if not (e is Dictionary and _is_point(e.get("at")) \
		and (e.get("area") is float or e.get("area") is int) and e.area > 0 and e.get("remove", false) is bool and e.get("kind", "villa") in KINDS and e.get("colour", "red") in COLOURS \
		and (e.get("floors", 1) is float or e.get("floors", 1) is int) and e.get("floors", 1) >= 1 and e.get("floors", 1) <= FLOORS): return false


	if not (e.get("front", [0, 0]) is Array and _is_point(e.get("front", [0, 0]))) or not (e.get("turn", 0) is float or e.get("turn", 0) is int) or not e.get("fence", "none") in FENCES: return false
	if e.has("opening") and not (e.opening is Dictionary and _is_point(e.opening.get("at")) and e.opening.get("kind") in OPENINGS): return false
	return not e.has("plot") or (e.plot is Array and e.plot.size() >= 3 and e.plot.all(_is_point) and not Geometry2D.triangulate_polygon(WorldGenerator.pts(e.plot)).is_empty())


static func _is_point(v: Variant) -> bool: return v is Array and v.size() == 2 and v.all(func(n: Variant) -> bool: return n is float or n is int)


static func turned(p: PackedVector2Array, about: Vector2, degrees: float) -> PackedVector2Array:
	return Transform2D(deg_to_rad(degrees), about) * (Transform2D(0.0, -about) * p)


static func save(place: String, houses: Array) -> bool:  # never leaves half a file under the real name
	if not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder) != OK: return false
	var text := JSON.stringify({version = 1, houses = houses}, "\t")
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


static func find(keys: Array, e: Dictionary) -> int:  # the house an edit means, -1 if it is gone. keys: key() of every building
	var best := -1
	var bd := NEAR
	for i in keys.size():
		var d := Vector2(keys[i].at[0], keys[i].at[1]).distance_to(Vector2(e.at[0], e.at[1]))
		if d <= bd and absf(keys[i].area / e.area - 1.0) <= LIKE and (d < bd or best < 0): bd = d; best = i
	return best


static func lay(D: Dictionary, houses: Array) -> Array:  # changes the map data D; returns the edits that found no house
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
	if lost.size(): push_warning("edits: %d of %d found no house" % [lost.size(), houses.size()])
	return lost
