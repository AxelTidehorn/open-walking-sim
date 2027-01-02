# The places you can start in: one map in data/ each. The origin is the map's centre (tools/build_world.py has the same numbers);
# the sun, the compass and the clock follow it. Status: Experiment; the world model stays a hypothesis, so this is just a table.
# people: roughly how many live there (from memory, not checked against SCB): how well the streets are kept (generator.gd _neglect).
class_name Areas
extends RefCounted

const ORDER := ["moheda", "vrigstad", "jonkoping", "vaxjo", "kalmar", "varnamo", "jokkmokk", "salka"]
const ALL := {
	moheda = {name = "Moheda", sub = "Småland · småstad", lat = 57.00436, lon = 14.57281, people = 2000, haze = 1.0, fjall = false},
	vrigstad = {name = "Vrigstad", sub = "Småland · by", lat = 57.35462, lon = 14.47413, people = 1500, haze = 1.0, fjall = false},
	jonkoping = {name = "Jönköping", sub = "Småland · stad vid Vättern", lat = 57.779, lon = 14.167, people = 100000, haze = 1.0, fjall = false},
	vaxjo = {name = "Växjö", sub = "Småland · stad vid Växjösjön", lat = 56.8804, lon = 14.8054, people = 72000, haze = 1.0, fjall = false},
	kalmar = {name = "Kalmar", sub = "Småland · stad vid Kalmarsund", lat = 56.6625, lon = 16.3590, people = 41000, haze = 1.0, fjall = false},
	varnamo = {name = "Värnamo", sub = "Småland · stad vid Lagan", lat = 57.1850, lon = 14.0410, people = 20000, haze = 1.0, fjall = false},
	jokkmokk = {name = "Jokkmokk", sub = "Norrbotten · småstad", lat = 66.60585, lon = 19.83793, people = 2700, haze = 1.0, fjall = false},
	bracke = {name = "Bräcke", sub = "Jämtland · småort", lat = 62.7515, lon = 15.4200, people = 1400, haze = 1.0, fjall = false},  # held out: built only to test the generator on data it was never tuned on; not in ORDER (the menu)
	salka = {name = "Sälka", sub = "Kungsleden · fjället", lat = 67.9462, lon = 18.2820, haze = 12.0, fjall = true, tiles = [[0, 0], [0, -1]]},  # tiles: data/salka.json, then salka_0_-1.json (2.4 km north, towards Tjäktjapasset)
}

# Roads between places (D-037, D-038, Experiment): stretches of the real road, 1:1 and joined in the forest (tools/road_join.py), square by square, each row moved
# to follow it, two abreast where it slants. A piece is [data/<name>.json, its key, its half width, its centre x, z and height] in the first one's metres;
# tools/road_seams.py ROAD_AT has the same numbers.
# Whichever of them one starts in is the origin (pieces()).
const ROADS := [
	[["moheda", Vector2i(0, 0), 1300.0, 0.0, 0.0, 0.0],
		["mv01", Vector2i(0, -1), 1290.0, -625.0, -2590.0, 0.0],
		["mv02", Vector2i(0, -2), 1290.0, -650.0, -5170.0, 0.0],
		["mv03", Vector2i(1, -2), 1290.0, 1930.0, -5170.0, 0.0],
		["mv04", Vector2i(0, -3), 1290.0, 2520.0, -7750.0, 0.0],
		["mv05", Vector2i(0, -4), 1290.0, 3500.0, -10330.0, 0.0],
		["mv06", Vector2i(0, -5), 1290.0, 1900.0, -12910.0, 0.0],
		["mv07", Vector2i(0, -6), 1290.0, -490.0, -15490.0, 0.0],
		["mv08", Vector2i(1, -6), 1290.0, 2090.0, -15490.0, 0.0],
		["mv09", Vector2i(0, -7), 1290.0, -200.0, -18070.0, 0.0],
		["mv10", Vector2i(0, -8), 1290.0, -50.0, -20650.0, 0.0],
		["vrigstad", Vector2i(0, -9), 1300.0, -100.0, -23240.0, 44.8],
		["vj01", Vector2i(-1, -9), 1290.0, -2690.0, -24150.0, 0.0],
		["vj02", Vector2i(-2, -9), 1290.0, -5270.0, -24150.0, 0.0],
		["vj03", Vector2i(-2, -10), 1290.0, -4800.0, -26730.0, 0.0],
		["vj04", Vector2i(-2, -11), 1290.0, -5330.0, -29310.0, 0.0],
		["vj05", Vector2i(-2, -12), 1290.0, -6440.0, -31890.0, 0.0],
		["vj06", Vector2i(-3, -13), 1290.0, -7420.0, -34470.0, 0.0],
		["vj07", Vector2i(-3, -14), 1290.0, -7690.0, -37050.0, 0.0],
		["vj08", Vector2i(-3, -15), 1290.0, -7690.0, -39630.0, 0.0],
		["vj09", Vector2i(-3, -16), 1290.0, -7600.0, -42210.0, 0.0],
		["jonkoping", Vector2i(-3, -17), 1300.0, -7190.0, -44800.0, 6.7],
		["vx01", Vector2i(0, 1), 1290.0, 1950.0, 2590.0, 0.0],  # the other way, to Växjö
		["vx02", Vector2i(1, 1), 1290.0, 4530.0, 2000.0, 0.0],
		["vx03", Vector2i(2, 1), 1290.0, 7110.0, 1900.0, 0.0],
		["vx04", Vector2i(2, 2), 1290.0, 8200.0, 4480.0, 0.0],
		["vx05", Vector2i(2, 3), 1290.0, 9310.0, 7060.0, 0.0],
		["vx06", Vector2i(2, 4), 1290.0, 9280.0, 9640.0, 0.0],
		["vx07", Vector2i(3, 4), 1290.0, 11860.0, 10230.0, 0.0],
		["vaxjo", Vector2i(4, 4), 1300.0, 14450.0, 10940.0, 4.7],
		["av01", Vector2i(0, 2), 1290.0, 1950.0, 6560.0, 0.0],  # and from Alvesta straight on to Växjö
		["av02", Vector2i(1, 2), 1290.0, 4530.0, 6810.0, 0.0],
		["av03", Vector2i(1, 3), 1290.0, 6700.0, 9390.0, 0.0],
		["av04", Vector2i(0, 3), 1290.0, 1950.0, 9140.0, 0.0],
		["vk01", Vector2i(5, 4), 1290.0, 17040.0, 10710.0, 0.0],  # and on east, to Kalmar
		["vk02", Vector2i(6, 4), 1290.0, 19620.0, 11510.0, 0.0],
		["vk03", Vector2i(7, 5), 1290.0, 22200.0, 12740.0, 0.0],
		["vk04", Vector2i(8, 5), 1290.0, 24780.0, 12920.0, 0.0],
		["vk05", Vector2i(8, 6), 1290.0, 24780.0, 15500.0, 0.0],
		["vk06", Vector2i(8, 7), 1290.0, 24780.0, 18080.0, 0.0],
		["vk07", Vector2i(9, 7), 1290.0, 27360.0, 18160.0, 0.0],
		["vk08", Vector2i(10, 8), 1290.0, 29940.0, 18940.0, 0.0],
		["vk09", Vector2i(11, 8), 1290.0, 32520.0, 19340.0, 0.0],
		["vk10", Vector2i(12, 8), 1290.0, 35100.0, 18490.0, 0.0],
		["vk11", Vector2i(13, 8), 1290.0, 37680.0, 18140.0, 0.0],
		["vk12", Vector2i(13, 7), 1290.0, 37680.0, 15560.0, 0.0],
		["vk13", Vector2i(14, 8), 1290.0, 40260.0, 18570.0, 0.0],
		["vk14", Vector2i(15, 8), 1290.0, 42840.0, 19240.0, 0.0],
		["vk15", Vector2i(16, 8), 1290.0, 45420.0, 19870.0, 0.0],
		["vk16", Vector2i(17, 8), 1290.0, 48000.0, 19350.0, 0.0],
		["kalmar", Vector2i(18, 8), 1300.0, 50590.0, 20290.0, -5.4],
		["vn01", Vector2i(-1, 1), 1290.0, -630.0, 2590.0, 0.0],  # and west, to Värnamo: Alvesta first
		["vn02", Vector2i(-1, 2), 1290.0, -630.0, 5170.0, 0.0],
		["vn03", Vector2i(-1, 3), 1290.0, -630.0, 7750.0, 0.0],
		["vn04", Vector2i(-1, 4), 1290.0, -630.0, 10330.0, 0.0],
		["vn05", Vector2i(-2, 2), 1290.0, -3210.0, 6100.0, 0.0],
		["vn06", Vector2i(-3, 2), 1290.0, -5790.0, 4900.0, -49.8],
		["vn07", Vector2i(-3, 1), 1290.0, -5160.0, 2320.0, -49.8],
		["vn08", Vector2i(-4, 1), 1290.0, -7740.0, 2320.0, -49.8],
		["vn09", Vector2i(-4, 0), 1290.0, -8700.0, -260.0, -49.8],
		["vn10", Vector2i(-5, -1), 1290.0, -9800.0, -2840.0, -49.8],
		["vn11", Vector2i(-5, -2), 1290.0, -9790.0, -5420.0, -49.8],
		["vn12", Vector2i(-6, -2), 1290.0, -12370.0, -5420.0, -49.8],
		["vn13", Vector2i(-6, -3), 1290.0, -12370.0, -8000.0, -49.8],
		["vn14", Vector2i(-7, -3), 1290.0, -14950.0, -8000.0, -49.8],
		["vn15", Vector2i(-7, -4), 1290.0, -14950.0, -10580.0, -49.8],
		["vn16", Vector2i(-8, -4), 1290.0, -17530.0, -10580.0, -49.8],
		["varnamo", Vector2i(-8, -5), 1300.0, -17730.0, -13170.0, -56.4],
		["ve01", Vector2i(-7, -5), 1290.0, -15140.0, -13160.0, -49.8],  # and on north from there, the E4 to Stigamo: Skillingaryd and Vaggeryd
		["ve02", Vector2i(-7, -6), 1290.0, -15140.0, -15740.0, 0.0],
		["ve03", Vector2i(-7, -7), 1290.0, -15080.0, -18320.0, 0.0],
		["ve04", Vector2i(-7, -8), 1290.0, -14830.0, -20900.0, 0.0],
		["ve05", Vector2i(-7, -9), 1290.0, -15130.0, -23480.0, 0.0],
		["ve06", Vector2i(-7, -10), 1290.0, -15030.0, -26060.0, 0.0],
		["ve07", Vector2i(-7, -11), 1290.0, -14530.0, -28640.0, 0.0],
		["ve08", Vector2i(-7, -12), 1290.0, -14140.0, -31220.0, 0.0],
		["ve09", Vector2i(-6, -12), 1290.0, -11560.0, -31220.0, 0.0],
		["ve10", Vector2i(-6, -13), 1290.0, -15160.0, -33800.0, 0.0],
		["ve11", Vector2i(-5, -13), 1290.0, -12580.0, -33800.0, 0.0],
		["ve12", Vector2i(-4, -13), 1290.0, -10000.0, -33800.0, 0.0]],
]


# Places by such a road that one does not start in, from OSM: the name on the map and where, in the first one's metres
const NAMES := {Torpsbruk = Vector2(-109, -3318), Lidnäs = Vector2(1827, -7210), "Stora Målen" = Vector2(3108, -8360), Lammhult = Vector2(1330, -14389), Föreberg = Vector2(-754, -16881), "Nya Hjälmseryd" = Vector2(-308, -17882),
	Svenarum = Vector2(-4448, -27470), Hok = Vector2(-7032, -32740), Odensjö = Vector2(-6668, -36855), Råslätt = Vector2(-8048, -40398), Ljungarum = Vector2(-6418, -42211),
	Sunnanåkra = Vector2(5210, 1774), Ör = Vector2(5989, 1153), Öjaby = Vector2(10380, 8400), Räppe = Vector2(10190, 9995), Bergsnäs = Vector2(11270, 10480),
	Hovmantorp = Vector2(20610, 12708), Lessebo = Vector2(25238, 16226), "Boda glasbruk" = Vector2(27664, 17106), Örsjö = Vector2(31929, 20204), Nybro = Vector2(37928, 17022), Smedby = Vector2(43082, 18399),
	Alvesta = Vector2(-421, 8643), Horda = Vector2(-4626, 3149), Bor = Vector2(-10162, -5171),
	Nederby = Vector2(-14130, -15495), Högabråten = Vector2(-15614, -21011), Skillingaryd = Vector2(-15244, -23621), Vaggeryd = Vector2(-11836, -31260)}


# Signposts along a road: [kind, x, z a little way out on the arm it points down, text] ("way" blue, "local" white). The names are NVDB's (layer Vagvisning,
# 2026-12-26) for the side roads; along the road itself they say Kalmar, Växjö, Moheda, Alvesta, Värnamo, Vrigstad and Jönköping.
const SIGNPOSTS := {
	moheda = [["way", -14, 254, "Vrigstad"], ["way", 24, 276, "Växjö"]],
	mv05 = [["way", 604, 795, "Vrigstad"], ["way", 575, 833, "Moheda"]],  # where road 126 comes out on road 30
	mv09 = [["way", -123, 234, "Rörvik"], ["way", -141, 248, "Moheda"], ["way", -139, 222, "Vrigstad"], ["way", -458, 1058, "Sandvik"], ["way", -438, 1071, "Moheda"], ["way", -439, 1036, "Vrigstad"], ["local", -129, 158, "Hjälmseryds kyrka"], ["local", -176, -12, "Rastplats"]],
	vrigstad = [["way", 97, -50, "Moheda"], ["way", 45, -106, "Jönköping"]],
	vj06 = [["way", -520, -72, "Jönköping"], ["way", -722, -355, "Vrigstad"], ["way", -750, -441, "Värnamo"]],  # Stigamo, where road 30 meets the E4
	vj09 = [["way", -218, -470, "Vrigstad"], ["way", -225, -555, "Jönköping"]],  # Ljungarum, where the motorway meets the town
	jonkoping = [["way", -672, 870, "Vrigstad"], ["way", -414, 165, "Vrigstad"]],
	vx03 = [["way", -765, -708, "Moheda"], ["way", -725, -713, "Växjö"]],  # Ör, where county road 738 meets road 30
	vx06 = [["way", 615, -339, "Växjö"], ["way", 815, -419, "Moheda"], ["way", 590, -650, "Värnamo"]],  # Räppe, where road 30 meets the motorway 25/27
	vx07 = [["way", 116, 770, "Moheda"], ["way", 187, 810, "Växjö"]],  # and where that lets one off into town
	vaxjo = [["way", -1025, 180, "Moheda"], ["way", -399, 148, "Moheda"], ["way", 1112, -8, "Kalmar"]],
	vk01 = [["way", -888, 226, "Kalmar"], ["way", -827, 78, "Växjö"], ["way", -950, 122, "Växjö"], ["way", -965, 221, "Växjö"]],  # the roundabouts where road 25 passes the town
	vk02 = [["way", 8, 370, "Kalmar"], ["way", -36, 330, "Växjö"], ["local", -36, 363, "Hovmantorp"]],
	vk05 = [["way", 448, 780, "Kalmar"], ["way", 441, 732, "Växjö"]],  # Lessebo, where the road turns south
	vk11 = [["local", -1196, 627, "Nybro"]],
	kalmar = [["way", -1212, -119, "Växjö"]],
	vn02 = [["way", 474, 838, "Moheda"], ["way", 416, 842, "Värnamo"], ["way", 360, 1122, "Alvesta"], ["way", 392, 1079, "Växjö"]],  # where road 126 meets 25 and 27
	vn05 = [["way", -679, 790, "Värnamo"], ["way", -572, 836, "Alvesta"]],
	vn11 = [["way", -299, 203, "Värnamo"], ["way", -281, 255, "Växjö"], ["local", -260, 226, "Gällaryd"]],  # Bor
	vn15 = [["way", -586, -171, "Växjö"], ["way", -636, -203, "Värnamo"], ["way", -775, -101, "Jönköping"]],
	vn16 = [["way", 1205, -665, "Värnamo"], ["way", 1080, -842, "Värnamo"], ["way", 1147, -582, "Växjö"]],  # where one turns off road 27 into the town
	ve02 = [["way", -62, 1018, "Jönköping"], ["way", -290, 1055, "Växjö"], ["way", -318, 1100, "Värnamo"]],  # the E4's ways on and off, and so in the next three
	ve05 = [["way", 554, 1316, "Jönköping"], ["way", 379, 1331, "Värnamo"], ["local", 341, 1256, "Skillingaryd"]],
	ve06 = [["way", 251, -312, "Jönköping"], ["way", 78, -193, "Värnamo"], ["local", 38, -214, "Skillingaryd"], ["local", 224, -249, "Skillingaryd"]],
	ve08 = [["way", -220, 447, "Jönköping"], ["way", -401, 495, "Värnamo"], ["local", -173, 483, "Vaggeryd"], ["local", -383, 477, "Vaggeryd"]],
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
