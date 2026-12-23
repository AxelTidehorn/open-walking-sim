# Trails and their badges (D-021, Experiment): walk a marked trail and you get its cloth badge, once. The trail has a mark every STEP
# metres; a mark is walked when you pass within NEAR of it, in either direction and over as many walks as you like. Standing at the far
# end gives that mark only, so all the way has to be walked. Nothing points at it; what is walked is inked on the paper map.
# One file in the profile, apart from the walks: {v, trails: {id: {walked: [mark numbers], done: the note of the moment, or not there}}}.
extends RefCounted

const Journeys := preload("res://journeys.gd")
const V := 1
const STEP := 25.0
const NEAR := 15.0
const ENOUGH := .95  # of the marks: a short cut round a bog does not cost the badge
const TRAILS := {  # points: x, z in the place's metres from the start, from the OSM way (test_trails.gd compares). shortcut: marks are kept by number, so changed points move what is walked; give a redrawn trail a new id
	kungsleden_salka = {area = "salka", name = "Kungsleden vid Sälka", text = "Den märkta leden genom Tjäktjavagge, förbi Sälkastugorna.",
		points = [[-1150, -3400], [-1140, -3319], [-1124, -3258], [-1076, -3188], [-944, -3059], [-895, -3034], [-845, -2997], [-777, -2881], [-768, -2877], [-750, -2854], [-663, -2713], [-613, -2603], [-592, -2455], [-591, -2408], [-592, -2346], [-610, -2246], [-607, -2213], [-615, -2176], [-567, -1959], [-525, -1837], [-297, -1458], [-299, -1415], [-330, -1294], [-338, -1242], [-337, -1190], [-342, -1159], [-312, -1022], [-257, -865], [-247, -817], [-253, -748], [-247, -609], [-234, -578], [-224, -478], [-198, -401], [-193, -362], [-169, -276], [-139, -224], [-100, -175], [-75, -155], [-36, -136], [-27, -120], [-25, -98], [2, -95], [23, -84], [27, -71], [2, -49], [8, -5], [18, 32], [29, 43], [45, 135], [67, 165], [67, 175], [55, 191], [46, 224], [41, 292], [44, 321], [59, 371], [60, 402], [36, 514], [24, 548], [22, 580], [35, 702], [29, 778], [47, 847], [50, 898], [24, 929], [12, 981], [20, 1028], [10, 1099]]},
}
static var path := "user://trails.json"
static var _marks := {}  # id -> PackedVector2Array


static func marks(id: String) -> PackedVector2Array:
	if not _marks.has(id):
		var P: Array = TRAILS[id].points
		var out := PackedVector2Array()
		var left := 0.0  # to the next mark
		for i in P.size() - 1:
			var a := Vector2(P[i][0], P[i][1])
			var b := Vector2(P[i + 1][0], P[i + 1][1])
			while left <= a.distance_to(b):
				out.append(a.move_toward(b, left))
				left += STEP
			left -= a.distance_to(b)
		_marks[id] = out
	return _marks[id]


static func book() -> Dictionary:  # id -> {walked, done}; {err} when the file is there but cannot be read: then nothing is written over it
	if not FileAccess.file_exists(path): return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or json.data.get("v") != float(V) or not json.data.get("trails") is Dictionary: return {err = true}
	return json.data.trails


static func walked(b: Dictionary, id: String) -> Array:  # the mark numbers in the book that this trail has, each once
	var e = b.get(id)
	var out := []
	if e is Dictionary and e.get("walked") is Array:
		for k in e.walked: if k is float and k >= 0 and k < marks(id).size() and not int(k) in out: out.append(int(k))
	return out


static func walk(area: String, p: Vector2, note: Dictionary) -> String:  # you are at p: writes down the marks here; the trail's id when that finished it
	for id: String in TRAILS:
		if TRAILS[id].area != area: continue
		var M := marks(id)
		var here := range(M.size()).filter(func(k: int) -> bool: return M[k].distance_squared_to(p) < NEAR * NEAR)
		if here.is_empty(): continue
		var b := book()
		if b.has("err") or (b.get(id) is Dictionary and b[id].has("done")): continue
		var w := walked(b, id)
		var new := here.filter(func(k: int) -> bool: return not k in w)
		if new.is_empty(): continue
		b[id] = {walked = w + new}
		var done: bool = b[id].walked.size() >= M.size() * ENOUGH
		if done: b[id].done = note
		if Journeys.write(path, {v = V, trails = b}) and done: return id  # not written: the marks are still unwalked and are tried again
	return ""


static func path_walked(area: String) -> PackedVector2Array:  # the stretches walked in this place, pairs of points; all of a finished trail
	var out := PackedVector2Array()
	var b := book()
	for id: String in TRAILS:
		if TRAILS[id].area != area: continue
		var M := marks(id)
		var all: bool = b.get(id) is Dictionary and b[id].has("done")
		var w := walked(b, id)
		for k in M.size() - 1: if all or (k in w and k + 1 in w): out.append_array([M[k], M[k + 1]])
	return out


static func km(n: int) -> String: return ("%.1f" % (n * STEP / 1000.0)).replace(".", ",")


# The badge, a round cloth patch: the valley between the fells, the trail and a red hut. Its edge is sewn one stitch for each mark, so it
# shows how far you have walked and where the gaps are (clockwise from the top, from the trail's north end); the picture comes when it is done.
static func draw_badge(c: Control, id: String, w: Array, done: bool) -> void:
	var o := c.size / 2.0
	var r := minf(o.x, o.y) - 6.0
	var pt := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * r
	c.draw_circle(o, r, Color("#26382f") if done else Color(1, 1, 1, .05), true, -1.0, true)
	if done:
		var ring := PackedVector2Array()
		for i in 64: ring.append(o + Vector2.from_angle(TAU * i / 64.0) * r * .84)
		var parts := [["#8fb3c4", [[-1, -1], [1, -1], [1, 1], [-1, 1]]],  # sky, then the far fell, the near ones and the valley's grass
			["#dfe7ea", [[-.5, .15], [-.12, -.42], [.02, -.3], [.14, -.38], [.6, .15]]],
			["#5b6f7c", [[-1, .3], [-1, -.35], [-.78, -.5], [-.15, .3]]],
			["#4a5c69", [[1, .3], [1, -.3], [.7, -.55], [.12, .3]]],
			["#b5823a", [[-1, .22], [0, .12], [1, .22], [1, 1], [-1, 1]]],
			["#ead9a8", [[-.2, 1], [-.02, .55], [-.14, .4], [.02, .15], [.05, .15], [-.04, .4], [.12, .55], [.14, 1]]],
			["#a8322a", [[.3, .42], [.3, .27], [.6, .27], [.6, .42]]], ["#2c2a2a", [[.25, .28], [.33, .17], [.57, .17], [.65, .28]]]]
		for s in parts:
			var poly := PackedVector2Array()
			for q in s[1]: poly.append(pt.call(q[0], q[1]))
			for piece in Geometry2D.intersect_polygons(poly, ring): c.draw_colored_polygon(piece, Color(s[0]))
	var n := marks(id).size()
	for k in n:
		var a := Vector2.from_angle(TAU * k / n - PI / 2)
		c.draw_line(o + a * r * .87, o + a * r, Color("#d9a441") if done or k in w else Color(1, 1, 1, .16), TAU * r / n * .6, true)
