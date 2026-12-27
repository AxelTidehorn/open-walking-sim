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

# Roads between places (D-037, Experiment): the real road, square by square and side by side, each row moved to follow it, two abreast where it slants. A piece
# is [data/<name>.json, its key, its half width, its centre x, z and height] in the first one's metres; tools/build_world.py ROAD_AT has the same numbers.
# Whichever of them one starts in is the origin (pieces()).
const ROADS := [
	[["moheda", Vector2i(0, 0), 1300.0, 0.0, 0.0, 0.0],
		["mv01", Vector2i(0, -1), 1290.0, -625.0, -2590.0, 0.0],
		["mv02", Vector2i(0, -2), 1290.0, -650.0, -5170.0, 0.0],
		["mv03", Vector2i(1, -2), 1290.0, 1930.0, -5170.0, 0.0],
		["mv04", Vector2i(0, -3), 1290.0, 2520.0, -7750.0, 0.0],
		["mv05", Vector2i(0, -4), 1290.0, 3685.0, -10330.0, 0.0],
		["mv06", Vector2i(0, -5), 1290.0, 3275.0, -12910.0, 0.0],
		["mv07", Vector2i(0, -6), 1290.0, 1995.0, -15490.0, 0.0],
		["mv08", Vector2i(0, -7), 1290.0, -1075.0, -18070.0, 0.0],
		["mv09", Vector2i(1, -7), 1290.0, 1505.0, -18070.0, 0.0],
		["mv10", Vector2i(0, -8), 1290.0, -3240.0, -20650.0, 0.0],
		["mv11", Vector2i(1, -8), 1290.0, -660.0, -20650.0, 0.0],
		["mv12", Vector2i(0, -9), 1290.0, -3515.0, -23230.0, 0.0],
		["mv13", Vector2i(0, -10), 1290.0, -3775.0, -25810.0, 0.0],
		["mv14", Vector2i(0, -11), 1290.0, -3265.0, -28390.0, 0.0],
		["mv15", Vector2i(0, -12), 1290.0, -3050.0, -30970.0, 0.0],
		["mv16", Vector2i(0, -13), 1290.0, -5305.0, -33550.0, 0.0],
		["mv17", Vector2i(1, -13), 1290.0, -2725.0, -33550.0, 0.0],
		["mv18", Vector2i(0, -14), 1290.0, -5620.0, -36130.0, 0.0],
		["vrigstad", Vector2i(0, -15), 1300.0, -5980.0, -38720.0, 40.2]],
]


# Places by such a road that one does not start in, from OSM: the name on the map and where, in the first one's metres
const NAMES := {Torpsbruk = Vector2(-109, -3318), Lidnäs = Vector2(1827, -7210), "Stora Målen" = Vector2(3108, -8360), Slätthult = Vector2(3799, -11932), Lammhult = Vector2(470, -18189),
	Bodaryd = Vector2(-2659, -21122), Björka = Vector2(-3161, -22514), Föreberg = Vector2(-4014, -25521), Tödjestorp = Vector2(-2863, -31624),
	"Nya Hjälmseryd" = Vector2(-3568, -26522), "Gamla Hjälmseryd" = Vector2(-3651, -33352), Nässja = Vector2(-4827, -34069)}


# Signposts along a road: [kind, x, z a little way out on the arm it points down, text] ("way" blue, "local" white). The names are NVDB's (layer Vagvisning,
# 2026-12-26) for the side roads; along the road itself they say Moheda and Vrigstad, not Alvesta, Växjö and Jönköping, which one cannot get to.
const SIGNPOSTS := {
	moheda = [["way", -14, 254, "Vrigstad"]],
	mv05 = [["way", 419, 795, "Vrigstad"], ["way", 390, 833, "Moheda"]],  # where road 126 comes out on road 30
	mv13 = [["way", 192, -666, "Rörvik"], ["way", 174, -652, "Moheda"], ["way", 176, -678, "Vrigstad"], ["way", -143, 158, "Sandvik"], ["way", -123, 171, "Moheda"], ["way", -124, 136, "Vrigstad"], ["local", 186, -742, "Hjälmseryds kyrka"], ["local", 139, -912, "Rastplats"]],
	vrigstad = [["way", 97, -50, "Moheda"]],
}


static func names(place: String) -> Dictionary:  # the towns and villages along the road the place lies on, seen from it: name -> where
	for road: Array in ROADS:
		var at := road.find_custom(func(p: Array) -> bool: return p[0] == place)
		if at < 0: continue
		var from := Vector2(road[at][3], road[at][4])
		var out := {}
		for n: String in NAMES: out[n] = NAMES[n] - from
		for p: Array in road: if ALL.has(p[0]): out[ALL[p[0]].name] = Vector2(p[3], p[4]) - from
		return out
	return {}


static func by(piece: String, q: Vector2) -> String:  # which town or village a point of a square of map belongs to, "" for none
	if ALL.has(piece): return ALL[piece].name
	for road: Array in ROADS:
		for p: Array in road:
			if p[0] != piece: continue
			var near := {}
			for n: String in NAMES: near[NAMES[n].distance_to(q + Vector2(p[3], p[4]))] = n
			var d: float = near.keys().min()
			return near[d] if d < 1500.0 else ""
	return ""


static func beside(all: Dictionary, k: Vector2i) -> Array:  # the sides of square k where another one lies: [which way, from and to where along it (x or z)], from its centre
	var out := []
	var P: Dictionary = all[k]
	for j: Vector2i in all:
		var Q: Dictionary = all[j]
		var d: Vector2 = Q.o - P.o
		for i in 2:
			var along: float = d[1 - i]
			if j == k or absf(absf(d[i]) - P.half - Q.half) > 1.0 or absf(along) > P.half + Q.half - 1.0: continue
			var s := Vector2.ZERO
			s[i] = signf(d[i])
			out.append([s, along - Q.half, along + Q.half])
	return out


static func pieces(place: String) -> Dictionary:  # every square of map one can get to from the place, itself at (0, 0): Vector2i -> {name, half, o: its centre, y: its height}
	var out := {}
	for t in ALL[place].get("tiles", [[0, 0]]):
		var k := Vector2i(t[0], t[1])
		out[k] = {name = place if k == Vector2i.ZERO else "%s_%d_%d" % [place, k.x, k.y], half = 1200.0 if ALL[place].fjall else 1300.0, o = Vector2(k) * 2400.0, y = 0.0}
	for road: Array in ROADS:
		var at := road.find_custom(func(p: Array) -> bool: return p[0] == place)
		if at < 0: continue
		var from: Array = road[at]
		for p: Array in road: out[p[1] - from[1]] = {name = p[0], half = p[2], o = Vector2(p[3] - from[3], p[4] - from[4]), y = p[5] - from[5]}
	return out
