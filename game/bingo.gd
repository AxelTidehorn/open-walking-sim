# Photo bingo (D-022, Experiment): one card of nine subjects, open to interpretation. The player puts a photo in a square and decides
# alone what it shows; the game neither recognises the subject nor judges the picture. A photo is in one square at a time and can be changed.
# One file in the profile: {v, card: {subject id: the photo's file name}}. Photos from free mode do not count (Journeys.counts).
extends RefCounted

const Journeys := preload("res://journeys.gd")
const V := 1
const SUBJECTS := [  # three rows of three; the ids are in the file
	["bro", "En bro"], ["motljus", "Motljus"], ["fagel", "En fågel"],
	["hus", "Ett gammalt hus"], ["tystnad", "Tystnad"], ["rodbil", "En röd bil"],
	["spegling", "Något som speglar sig"], ["fonster", "Ett tänt fönster"], ["spar", "Spår"]]
const LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
static var path := "user://bingo.json"


static func card() -> Dictionary:  # subject id -> photo; {err} when the file is there but cannot be read: then nothing is written over it
	if not FileAccess.file_exists(path): return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or json.data.get("v") != float(V) or not json.data.get("card") is Dictionary: return {err = true}
	var c: Dictionary = json.data.card
	for id in c.keys(): if not c[id] is String or c[id] == "": c.erase(id)
	return c


static func place(id: String, photo: String) -> bool:  # takes the photo out of the square it was in
	var c := card()
	if c.has("err"): return false
	for k in c.keys(): if c[k] == photo.get_file(): c.erase(k)
	c[id] = photo.get_file()
	return Journeys.write(path, {v = V, card = c})


static func full(c: Dictionary) -> Array:  # the lines, of LINES, with a photo in every square
	return LINES.filter(func(l: Array) -> bool: return l.all(func(i: int) -> bool: return c.has(SUBJECTS[i][0])))
