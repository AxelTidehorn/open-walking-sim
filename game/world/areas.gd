# The places you can start in: one map in data/ each. The origin is the map's centre (tools/build_world.py has the same numbers);
# the sun, the compass and the clock follow it. Status: Experiment; the world model stays a hypothesis, so this is just a table.
# people: roughly how many live there (from memory, not checked against SCB): how well the streets are kept (generator.gd _neglect).
class_name Areas
extends RefCounted

const ORDER := ["moheda", "vrigstad", "jokkmokk", "salka"]
const ALL := {
	moheda = {name = "Moheda", sub = "Småland · småstad", lat = 57.00436, lon = 14.57281, people = 2000, haze = 1.0, fjall = false},
	vrigstad = {name = "Vrigstad", sub = "Småland · by", lat = 57.35462, lon = 14.47413, people = 1500, haze = 1.0, fjall = false},
	jokkmokk = {name = "Jokkmokk", sub = "Norrbotten · småstad", lat = 66.60585, lon = 19.83793, people = 2700, haze = 1.0, fjall = false},
	bracke = {name = "Bräcke", sub = "Jämtland · småort", lat = 62.7515, lon = 15.4200, people = 1400, haze = 1.0, fjall = false},  # held out: built only to test the generator on data it was never tuned on; not in ORDER (the menu)
	salka = {name = "Sälka", sub = "Kungsleden · fjället", lat = 67.9462, lon = 18.2820, haze = 12.0, fjall = true, tiles = [[0, 0], [0, -1]]},  # tiles: data/salka.json, then salka_0_-1.json (2.4 km north, towards Tjäktjapasset)
}

# Roads between places (D-037, Experiment): real squares of map moved together along a real road, the stretches between them left out. A piece is
# [data/<name>.json, its half width, its centre x, z and height] in the first one's metres, south to north; tools/join_road.py works the numbers out.
# Whichever of them one starts in is the origin (pieces()).
const ROADS := [
	[["moheda", 1300.0, 0.0, 0.0, 0.0], ["hjalmseryd", 1050.0, 176.2, -2350.0, -6.304], ["vrigstad", 1300.0, 513.6, -4700.0, 16.495]],
]


# The pieces of a road that are not places one starts in: the name on the map, and where on the piece it is written.
const BETWEEN := {hjalmseryd = ["Nya Hjälmseryd", Vector2(193, -638)]}


# Signposts along a road: [kind, x, z a little way out on the arm it points down, text] ("way" blue, "local" white), and "name": the place's own sign where the
# road comes in. The names are NVDB's (layer Vagvisning, 2026-12-26) for the side roads; along the road itself they say where it goes here, not Växjö and Jönköping.
const SIGNPOSTS := {
	moheda = [["way", -14, 254, "Vrigstad"]],
	hjalmseryd = [["way", 178, -592, "Rörvik"], ["way", 160, -578, "Moheda"], ["way", 162, -604, "Vrigstad"], ["way", -155, 232, "Sandvik"], ["way", -135, 245, "Moheda"],
		["way", -136, 210, "Vrigstad"], ["local", 172, -668, "Hjälmseryds kyrka"], ["local", 125, -838, "Rastplats"], ["name", 38, -254, "Nya Hjälmseryd"], ["name", 150, -1000, "Nya Hjälmseryd"]],
	vrigstad = [["way", 97, -50, "Moheda"]],
}


static func title(piece: String) -> String: return BETWEEN[piece][0] if BETWEEN.has(piece) else ALL[piece].name


static func middle(piece: String) -> Vector2: return BETWEEN[piece][1] if BETWEEN.has(piece) else Vector2.ZERO


static func pieces(place: String) -> Dictionary:  # every square of map one can get to from the place, itself at (0, 0): Vector2i -> {name, half, o: its centre, y: its height}
	var out := {}
	for t in ALL[place].get("tiles", [[0, 0]]):
		var k := Vector2i(t[0], t[1])
		out[k] = {name = place if k == Vector2i.ZERO else "%s_%d_%d" % [place, k.x, k.y], half = 1200.0 if ALL[place].fjall else 1300.0, o = Vector2(k) * 2400.0, y = 0.0}
	for road: Array in ROADS:
		var at := road.find_custom(func(p: Array) -> bool: return p[0] == place)
		if at < 0: continue
		var from: Array = road[at]
		for i in road.size():
			var p: Array = road[i]
			out[Vector2i(0, at - i)] = {name = p[0], half = p[1], o = Vector2(p[2] - from[2], p[3] - from[3]), y = p[4] - from[4]}
	return out
