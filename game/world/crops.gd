# Crops (preloaded where used: world/generator.gd, atmosphere.gd, tests)
# What grows on the arable fields (NMD class 3), and how each crop looks through the year (Experiment, 2026-12-20).
# The generator splits a tile's fields into parcels and gives each a crop by pick() from mix() (world/pick.gd draws); the shader (world.gdshader) draws a parcel from
# its crop's state on the day, which apply() puts in the g_crops texture: one column per crop, three rows
#   0: rgb what you see from above, a height / 3 m      1: r bare soil showing, g rows showing, b stubble or cut swaths, a flowers
#   2: r wrapped bales at the field's edge
# The calendar is Småland's (57° N); further north every stage comes later (LAG days a degree). The days and shares are
# approximations from Swedish practice, not data: ley dominates the dairy country of the highland, winter wheat and rape are rarer there.
const NAMES := ["vall", "korn", "havre", "vete", "raps", "majs", "potatis", "vall"]  # two leys: cut ~12 days apart
const LAG := 2.5
# What grows wild (sward.gd), in g_crops after the crops: meadow and pasture, sedge on wetland, reed by the water, young grass with
# fireweed on clear-cuts, and the forest's blueberry and lingonberry. Same keys as CAL; here flowers means flowers or berries showing.
const MEADOW := 8
const SEDGE := 9
const REED := 10
const CLEARING := 11
const BLUEBERRY := 12
const LINGON := 13
const KINDS := 14
const COLUMNS := 16  # g_crops' width (world.gdshader; a kind is coded (k + .5) / COLUMNS)
const SOIL := "#7a573a"
# [day, colour, height m, soil, rows, stubble, flowers, bales]; between keys the state is interpolated, a key a day after another is a step
const CAL := [
	[[1, "#6a6a44", .05, .1, 0, 0, 0, 1], [100, "#6a7040", .05, .1, 0, 0, 0, 1], [101, "#6a7040", .05, .1, 0, 0, 0, 0], [125, "#6a9440", .15, 0, 0, 0, 0, 0],
		[158, "#5e9a38", .45, 0, 0, 0, 0, 0], [159, "#a4ac5c", .08, 0, 0, 1, 0, 1], [172, "#7a9e48", .15, 0, 0, .3, 0, 1], [190, "#609a3a", .35, 0, 0, 0, 0, 1],
		[203, "#5e9238", .4, 0, 0, 0, 0, 1], [204, "#9aa45a", .08, 0, 0, 1, 0, 1], [216, "#6a9640", .15, 0, 0, .2, 0, 1], [265, "#5e8a3a", .25, 0, 0, 0, 0, 1],
		[300, "#6a7a44", .15, 0, 0, 0, 0, 1], [330, "#6a6a44", .08, .1, 0, 0, 0, 1]],
	[[1, SOIL, 0, 1, 0, 0, 0, 0], [110, "#5e4e3a", 0, 1, 0, 0, 0, 0], [118, "#5e4e3a", 0, 1, .3, 0, 0, 0], [135, "#6a9a3a", .05, .7, 1, 0, 0, 0],
		[150, "#6a9e3a", .3, .2, .6, 0, 0, 0], [165, "#76a23e", .55, 0, .3, 0, 0, 0], [185, "#8aa448", .7, 0, .2, 0, 0, 0], [200, "#b4aa58", .75, 0, .2, 0, 0, 0],
		[214, "#cdb868", .75, 0, .2, 0, 0, 0], [215, "#b8a86c", .1, 0, 0, 1, 0, 0], [250, "#9a9064", .1, 0, 0, 1, 0, 0], [251, SOIL, 0, 1, 0, 0, 0, 0]],
	[[1, "#7a7050", .08, .2, 0, 1, 0, 0], [104, "#7a7050", .08, .2, 0, 1, 0, 0], [105, SOIL, 0, 1, 0, 0, 0, 0], [120, "#5e4e3a", 0, 1, .3, 0, 0, 0],
		[140, "#64883c", .05, .7, 1, 0, 0, 0], [158, "#668e3c", .4, .1, .5, 0, 0, 0], [185, "#74923e", .8, 0, .2, 0, 0, 0], [210, "#a8a058", .9, 0, .2, 0, 0, 0],
		[237, "#d0bc78", .9, 0, .2, 0, 0, 0], [238, "#bca870", .1, 0, 0, 1, 0, 0], [300, "#8a8058", .08, .1, 0, 1, 0, 0]],
	[[1, "#5a7040", .08, .5, .6, 0, 0, 0], [90, "#5a7444", .08, .5, .6, 0, 0, 0], [115, "#5e8a3c", .15, .35, .8, 0, 0, 0], [140, "#4e8a34", .45, .05, .3, 0, 0, 0],
		[165, "#5a8e36", .85, 0, .2, 0, 0, 0], [185, "#8a9e44", .95, 0, .2, 0, 0, 0], [205, "#c0a850", .95, 0, .2, 0, 0, 0], [224, "#c8a04c", .95, 0, .2, 0, 0, 0],
		[225, "#b8a468", .1, 0, 0, 1, 0, 0], [244, "#a89a64", .1, 0, 0, 1, 0, 0], [245, SOIL, 0, 1, .3, 0, 0, 0], [270, "#5e7a3e", .04, .7, 1, 0, 0, 0],
		[300, "#5a7440", .08, .5, .6, 0, 0, 0]],
	[[1, "#4a6a3e", .15, .4, .3, 0, 0, 0], [95, "#4a6a3e", .15, .4, .3, 0, 0, 0], [115, "#4e8040", .35, .2, .3, 0, 0, 0], [130, "#6a9a3a", .8, 0, .2, 0, 0, 0],
		[138, "#e2d42c", 1.2, 0, .2, 0, 1, 0], [160, "#d8d03a", 1.3, 0, .2, 0, .8, 0], [170, "#8a9a3a", 1.4, 0, .2, 0, .1, 0], [195, "#6e7a3a", 1.4, 0, .2, 0, 0, 0],
		[209, "#8a7a44", 1.3, 0, .2, 0, 0, 0], [210, "#9a8a5a", .15, 0, 0, 1, 0, 0], [227, "#9a8a5a", .15, 0, 0, 1, 0, 0], [228, SOIL, 0, 1, .3, 0, 0, 0],
		[250, "#5a7a3e", .05, .6, 1, 0, 0, 0], [290, "#4a6e3e", .15, .4, .3, 0, 0, 0]],
	[[1, "#6a6248", .1, .5, 0, .6, 0, 0], [109, "#6a6248", .1, .5, 0, .6, 0, 0], [110, SOIL, 0, 1, 0, 0, 0, 0], [135, SOIL, 0, 1, .4, 0, 0, 0],
		[155, "#6a9a3a", .1, .9, 1, 0, 0, 0], [175, "#5e9438", .6, .6, 1, 0, 0, 0], [195, "#4e8a34", 1.8, .15, .7, 0, 0, 0], [215, "#4a8030", 2.6, 0, .4, 0, 0, 0],
		[250, "#6a8038", 2.6, 0, .4, 0, 0, 0], [284, "#8a8a48", 2.5, 0, .4, 0, 0, 0], [285, "#8a8058", .15, .4, 0, .8, 0, 0]],
	[[1, SOIL, 0, 1, 0, 0, 0, 0], [127, SOIL, 0, 1, 0, 0, 0, 0], [128, SOIL, 0, 1, 1, 0, 0, 0], [155, "#5e8a3a", .1, .8, 1, 0, 0, 0],
		[175, "#4e8236", .45, .3, 1, 0, 0, 0], [190, "#5a8a3e", .5, .1, .8, 0, .4, 0], [215, "#5a7e3a", .5, .1, .8, 0, 0, 0], [235, "#7a7a44", .35, .3, .8, 0, 0, 0],
		[248, "#5a4a34", .2, .6, .8, 0, 0, 0], [258, SOIL, 0, 1, .3, 0, 0, 0], [259, SOIL, 0, 1, 0, 0, 0, 0]],
]
const WILD := [
	[[1, "#8a7e52", .1, 0, 0, 0, 0, 0], [110, "#7e8048", .08, 0, 0, 0, 0, 0], [140, "#64963a", .25, 0, 0, 0, 0, 0], [151, "#649438", .3, 0, 0, 0, 1, 0],
		[186, "#6e9440", .55, 0, 0, 0, 1, 0], [225, "#8a9648", .5, 0, 0, 0, 1, 0], [240, "#8e9048", .4, 0, 0, 0, 0, 0], [290, "#8a8048", .25, 0, 0, 0, 0, 0]],
	[[1, "#9a8858", .2, 0, 0, 0, 0, 0], [120, "#8a8450", .15, 0, 0, 0, 0, 0], [160, "#5a8446", .45, 0, 0, 0, 0, 0], [220, "#6a8844", .55, 0, 0, 0, 0, 0], [275, "#a88a48", .4, 0, 0, 0, 0, 0]],
	[[1, "#b8a470", 1.4, 0, 0, 0, 0, 0], [130, "#a89c68", 1.0, 0, 0, 0, 0, 0], [170, "#6a8a42", 1.3, 0, 0, 0, 0, 0], [220, "#748a46", 1.8, 0, 0, 0, 0, 0], [285, "#bca468", 1.7, 0, 0, 0, 0, 0]],
	[[1, "#8a7650", .15, 0, 0, 0, 0, 0], [125, "#7e7e48", .12, 0, 0, 0, 0, 0], [160, "#5e8e38", .5, 0, 0, 0, 0, 0], [186, "#649038", .8, 0, 0, 0, 1, 0],
		[225, "#72883c", .85, 0, 0, 0, 1, 0], [250, "#9a7038", .7, 0, 0, 0, 0, 0], [300, "#8a6a40", .35, 0, 0, 0, 0, 0]],
	[[1, "#5a4a34", .2, 0, 0, 0, 0, 0], [125, "#5e5236", .2, 0, 0, 0, 0, 0], [145, "#6a9a34", .24, 0, 0, 0, 0, 0], [190, "#527e30", .3, 0, 0, 0, 0, 0],
		[191, "#527e30", .3, 0, 0, 0, 1, 0], [240, "#5a7a30", .3, 0, 0, 0, 1, 0], [241, "#6a7a30", .3, 0, 0, 0, 0, 0], [262, "#a85a2c", .26, 0, 0, 0, 0, 0], [295, "#5a4a34", .2, 0, 0, 0, 0, 0]],
	[[1, "#2c4a2a", .14, 0, 0, 0, 0, 0], [150, "#3a6230", .16, 0, 0, 0, 0, 0], [219, "#34582c", .17, 0, 0, 0, 0, 0], [220, "#34582c", .17, 0, 0, 0, 1, 0],
		[290, "#305230", .16, 0, 0, 0, 1, 0], [291, "#2c4a2a", .15, 0, 0, 0, 0, 0]],
]
static var _sent := Vector2(-1, -1)


static func cal(k: int) -> Array: return WILD[k - MEADOW] if k >= MEADOW else CAL[0 if k == 7 else k]


static func day_at(k: int, day: int, lat: float) -> float:  # the calendar day this crop is at on a day of the year here
	return fposmod(day - (lat - 57.0) * LAG - (12.0 if k == 7 else 0.0) - 1.0, 365.0) + 1.0


static func state(k: int, day: int, lat: float) -> Array:  # [Color, height, soil, rows, stubble, flowers, bales]
	var c := cal(k)
	var d := day_at(k, day, lat)
	var a: Array = c[c.size() - 1]
	var b: Array = c[0]
	var da: float = a[0] - 365.0
	var db: float = b[0]
	for i in c.size():
		if c[i][0] > d:
			b = c[i]
			db = b[0]
			if i > 0:
				a = c[i - 1]
				da = a[0]
			break
		if i == c.size() - 1:
			a = c[i]
			da = a[0]
			b = c[0]
			db = b[0] + 365.0
	var t := clampf((d - da) / maxf(db - da, .001), 0, 1)
	var out := [Color(a[1]).lerp(Color(b[1]), t)]
	for j in range(2, 7): out.append(lerpf(a[j], b[j], t))
	out.append(float(a[7]) if t < 1.0 else float(b[7]))  # bales are there or not
	return out


static func mix(lat: float) -> PackedFloat32Array:  # each crop's share of the arable land here (NAMES order, sums to 1)
	if lat < 60.0: return PackedFloat32Array([.3, .14, .1, .07, .04, .05, .04, .26])  # the South Swedish highland: dairy, so mostly ley
	return PackedFloat32Array([.4, .15, .03, 0, 0, 0, .06, .36])  # Norrland: ley, barley, a little oats and potatoes


static func pick(u: float, lat: float) -> int:  # the crop for a parcel whose draw (Pick) is u in [0, 1): by the shares here
	var w := mix(lat)
	for k in w.size():
		if u < w[k]: return k
		u -= w[k]
	for k in range(w.size() - 1, -1, -1): if w[k] > 0: return k  # rounding past the last share
	return 0


static func image(day: int, lat: float) -> Image:
	var img := Image.create(COLUMNS, 3, false, Image.FORMAT_RGBA8)
	for k in KINDS:
		var s := state(k, day, lat)
		var c: Color = s[0]
		img.set_pixel(k, 0, Color(c.r, c.g, c.b, s[1] / 3.0))
		img.set_pixel(k, 1, Color(s[2], s[3], s[4], s[5]))
		img.set_pixel(k, 2, Color(s[6], 0, 0, 1))
	return img


static func apply(day: int, lat: float) -> void:  # g_crops for this day; only when the day or place changed
	if _sent == Vector2(day, lat): return
	_sent = Vector2(day, lat)
	RenderingServer.global_shader_parameter_set("g_crops", ImageTexture.create_from_image(image(day, lat)))
