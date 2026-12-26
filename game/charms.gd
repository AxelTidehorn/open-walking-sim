# Keepsakes for the rear-view mirror. The journal and trail book already keep the achievements, even across walks.
extends RefCounted

const Journeys := preload("res://journeys.gd")
const Discoveries := preload("res://discoveries.gd")
const Trails := preload("res://trails.gd")
const NAMES := {none = "Inget hänge", horse = "Dalahäst", finch = "Domherre", salka = "Sälka"}
static var path := "user://mirror.json"


static func available() -> Array:
	var ids := ["none", "horse"]
	if Discoveries.journal().get("domherre") is Dictionary: ids.append("finch")
	var trail = Trails.book().get("kungsleden_salka")
	if trail is Dictionary and trail.get("done") is Dictionary: ids.append("salka")
	return ids


static func chosen() -> String:  # empty if damaged or newer
	if not FileAccess.file_exists(path): return "horse"
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary: return ""
	if json.data.get("v") != 1.0 or not json.data.get("id") is String or not NAMES.has(json.data.id): return ""
	return json.data.id if json.data.id in available() else "none"


static func choose(id: String) -> bool:
	return id in available() and chosen() != "" and Journeys.write(path, {v = 1, id = id})


# Painted wooden silhouettes, x right and y up, in mm. First layer is the cutout. The picker uses the same drawings.
const ART := {
	horse = [
		["#ed4124", [-24,13, -14,21, -10,26, -9,20, -4,7, 12,8, 18,5, 20,-18, 12,-18, 8,-7, -4,-7, -8,-18, -16,-18, -14,9, -21,7]],
		["#ffce60", [-6,7, 14,7, 12,0, 5,-4, -3,-1]],
		["#237890", [-3,7, 11,7, 9,2, 5,0, 0,2]],
		["#fff1c8", [-21,15, -19,16, -16,10, -9,6, -10,4, -18,9]],
		["#24202a", [-16,17, -13,17, -13,14, -16,14]]],
	finch = [
		["#252634", [-25,8, -20,12, -16,17, -8,18, 0,14, 11,4, 17,-6, 25,-15, 23,-19, 9,-11, 0,-13, -12,-10, -18,-4, -20,6]],
		["#eff1da", [-12,-6, 12,-5, 14,-9, 0,-13, -10,-10]],
		["#fa5032", [-20,6, -12,5, -4,12, 3,5, 1,-11, -11,-10, -17,-4]],
		["#8b9fae", [-6,6, 0,11, 9,5, 13,-3, 0,-1]],
		["#fff1cd", [-3,2, 10,1, 12,-2, 0,-1]],
		["#fff1cd", [-16,13, -14,13, -14,11, -16,11]]],
	salka = [
		["#ffc966", [-21,15, 0,22, 21,15, 21,-9, 0,-23, -21,-9]],
		["#24536a", [-18,13, 0,19, 18,13, 18,-7, 0,-19, -18,-7]],
		["#f8f2d3", [-18,-5, -5,12, 4,1, 9,7, 18,-5]],
		["#71bdb7", [-18,-6, -6,4, -2,0, 1,1, 6,-4, 10,1, 18,-6, 0,-12]]]
}


static func points(layer: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, layer[1].size(), 2): p.append(Vector2(layer[1][i], layer[1][i + 1]))
	return p
