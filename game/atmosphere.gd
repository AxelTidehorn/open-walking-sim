# The atmosphere and the look: sun path, the five looks blended by sun height and cloud cover, seasons, the game clock and the weather.
# Pushes the result to the shader globals, the post pass and the sun light. It knows nothing about lamps, windows, the camera or the HUD;
# main.gd reads `lit`, `lamp_i`, `win` and `scene_ev` for those. shortcut: `state` is main.gd's dictionary, shared by reference
# (hour, cover, season and the display toggles); the first seven are the walk's conditions (main.gd FRESH).
class_name Atmosphere
extends RefCounted

# The five looks, keyed by the sun's height (look()): night, blue hour, golden hour, midday; overcast is weather and blends in by cloud cover.
const TOD := [
	{name = "Gyllene timme", ev = 12, sun = [1.3, .88, .56], sun_i = 1.0, amb = [.6, .57, .68], gnd = [.3, .24, .18], fog = "#c9a98e", fog_d = 380.0,
	 top = "#46639c", hor = "#efb47e", lamp_i = 0.0, stars = 0.0, rays = .75, srays = 1.2, halo = 1.0, win = .1,
	 pal = [["#1e2236", "#3a3a58", "#5e5674", "#8a7488"], ["#2e3a2a", "#4e5e34", "#7a8240", "#b0a85a"],
			["#5a3026", "#9a4a32", "#d07a44", "#f0aa5a", "#ffd890", "#fff4d8"], ["#5a6a90", "#8aa0c0"], ["#8a6a7c", "#c08a84"], ["#40462e", "#62663e", "#867c58", "#ac9470"]]},
	{name = "Mitt på dagen", ev = 15, sun = [1.25, 1.08, .74], sun_i = 1.0, amb = [.6, .66, .76], gnd = [.25, .25, .2], fog = "#a2bfdc", fog_d = 620.0,
	 top = "#2c64c0", hor = "#98c0e8", lamp_i = 0.0, stars = 0.0, rays = .25, srays = .5, halo = .6, win = 0.0,  # clear summer day: deep blue sky, yellow sun
	 pal = [["#1e2630", "#34404c", "#566270", "#7e8a96", "#aab4bc", "#dfe4e6"], ["#26361e", "#3e5428", "#62763a", "#94a058", "#c4c068"],
			["#5a3428", "#8a4c38", "#b88a5c", "#e0c08a", "#f6e2a0"], ["#24509c", "#2c64c0", "#4e82d0", "#78a4dc", "#a6c6ec"], ["#45542e", "#68783f", "#8a9658", "#acb478"], ["#64261e", "#8c3426"], ["#62666a", "#828688", "#a2a4a2"]]},
	{name = "Mulet", ev = 12, sun = [0, 0, 0], sun_i = 0.0, amb = [.86, .88, .9], gnd = [.2, .2, .2], fog = "#9aa2a8", fog_d = 260.0,
	 top = "#868e95", hor = "#babebe", lamp_i = 0.0, stars = 0.0, rays = 0.0, srays = 0.0, halo = 0.0, win = .06,
	 pal = [["#22262a", "#383e44", "#525a60", "#6e767c", "#8e9498", "#b4b8ba", "#d6d8d8"], ["#2a3428", "#40503a", "#5c6c50", "#82904e"], ["#4e3632", "#764a40", "#a08060"],
			["#6a2e28", "#8e4034"], ["#7a6434", "#a68c4a", "#c8b270", "#e0d09a"], ["#3c5068", "#587290", "#8098b0"]]},
	{name = "Blå timme", ev = 9, sun = [0, 0, 0], sun_i = 0.0, amb = [.3, .34, .56], gnd = [.1, .1, .14], fog = "#4c5272", fog_d = 300.0,
	 top = "#1e2a50", hor = "#8c7a98", lamp_i = 1.3, stars = .3, rays = 0.0, srays = 0.0, halo = 1.0, win = .5,
	 pal = [["#161a30", "#262a4a", "#3a3e66", "#565a84", "#7a7ca4", "#a8a4c4"], ["#1e2a2e", "#344440"],
			["#4a2e3e", "#7a4450", "#b06a60", "#e0a078"], ["#d8b070", "#f4dca4", "#fff4dc"], ["#a83838", "#f07a64"], ["#1e2a48", "#34487a", "#5a70a0"], ["#4a2a14", "#8a4a1e", "#c8742a", "#f0a040", "#ffd088"]]},
	{name = "Natt", ev = 4, sun = [0, 0, 0], sun_i = 0.0, amb = [.15, .19, .29], gnd = [.05, .05, .07], fog = "#2c3a4c", fog_d = 230.0,
	 top = "#121a28", hor = "#36465c", lamp_i = 1.8, stars = .6, rays = 0.0, srays = 0.0, halo = 1.0, win = .38,
	 pal = [["#141a24", "#243044", "#3a4a5e", "#5a6c80", "#8a9aa8", "#c8d0d4"], ["#1c2a24", "#34463a"], ["#3a2a2a", "#6a3e36"],
			["#7a6448", "#c8a46c", "#f0d8a0", "#fff6e0"], ["#a83c3c", "#f07a64"], ["#1e2a48", "#34487a", "#5a70a0"], ["#24221f", "#3e3a34"], ["#4a2a14", "#8a4a1e", "#c8742a", "#f0a040", "#ffd088"]]},
]
const BROWN := ["#3a2a20", "#5e4430", "#8a6a48"]
const METAL := ["#5a80b0", "#88b0dc"]  # light blue sheet metal (industrial halls); without it the palette greys them
const PEAT := ["#262628", "#3a3a40", "#5a5c64"]  # brown-blue river water: without it lit brown water falls on the grass ramp
const ALPINE := ["#3c4a2e", "#55603a", "#6e7646", "#86804c"]  # heath in shade: without it a shaded green slope snaps to the grey ramp
const GRANITE := ["#4a4e52", "#6c7074", "#8e9296", "#b4b8ba"]  # grey rock and boulders on the fjäll; without it the palette turns them green
const SNOWR := ["#b8bcc4", "#e4e8ee"]
# leaf / litter: falling leaves and leaves on the ground (0..1; the fjäll has only dwarf birch, so main.gd scales them down there)
# dn: days earlier (-) or later (+) on the fjäll, where autumn comes in early September and the snow goes in late May; fgrass/fgm/fsnow: the fjäll's own look of the season
const Crops := preload("res://world/crops.gd")
const SEASONS := [
	{name = "Sommar", heat = 0, dirt = 0.35, day = 186},
	{name = "Sensommar", heat = 0, dirt = 0.4, leaf = 0.1, litter = 0.1, day = 232, dn = -17, fgrass = "#a8984a", fgm = .5, grass = "#a09a48", gm = .35, la = "#b4a040", lb = "#6a7a2a", lm = .3, ramps = [["#6a6a2a", "#9a9640", "#c8b85a"]]},
	{name = "Höst", heat = 0.3, dirt = 0.55, leaf = 1.0, litter = 0.6, day = 274, dn = -22, fgrass = "#946a42", fgm = .6, grass = "#ac8a3a", gm = .65, la = "#e0782a", lb = "#d4a634", lm = 1.0, ramps = [["#5a2a16", "#8a4a22", "#b0702c", "#d0702c", "#f0a040", "#f8d070"]]},
	{name = "Senhöst", heat = 0.6, dirt = 0.7, leaf = 0.5, litter = 1.0, day = 305, dn = -30, fgrass = "#8a6240", fgm = .85, grass = "#7a6a46", gm = .7, la = "#8a5a30", lb = "#6a4a2c", lm = 1.0, bare = .55, ramps = [BROWN]},
	{name = "Första snön", heat = 0.9, dirt = 0.85, leaf = 0.1, litter = 0.4, day = 329, dn = -36, fsnow = .6, grass = "#6a5e44", gm = .7, la = "#6a4a2c", lb = "#5a4434", lm = 1.0, bare = .9, snow = .4, fall = .35, ramps = [BROWN, SNOWR]},
	{name = "Vinter", heat = 1.0, dirt = 1.0, day = 20, grass = "#6a5e44", gm = .7, bare = 1.0, snow = 1.0, fall = .5, ramps = [["#9aa0ac", "#c4c8d0", "#eef0f4"]]},
	{name = "Snösmältning", heat = 0.8, dirt = 1.0, day = 84, dn = 51, fsnow = .55, grass = "#6a5e40", gm = .75, bare = 1.0, snow = .3, wet = .45, ramps = [["#42301c", "#66502c"], SNOWR]},
	{name = "Vår", heat = 0.5, dirt = 0.8, day = 115, dn = 35, fsnow = .4, grass = "#7a6a44", gm = .65, la = "#8aa040", lb = "#6a7a3a", lm = .3, bare = .8, ramps = [["#4a3a22", "#6e5a34", "#94804c"]]},
	{name = "Försommar", heat = 0, dirt = 0.4, day = 156, dn = 14, fsnow = .1, grass = "#6a9a3a", gm = .3, la = "#7aa83c", lb = "#94b84a", lm = .5, ramps = [["#3a5a24", "#5e8a34", "#86ac4e"], ["#b4a42a", "#e4d03a"]]},  # second ramp: rape in flower (crops.gd)
]
static func day_of(i: int, high := fjall) -> int: return SEASONS[i].day + (SEASONS[i].get("dn", 0) if high else 0)
static func season_on(day: int, high := fjall) -> int:  # the look whose own day is nearest, the year round: its name, and rain or snow. What is seen glides between the looks (season_look)
	var best := 0
	for i in SEASONS.size(): if absi(wrapi(day - day_of(i, high), -182, 183)) < absi(wrapi(day - day_of(best, high), -182, 183)): best = i
	return best
static func _own(i: int, high: bool) -> Dictionary:  # a season's look on its own day, the fjäll's own figures in their place
	var o: Dictionary = SEASONS[i].duplicate()
	for k in ["grass", "gm", "snow"]: if high and o.has("f" + k): o[k] = o["f" + k]
	o.hot = 0.0 if o.heat > 0 else 1.0 if i == 0 else .6  # the ground wavers on a clear midday (post.gdshader)
	return o


# The look of a day: between the seasons' own days it glides from the one to the next, slowest near each, a small step every midnight.
# A colour only one of them has is that one's (its amount, gm or lm, fades). Both palettes' ramps are kept on the way.
static func season_look(day: int, high := fjall) -> Dictionary:
	if _look_of == [day, high]: return _look
	var a := 0
	var b := 0
	for i in SEASONS.size():
		if posmod(day - day_of(i, high), 365) < posmod(day - day_of(a, high), 365): a = i
		if posmod(day_of(i, high) - day - 1, 365) < posmod(day_of(b, high) - day - 1, 365): b = i
	var A := _own(a, high)
	var B := _own(b, high)
	var since := posmod(day - day_of(a, high), 365)
	var w := smoothstep(0.0, 1.0, since / float(since + posmod(day_of(b, high) - day - 1, 365) + 1))
	if w > 0.0:
		for k in ["heat", "hot", "dirt", "leaf", "litter", "gm", "lm", "bare", "snow", "wet"]: A[k] = lerpf(A.get(k, 0.0), B.get(k, 0.0), w)
		for k in ["grass", "la", "lb"]: if B.has(k): A[k] = Color(A.get(k, B[k])).lerp(Color(B[k]), w)
		var near: Array = A.get("ramps", [])
		var far: Array = B.get("ramps", []).filter(func(r: Array) -> bool: return not r in near)
		A.ramps = near + far if w < .5 else far + near  # when they do not all fit, the last lose their midpoints
	_look_of = [day, high]
	_look = A
	return A
static var _look_of := []
static var _look := {}
static var lat := 57.00436  # the map origin (tools/build_world.py, areas.gd): Moheda until the world says otherwise; the map has north at -z
static var lon := 14.57281
static var fjall := false  # which closing ramps the palette takes: sheet metal for Moheda's halls, granite for the fjäll
static var haze_k := 1.0  # the air's clearness: Moheda 1, the fjäll several times that (areas.gd)
const SUN_K := .75  # the sun's strength on surfaces, of the look's own (the looks were tuned for a sun that overwhelms; 1 is as before)
const GLARE_K := .25  # and of its glare in the post pass: shafts, halo, and the sky, haze and mist round the disc
const RATE := 20.0  # game seconds per real second: an hour passes in three minutes; the camera's slow-time button makes it 1
const MONTHS := ["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december"]
const NP := 88
const LAMP_COL := Color(1, .6, .26)  # high-pressure sodium, about 2000 K (04 used a cream 1, .84, .58)

var state: Dictionary
var post: ShaderMaterial
var sun: DirectionalLight3D
var scene_ev := 9.0  # the look's EV, for the camera's light meter
var fall := 0.0  # snowfall 0..1 now (the season's strength x precipitation); main.gd hands it to the Snow node
var rain := 0.0  # rainfall 0..1 now, drawn by the same node as streaks
const WET_IN := 600.0  # game seconds: the ground soaks in ~10 min of rain (state.moist)
const SOAK_IN := 14400.0  # the ditches fill over some hours of rain (state.soak)
const SOAK_OUT := 130000.0  # and empty over a day and a half
const DRY := 7200.0  # and dries in ~2 h under a grey sky, ~4x faster in sun and wind
var lit := false  # blended looks give a trace of lamp light long before dusk; lights and windows only from a visible amount
var lamp_i := 0.0  # lamp light strength in the current look
var win := 0.0  # share of lit windows in the current look
var target := .3  # weather: cover drifts toward target; clouds drift with the wind
var precip_to := 0.0  # rain or snow (state.precip) drifts toward this; it only comes with a heavy sky
var spell := 0.0  # the weather's rain or snow, as strong as its kind (RAINS); showers come and go within it
var burst := 0.0  # game seconds to a shower's start or end
var drop := .5  # the kind of rain's drop size now (RAINS), for snow.gd
var fog_to := 0.0  # fog (state.fog) drifts toward this
var next := 1800.0  # game seconds until the sky shifts within its phase
var phase := 0  # where in the weather's course we are (PHASES)
var kind := 1  # and its rain (RAINS); state.rain_kind is what falls now
var left := 0.0  # game seconds of the phase
var flash := 0.0  # sheet lightning in the shower cloud, 0..1; and the thunder after it (build 44, Experiment)
var flash_at := 0.0  # where along the cloud, radians off its middle
var bolt := 15.0  # real seconds to the next
var rumbles: Array = []  # [real seconds until it is heard, how loud 0..1]
var lrng := RandomNumberGenerator.new()  # its own dice, so the weather's do not move
var bank := 0.0  # the shower cloud in the distance: 1 towering upwind, on its way .. -1 downwind, drawing off (build 41, Experiment)
var dry := 1e6  # game seconds since it rained
# The one wind (#56): metres a second over the place's x (east) and z (south), pointing where it blows to. Clouds, rain, snow, leaves, motes, smoke, crowns,
# crops and the sound all take it from here. `wind` eases toward `wind_to` in game time (step); what it carries is summed in real time (blow), as the rain falls,
# since time x wind would throw every drop sideways each time the wind turned.
var wind := Vector2(6, 2)
var wind_to := Vector2(6, 2)
var gust := .5  # 0 a lull .. 1 a gust: the crowns lean and the sound swells together
var drift_x := 0.0  # metres the wind has blown since the start, wrapped at DRIFT_WRAP; not a Vector2, whose 32 bits lose a frame's step far out
var drift_z := 0.0
var sway := 0.0  # the crowns' swing, 0..TAU
var blown := 0.0
const DRIFT_WRAP := 83200.0  # a whole number of the shaders' boxes (32, 26 and 12 m) at their shares of the wind, so nothing jumps
# northern lights (Experiment): now and then, unannounced, on dark nights in the north; its own dice, so the weather's do not move
var aurora := 0.0
var aurora_to := 0.0
var aurora_next := 0.0  # game seconds until it comes or goes
var arng := RandomNumberGenerator.new()
var off := Vector2.ZERO  # metres the clouds have gone
var haze := 0.0
var wrng := RandomNumberGenerator.new()


func _init(state_: Dictionary, post_: ShaderMaterial, sun_: DirectionalLight3D) -> void:
	state = state_
	arng.randomize()
	lrng.randomize()
	post = post_
	sun = sun_


func palette(ramps: Array) -> PackedVector3Array:  # one midpoint between neighbours, as in 04
	var n := 0
	for r in ramps: n += r.size() * 2 - 1
	var skip := ramps.size()  # too long (fjäll looks stack many ramps): the last ramps give up their midpoints until it fits
	while n > NP and skip > 0:
		skip -= 1
		n -= ramps[skip].size() - 1
	var out := PackedVector3Array()
	for k in ramps.size():
		var r: Array = ramps[k]
		for i in r.size():
			var c := Color(r[i])
			if i and k < skip: out.append(_v(Color(r[i - 1]).lerp(c, .5)))
			out.append(_v(c))
	assert(out.size() <= NP, "palette too long")
	while out.size() < NP: out.append(out[0])
	return out


func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)
func _a(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])


# the sun's height and compass bearing in degrees for a day of the year and a local clock hour at the map's origin (NOAA's approximation)
static func sun_pos(day: int, hour: float) -> Vector2:
	var tz := 2.0 if day >= 87 and day < 301 else 1.0  # summer time from the end of March to the end of October
	var g := TAU / 365.0 * (day - 1 + (hour - 12) / 24.0)
	var eqt := 229.18 * (.000075 + .001868 * cos(g) - .032077 * sin(g) - .014615 * cos(2 * g) - .040849 * sin(2 * g))
	var decl := .006918 - .399912 * cos(g) + .070257 * sin(g) - .006758 * cos(2 * g) + .000907 * sin(2 * g) - .002697 * cos(3 * g) + .00148 * sin(3 * g)
	var ha := deg_to_rad((hour * 60 + eqt + 4 * lon - 60 * tz) / 4 - 180)
	var la := deg_to_rad(lat)
	var el := asin(clampf(sin(la) * sin(decl) + cos(la) * cos(decl) * cos(ha), -1, 1))
	var az := atan2(sin(ha), cos(ha) * sin(la) - tan(decl) * cos(la)) + PI
	return Vector2(rad_to_deg(el), fposmod(rad_to_deg(az), 360))

# The stars and the moon as the sky shows them (Experiment). `m` takes a direction in the celestial frame (x to the vernal equinox, z to the pole) to the game's world
# (x east, -z north, y up) when read as `m.transposed() * e`; the post shader uses its inverse, `m * world`, to find which star lies in a view direction.
# `moon`: the moon's direction in the world, `phase`: 0 new .. .5 full. Circular orbits, no parallax: good to about a degree, which is plenty for a picture.
static func celestial(day: int, hour: float) -> Dictionary:
	var tz := 2.0 if day >= 87 and day < 301 else 1.0
	var g := TAU / 365.0 * (day - 1 + (hour - 12) / 24.0)
	var eqt := 229.18 * (.000075 + .001868 * cos(g) - .032077 * sin(g) - .014615 * cos(2 * g) - .040849 * sin(2 * g))
	var ha := deg_to_rad((hour * 60 + eqt + 4 * lon - 60 * tz) / 4 - 180)  # the sun's hour angle
	var eps := deg_to_rad(23.44)
	var ls := TAU * (day - 80 + (hour - tz) / 24.0) / 365.25 + .0334 * sin(TAU * (day - 4) / 365.25)  # the sun's ecliptic longitude
	var ra_s := atan2(cos(eps) * sin(ls), cos(ls))
	var lst := ha + ra_s  # local sidereal time
	var phi := deg_to_rad(lat)
	var cl := cos(lst)
	var sl := sin(lst)
	var rows := [Vector3(-sl, cl, 0), Vector3(cos(phi) * cl, cos(phi) * sl, sin(phi)), Vector3(sin(phi) * cl, sin(phi) * sl, -cos(phi))]
	var m := Basis(rows[0], rows[1], rows[2])  # its columns are the rows of the matrix that takes celestial to world: this is that matrix transposed
	var jd := 2461041.5 + (day - 1) + (hour - tz) / 24.0  # 2026
	var age := fposmod(jd - 2451550.26, 29.530588)
	var lm := ls + TAU * age / 29.530588
	var bm := deg_to_rad(5.1) * sin(TAU * (jd - 2451550.26) / 27.2122)  # the orbit leans 5 degrees to the ecliptic
	var e := Vector3(cos(bm) * cos(lm), cos(bm) * sin(lm) * cos(eps) - sin(bm) * sin(eps), cos(bm) * sin(lm) * sin(eps) + sin(bm) * cos(eps))
	return {m = m, moon = m.transposed() * e, phase = age / 29.530588, sun = m.transposed() * Vector3(cos(ls), cos(eps) * sin(ls), sin(eps) * sin(ls))}


# a look for a sun height and cloud cover: the presets blended (numbers and colours mix; palettes dither over in post.gdshader)
func look(el: float, cover: float) -> Dictionary:
	var w := [0.0, 0.0, 0.0, 0.0, 0.0]
	var keys := [[-12.0, 4], [-5.0, 3], [4.0, 0], [30.0, 1]]  # [sun height, look]: night, blue hour, golden hour, midday
	if el <= keys[0][0]: w[4] = 1.0
	elif el >= keys[-1][0]: w[1] = 1.0
	else:
		for i in keys.size() - 1:
			if el < keys[i + 1][0]:
				var t: float = (el - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
				w[keys[i][1]] += 1 - t
				w[keys[i + 1][1]] += t
				break
	var m := smoothstep(.55, .95, cover) * smoothstep(-8.0, 2.0, el)  # overcast takes over by day
	for i in 5: w[i] *= 1 - m
	w[2] += m
	var T := {}
	for k in TOD[0]:
		if k == "name" or k == "pal": continue
		var v = null
		for i in 5:
			if w[i] == 0.0: continue
			var x = TOD[i][k]
			if x is String: x = Color(x)
			elif x is Array: x = _a(x)
			v = x * w[i] if v == null else v + x * w[i]
		T[k] = [v.x, v.y, v.z] if v is Vector3 else v
	var order := [0, 1, 2, 3, 4]
	order.sort_custom(func(a: int, b: int) -> bool: return w[a] > w[b])
	T.pal = TOD[order[0]].pal
	T.pal2 = TOD[order[1]].pal
	T.pal_w = w[order[1]] / maxf(w[order[0]] + w[order[1]], 1e-5)
	return T


# the kinds of rain, and of snow in a cold season: how hard, how big the drops (snow.gdshader), and whether it comes in showers
const RAINS := [
	{name = "Duggregn", snow = "Lätt snöfall", precip = .45, drop = 0.0},  # fine and dense, drifting: more a wet mist than drops
	{name = "Regn", snow = "Snöfall", precip = .8, drop = .5},
	{name = "Regnskurar", snow = "Snöbyar", precip = 1.0, drop = .8, shower = true},  # bursts of 5-20 min under a broken sky
	{name = "Skyfall", snow = "Yrsnö", precip = 1.0, drop = 1.0},  # big drops in long streaks, slanting in the wind; the view closes in
]
# the weathers, as the U key steps through them: cloud cover, rain or snow, fog, kind of rain (RAINS; -1: none, or the plain one)
const WEATHERS := [[.05, 0.0, 0.0, -1], [.35, 0.0, 0.0, -1], [.6, 0.0, 0.0, -1], [.9, 0.0, 0.0, -1], [.9, .45, 0.0, 0], [.95, .8, 0.0, 1], [.7, 1.0, 0.0, 2],
	[1.0, 1.0, 0.0, 3], [.05, 1.0, 0.0, 1], [.35, 1.0, 0.0, 1], [.5, 0.0, 1.0, -1], [.05, 0.0, 0.0, -1], [.55, 0.0, 0.0, 2]]  # last: a high that has lasted, hot or bitter; a shower on its way
const WEATHER_NAMES := ["Klart", "Halvklart", "Molnigt", "Mulet", "%s", "%s", "%s", "%s", "%s, klart", "%s, halvklart", "Dimma", "Klart", "Skur på väg"]  # %s: the kind of rain or snow


static func cold(season: int) -> bool: return SEASONS[season].has("fall")  # seasons whose precipitation falls as snow


func weather_index() -> int:  # the entry of WEATHERS nearest to the sky now
	var best := 0
	var bd := INF
	for i in WEATHERS.size():
		var w: Array = WEATHERS[i]
		var d := absf(state.cover - w[0]) + 2.0 * absf(state.precip - w[1]) + 2.0 * absf(state.fog - w[2])
		if w[3] >= 0 and spell > 0.0 and w[3] != state.get("rain_kind", 1): d += 1.0
		if i == LONG_HIGH: d += -.01 if absf(state.get("odd", 0.0)) > .9 * absf(high_odd()) and absf(high_odd()) > 6.0 else 9.0
		if i == BREWING: d += -1.1 if bank > .5 else 9.0
		if d < bd:
			bd = d
			best = i
	return best


# The air's temperature (build 40, Experiment): the date's own by latitude, warmer by day and under a clear sky, and `odd`, the degrees a high has added
# (state.odd: it builds over a day or two, up in summer and down in winter, and goes with the clouds). shortcut: rough normals, not a climate table
const LONG_HIGH := 11  # in WEATHERS
const BREWING := 12
static func normal(day: int, latitude: float, high := fjall) -> float:  # the day and night mean: about -2..17 in Smaland, -15..15 in Jokkmokk
	var north := clampf((latitude - 57.0) / 9.6, 0.0, 1.0)
	return lerpf(7.0, 0.0, north) - (2.0 if high else 0.0) + (9.5 if not high else 6.0) * (1.0 + (.5 if not high else .8) * north) * cos(TAU * (day - 205) / 365.0)


func high_odd() -> float:  # what a lasting high adds on this date: about +9 at midsummer, -14 in midwinter, little between
	var y := cos(TAU * (today() - 200) / 365.0)
	return 9.0 * smoothstep(.2, .8, y) - 14.0 * smoothstep(.35, .85, -y)


func temp() -> float:
	var clear: float = 1.0 - .75 * state.cover
	var y := cos(TAU * (today() - 172) / 365.0)
	var t: float = normal(today(), lat) + state.get("odd", 0.0) + clear * lerpf(1.5, 5.5, .5 + .5 * y) * cos(TAU * (state.hour - 15.0) / 24.0)
	if state.precip > .1: t = minf(t, 1.0) if cold(state.season) else maxf(t, 2.0)  # it has to agree with what falls
	return t


func dusty() -> float:  # 0..1: a hot dry day, white light, the air full of dust and pollen
	return smoothstep(22.0, 29.0, temp()) * smoothstep(-2.0, 8.0, sun_pos(today(), state.hour).x) * smoothstep(0.0, 86400.0, dry) * (1.0 - smoothstep(.4, .8, state.cover)) * (1.0 - state.fog) * (1.0 - clampf(state.precip * 4.0, 0.0, 1.0))


func ditches(S: Dictionary) -> float:  # water in the ditches, 0..1: the ground's own over the year (high in March, none in late summer), what it has rained, and snowmelt
	var year := .32 + .32 * cos(TAU * (today() - 70) / 365.0)
	return clampf(year * (1.0 - state.get("parch", 0.0)) + .75 * float(state.get("soak", 0.0)) + .5 * float(S.get("wet", 0.0)), 0.0, 1.0)


func road_dust(S: Dictionary) -> float:  # 0..1: how readily a gravel road gives up its dust: none wet, frozen or under snow, most on a hot dry day
	if float(S.get("snow", 0.0)) > .02: return 0.0
	return lerpf(.6, 1.0, dusty()) * (1.0 - clampf(state.get("moist", 0.0) * 4.0, 0.0, 1.0)) * (1.0 - clampf(state.precip * 6.0, 0.0, 1.0)) * (1.0 - smoothstep(.5, .8, float(S.get("heat", 0.0))))


func bitter() -> float:  # 0..1: hard dry cold, day and night
	return smoothstep(-7.0, -17.0, temp()) * (1.0 - .5 * smoothstep(.5, .9, state.cover)) * (1.0 - state.fog)


func washed() -> float:  # 0..1: the air rain has just rinsed, for an hour or two
	return (1.0 - smoothstep(1800.0, 7200.0, dry)) * (1.0 - clampf(state.precip * 4.0, 0.0, 1.0)) * (1.0 - state.fog)


func dripping() -> float:  # 0..1: water still running off roofs and leaves after rain; full for ten minutes on the game's clock, over after an hour and a half
	if cold(state.season): return 0.0
	return clampf(state.get("moist", 0.0) * 1.3, 0.0, 1.0) * (1.0 - smoothstep(600.0, 5400.0, dry)) * clampf(1.0 - state.precip * 1.5, 0.0, 1.0)


func dawn_mist() -> float:  # 0..1: the morning's mist (haze) or a fog, from first light until the sun is well up
	var sun := sun_pos(today(), state.hour).x
	if state.hour > 11.0 or state.precip > .1: return 0.0
	return clampf(maxf(haze / .45, state.fog * 1.4), 0.0, 1.0) * smoothstep(-7.0, -4.0, sun) * (1.0 - smoothstep(12.0, 18.0, sun))


func hoppers() -> float:  # 0..1: grasshoppers, July to September, on warm dry days until the sun is down
	var d := today()
	return smoothstep(180.0, 198.0, d) * (1.0 - smoothstep(255.0, 275.0, d)) * smoothstep(16.0, 23.0, temp()) * smoothstep(-2.0, 8.0, sun_pos(d, state.hour).x) * (1.0 - smoothstep(.05, .3, state.get("moist", 0.0))) * (1.0 - clampf(state.precip * 4.0, 0.0, 1.0)) * (0.0 if fjall else 1.0)


func thundery() -> float:  # 0..1: a shower near enough to thunder, in warmth over the ordinary for a summer's day, so that most showers only rain: a rumble far off while it comes, loudest in its rain
	if cold(state.season) or fjall: return 0.0
	var here: float = clampf(state.precip * 1.5, 0.0, 1.0) if spell > 0.0 and state.get("rain_kind", 1) >= 2 else 0.0
	return smoothstep(16.0, 20.0, normal(today(), lat) + state.get("odd", 0.0)) * maxf(here, .6 * smoothstep(.4, .9, absf(bank)))


func _lightning(dt: float) -> void:  # dt in real seconds. One soft flash inside the cloud at a time, half a minute or so apart; the sound comes after, by the distance
	flash = maxf(flash - dt * (1.6 + 3.0 * flash), 0.0)
	for r in rumbles: r[0] -= dt
	var k := thundery()
	if k < .1:
		bolt = maxf(bolt, 6.0)
		return
	bolt -= dt
	if bolt > 0.0: return
	bolt = lrng.randf_range(22.0, 60.0)
	flash = lerpf(.5, 1.0, k)
	flash_at = lrng.randf_range(-.6, .6)
	rumbles.append([lerpf(9.0, 2.0, k) + lrng.randf_range(0.0, 2.0), k])


func open_cover() -> float: return state.cover * (1.0 - .5 * absf(bank))  # the cloud cover outside the shower cloud


func steam() -> float:  # 0..1: sun on a warm road that is wet after rain
	var sunny: float = smoothstep(6.0, 22.0, sun_pos(today(), state.hour).x) * (1.0 - smoothstep(.35, .7, open_cover())) * (1.0 - state.fog)
	return sunny * smoothstep(10.0, 18.0, temp()) * smoothstep(.1, .5, state.get("moist", 0.0)) * (1.0 - clampf(state.precip * 3.0, 0.0, 1.0))


func weather_name() -> String:
	if bank > .5 and state.precip < .1: return "Åskluft" if temp() > 15.0 else "Skur på väg"
	if state.precip < .1 and state.fog < .3 and state.cover < .5:
		if dusty() > .6: return "Hett och dammigt"
		if bitter() > .6: return "Bitande kallt"
	var n: String = WEATHER_NAMES[weather_index()]
	return n % RAINS[state.get("rain_kind", 1)]["snow" if cold(state.season) else "name"] if "%s" in n else n


func shops_lit() -> bool:  # local time, independent of sunset and street lamps
	return state.hour >= 6.0 and state.hour < 22.0


var yule_now := Vector2.ZERO  # yule() as last applied


# Christmas lights (world/yule.gd): x the share of the houses that have theirs up on a day of the year, y the share of those switched on.
# Up between 22 November and mid-December, down between 13 January and the end of February; some go out for the night, a few burn all day.
static func yule(day: int, hour: float, dark: bool) -> Vector2:
	var up := clampf((day - 325) / 22.0, 0.0, 1.0) if day > 200 else clampf((60 - day) / 47.0, 0.0, 1.0)
	return Vector2(up, .2 if not dark else .45 if hour >= 23.5 or hour < 5.5 else 1.0)


func today() -> int:  # day of the year; state.day is 0 until the first midnight: the season's own day
	var d: int = state.get("day", 0)
	return d if d > 0 else day_of(state.season)


static func date_text(d: int) -> String:  # day of the year, 1..365: "5 juli"
	var m := 0
	var days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	while d > days[m]: d -= days[m]; m += 1
	return "%d %s" % [d, MONTHS[m]]


static func moment_text(day: int, hour: float) -> String: return "%s %02d:%02d" % [date_text(day), int(hour), int(fmod(hour, 1.0) * 60)]


func clock_text() -> String: return "%s · %s · %d°" % [moment_text(today(), state.hour), weather_name(), roundi(temp())]  # "5 juli 22:41 · Halvklart · 14°"


func coming() -> Dictionary:  # what the sky is on its way to and the wind, for the save: `state` has only the sky now
	return {target = target, precip_to = precip_to, spell = spell, burst = burst, fog_to = fog_to, next = next, phase = phase, kind = kind, left = left, dry = dry, wx = wind.x, wz = wind.y, wtx = wind_to.x, wtz = wind_to.y}


static func hours_to(now: float, to: float) -> float:  # on the clock now is a whole day off, not no time at all
	var h := fposmod(to - now, 24.0)
	return h if h > 0.0 else 24.0


func rest(to: float) -> void:  # on to the next time the clock shows `to`, the weather going its own way meanwhile
	var left := hours_to(state.hour, to) * 3600.0
	while left > 0.0:
		step(minf(left, 120.0))
		left -= 120.0
	state.hour = to  # not a rounding error short of it


static func sun_at(day: int, height: float, morning: bool) -> float:  # the hour when the sun passes a height, NAN if it does not: searched from noon, back to midnight or on to the next
	for k in 720:
		var h := 12.0 + (-k if morning else k) / 60.0
		if sun_pos(day, h).x < height: return h
	return NAN


func settle(saved = null) -> void:  # a walk begins or is taken up again: the weather carries on from its own sky, not from the walk before
	var w := {target = state.cover, precip_to = state.precip, spell = state.precip, burst = 0.0, fog_to = state.fog, next = 1800.0, wx = 6.0, wz = 2.0, wtx = 6.0, wtz = 2.0}
	if saved is Dictionary:
		for k in w: if saved.get(k) is float and is_finite(saved[k]): w[k] = clampf(saved[k], -20.0, 20.0) if k.begins_with("w") else clampf(saved[k], 0.0, 4000.0 if k in ["burst", "next"] else 1.0)
	target = w.target; precip_to = w.precip_to; spell = w.spell; burst = w.burst; fog_to = w.fog_to; next = w.next
	wind = Vector2(w.wx, w.wz)
	wind_to = Vector2(w.wtx, w.wtz)
	_phase_of_sky()
	dry = 1e6
	bank = 0.0
	if saved == null:  # a walk begins somewhere in the high
		state.odd = high_odd() * wrng.randf() if phase == 0 else 0.0
		state.parch = smoothstep(4.0, 9.0, state.odd) * wrng.randf()
	if saved is Dictionary and saved.get("phase") is float and saved.get("kind") is float and saved.get("left") is float and saved.get("dry") is float:  # not in saves from before build 24
		phase = clampi(int(saved.phase), 0, PHASES.size() - 1)
		kind = clampi(int(saved.kind), 0, RAINS.size() - 1)
		left = clampf(saved.left, 0.0, 4e5)
		dry = clampf(saved.dry, 0.0, 1e6)
	aurora = 0.0
	aurora_to = 0.0


# The weather comes in phases that follow each other over days (#72, D-017, Experiment): hours they last, cloud cover, the chance of rain at each shift, wind in m/s,
# and what comes after with its share. Weighted for the light (build 43): the stretches that are only grey are short, showers and highs long. A high, clouds moving in, the front's rain, showers behind it, clearing; or grey and still. shortcut: one chain for the whole country; give a place its own when one feels wrong
const PHASES := [
	{hours = [16, 60], cover = [.05, .5], wet = 0.0, wind = [1, 5], then = [[1, .92], [5, .08]]},
	{hours = [3, 6], cover = [.4, .92], wet = 0.0, wind = [4, 8], then = [[2, .65], [3, .25], [4, .1]]},  # now and then the front misses
	{hours = [3, 8], cover = [.85, 1.0], wet = .95, wind = [5, 11], then = [[3, .9], [5, .1]]},
	{hours = [6, 14], cover = [.4, .75], wet = .55, wind = [5, 10], then = [[4, .8], [1, .2]]},
	{hours = [6, 14], cover = [.1, .4], wet = 0.0, wind = [1, 4], then = [[0, .5], [1, .5]]},
	{hours = [4, 10], cover = [.6, .95], wet = .35, wind = [1, 4], then = [[4, .6], [1, .4]]},
]
const KINDS := [2, 3, 5]  # the phases with rain of their own


func _next_phase() -> void:
	var k := wrng.randf()
	for t: Array in PHASES[phase].then:
		phase = t[0]
		k -= t[1]
		if k < 0.0: break
	_enter()


func _enter() -> void:  # how long the phase lasts, its kind of rain (RAINS), and the wind's turn as the front passes
	var warm := today() > 120 and today() < 250
	left = wrng.randf_range(PHASES[phase].hours[0], PHASES[phase].hours[1]) * 3600.0 * ((1.2 if warm else 1.0) if phase == 0 else 1.0)
	var k := wrng.randf()
	if phase == 2: kind = (3 if k < .2 else 1 if k < .85 else 0) if warm else (0 if k < .35 else 1)
	elif phase == 3: kind = 2; wind_to = wind_to.rotated(1.2)
	elif phase == 5: kind = 0


func _phase_of_sky() -> void:  # the sky was set by hand, or a walk begins: somewhere in a phase that looks like it
	if state.precip > .2: phase = 3 if RAINS[state.get("rain_kind", 1)].has("shower") else 2
	elif state.cover > .75: phase = 5
	elif state.cover > .45: phase = 1
	else: phase = [0, 0, 1, 4][wrng.randi() % 4]
	_enter()
	left *= wrng.randf()


func set_weather_now() -> void:  # the next weather in WEATHERS, at once
	var i := (weather_index() + 1) % WEATHERS.size()
	if i == LONG_HIGH and absf(high_odd()) <= 6.0: i = BREWING  # spring and autumn have none
	state.odd = high_odd() if i == LONG_HIGH else 0.0
	if i == LONG_HIGH: dry = 1e6; state.moist = 0.0; state.soak = 0.0
	if i == BREWING and cold(state.season): i = 0
	state.parch = 1.0 if i == LONG_HIGH and high_odd() > 0.0 else 0.0
	bank = 1.0 if i == BREWING else 0.0
	var w: Array = WEATHERS[i]
	target = w[0]; precip_to = w[1]; fog_to = w[2]; spell = w[1]
	if w[3] >= 0: state.rain_kind = w[3]
	burst = 600.0  # a shower starts at once
	if i == BREWING: spell = 1.0; burst = 900.0  # and this one in a while
	state.cover = target; state.precip = precip_to; state.fog = fog_to
	if not cold(state.season): state.moist = maxf(state.get("moist", 0.0), state.precip)  # rain at once is wet at once; clearing leaves it to dry
	_phase_of_sky()
	if i == BREWING: phase = 3
	next = 2400.0


func step(dt: float) -> void:  # the game clock and the weather, dt in game seconds
	state.hour += dt / 3600.0
	if state.hour >= 24.0:  # shortcut: a year of 365 days
		state.hour -= 24.0
		state.day = today() % 365 + 1
		state.season = season_on(state.day)
	next -= dt
	left -= dt
	dry = 0.0 if state.precip > .2 else dry + dt
	if next < 0:  # within the phase the sky and the wind keep shifting
		next = wrng.randf_range(1200, 4000)
		if left <= 0.0: _next_phase()
		var P: Dictionary = PHASES[phase]
		target = minf(maxf(state.cover, .4) + wrng.randf_range(.1, .2), .92) if phase == 1 else wrng.randf_range(P.cover[0], P.cover[1])  # clouds move in step by step
		var soon := sun_pos(today(), fmod(state.hour + .7, 24.0)).x
		if phase != 2 and soon > -5.0 and soon < 10.0 and wrng.randf() < .65: target = minf(target, wrng.randf_range(.15, .5))  # the clouds tend to break when the sun is low, morning and evening
		elif phase in [0, 4] and soon > 32.0 and state.get("odd", 0.0) < 5.0: target = maxf(target, wrng.randf_range(.2, .55))  # fair weather clouds at noon, but not in a real heat
		wind_to = Vector2.from_angle(wind_to.angle() + wrng.randf_range(-.4, .4)) * wrng.randf_range(P.wind[0], P.wind[1])
		var wet: bool = wrng.randf() < P.wet
		if not wet and cold(state.season) and phase != 1 and wrng.randf() < .08: wet = true; state.rain_kind = 0  # light snow now and then, from a clear sky too
		elif phase in KINDS: state.rain_kind = kind
		spell = RAINS[state.rain_kind].precip if wet else 0.0
		precip_to = spell
		var damp := dry < 72000.0 or today() > 230  # rain within 20 hours, or the season's own
		if state.hour >= 8.5 or state.hour < 1.0 or wind_to.length() >= 4.0: fog_to = 0.0  # morning fog: it forms in a still, damp, open night and is gone by mid-morning
		elif damp and target < .6 and wrng.randf() < .25: fog_to = 1.0
	var showers: bool = spell > 0.0 and RAINS[state.get("rain_kind", 1)].has("shower")
	if showers:  # within a showery spell the rain comes and goes
		burst -= dt
		if burst < 0:
			burst = wrng.randf_range(300, 1200)
			precip_to = spell if precip_to == 0.0 else 0.0
	var away: float = (1.0 - smoothstep(1200.0, 3000.0, dry)) * (1.0 - clampf(state.precip * 2.0, 0.0, 1.0)) if precip_to == 0.0 and RAINS[state.get("rain_kind", 1)].has("shower") else 0.0
	var near: float = (1.0 - clampf(state.precip * 2.0, 0.0, 1.0)) * (1.0 if precip_to > 0.0 else 1.0 - smoothstep(400.0, 1000.0, burst)) if showers else 0.0
	bank = lerpf(bank, near if near > away else -away, 1.0 - exp(-dt / 150.0))
	var baked := smoothstep(4.0, 9.0, state.get("odd", 0.0)) * smoothstep(0.0, 172800.0, dry)
	state.parch = lerpf(state.get("parch", 0.0), baked, 1.0 - exp(-dt / 150000.0))  # the grass yellows, and greens again, over days
	state.odd = lerpf(state.get("odd", 0.0), high_odd() if phase == 0 else 0.0, 1.0 - exp(-dt / (75000.0 if phase == 0 else 40000.0)))
	wind = wind.lerp(wind_to * (1.0 + .7 * maxf(bank, 0.0)), 1.0 - exp(-dt / 400.0))  # it turns and rises over some ten minutes, never in a jump
	state.cover = move_toward(state.cover, target, dt / 2400.0)
	state.precip = move_toward(state.precip, precip_to, dt / (240.0 if showers else 1200.0))  # a shower sets in within minutes
	state.fog = move_toward(state.fog, fog_to, dt / 1800.0)
	var r: float = 0.0 if cold(state.season) else state.precip  # the ground's wetness after rain: soaks fast, dries slowly, faster in sun and wind
	var m: float = state.get("moist", 0.0)
	var sun_k: float = (1.0 - state.cover) * smoothstep(0.0, 25.0, sun_pos(today(), state.hour).x)
	var tau: float = WET_IN if r > m else DRY / (1.0 + 2.0 * sun_k + .05 * wind.length())
	state.moist = clampf(lerpf(m, r, 1.0 - exp(-dt / tau)), 0.0, 1.0)  # exponential: the same at any step length
	var s: float = state.get("soak", 0.0)
	state.soak = clampf(lerpf(s, r, 1.0 - exp(-dt / (SOAK_IN if r > s else SOAK_OUT))), 0.0, 1.0)
	aurora_next -= dt
	if aurora_next < 0:
		var on := aurora_to == 0.0 and arng.randf() < .25
		aurora_to = arng.randf_range(.4, 1.0) if on else 0.0
		aurora_next = arng.randf_range(2400, 7200)
	aurora = move_toward(aurora, aurora_to, dt / 900.0)
	off += wind * dt
	RenderingServer.global_shader_parameter_set("g_cloud_off", off)


func blow(dt: float) -> void:  # what the wind carries near the ground, dt in real seconds (0 while the walk is paused)
	blown += dt
	_lightning(dt)
	if post: post.set_shader_parameter("flash", Vector2(flash * lerpf(1.0, .25, smoothstep(-4.0, 10.0, sun_pos(today(), state.hour).x)), flash_at))  # pale by day
	gust = clampf(.55 + .35 * sin(blown * .31 + 1.3 * sin(blown * .13)) + .15 * sin(blown * .9), 0.0, 1.0)
	drift_x = fposmod(drift_x + wind.x * dt, DRIFT_WRAP)
	drift_z = fposmod(drift_z + wind.y * dt, DRIFT_WRAP)
	sway = fposmod(sway + (.9 + .25 * clampf(wind.length() / 6.0, .15, 1.6)) * dt, TAU)
	RenderingServer.global_shader_parameter_set("g_drift", Vector4(drift_x, drift_z, sway, gust))


static func aurora_seen(sun_h: float, fog: float) -> float:  # how much of a display shows here: full dark, no fog, and the north (Sälka and Jokkmokk; none in Småland)
	return smoothstep(-7.0, -12.0, sun_h) * (1.0 - fog) * smoothstep(62.0, 66.0, lat)


static func wind_sound(speed: float) -> float:  # 0..1, for the ear and the leaves: 1 m/s is a hush, 11 a roar; more on the open fjäll
	return clampf((.32 if fjall else .1) + .05 * speed, 0.0, 1.0)


# Image based light, first order: the sky as the look has it (the gradient the post pass draws, the sun's glow, the ground in the look's ground colour)
# is sampled over the sphere and kept as a mean and a mean direction per colour channel. world.gdshader reads it as a direction-dependent tint of
# its own ambient (sky-blue on what faces up, warm on what faces the sun, the ground's colour below), so the looks' tuned brightness stays.
# shortcut: first order only, the sky has no clouds in it (cover only pales it); the reflections in glass and water still take the plain gradient.
const IBL_DIRS := 48
func _ibl(T: Dictionary, ld: Vector3, sun_rgb: Vector3) -> void:
	var top := _v(Color(T.top))
	var hor := _v(Color(T.hor))
	var gnd := _a(T.gnd).normalized() * .6 + hor * .15
	var mean := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # radiance, then its x, y, z weighted mean
	for i in IBL_DIRS:
		var y := 1.0 - 2.0 * (i + .5) / IBL_DIRS  # Fibonacci sphere
		var r := sqrt(1.0 - y * y)
		var a := i * 2.399963
		var d := Vector3(r * cos(a), y, r * sin(a))
		var c: Vector3 = hor.lerp(top, smoothstep(-.02, .5, y)) if y > -.02 else gnd
		c += sun_rgb * pow(maxf(d.dot(ld), 0.0), 6.0) * .35 * (1.0 - .6 * state.cover)  # the broad glow round the sun, less under cloud
		mean[0] += c
		for k in 3: mean[1 + k] += c * d[k]
	for k in 4: mean[k] /= IBL_DIRS
	# per colour channel: [mean, 2 x mean direction] = the cosine-weighted irradiance of a first-order sky, up to a constant
	for ch in 3: RenderingServer.global_shader_parameter_set("g_ibl_" + "rgb"[ch], Vector4(mean[0][ch], 2.0 * mean[1][ch], 2.0 * mean[2][ch], 2.0 * mean[3][ch]))


# The day's mood on the look: heat bleaches (a milky sky, cream haze close by, a yellow-white sun, pale colours), hard cold clears and sharpens
# (a deep sky, blue shade, far sight, a thin sun). day: 0 night .. 1 full day; the sun's own colours at dusk are kept
func _mood(T: Dictionary, hot_k: float, cold_k: float, day: float) -> void:
	var toward := func(k: String, to: String, w: float) -> void: T[k] = Color(T[k]).lerp(Color(to), w).to_html()
	toward.call("top", "#7cb0e4", .6 * hot_k * day)
	toward.call("hor", "#fdf0d2", .75 * hot_k * day)
	toward.call("fog", "#f2e2ba", .65 * hot_k * day)
	toward.call("top", "#1f4fae" if day > .5 else "#0c1530", .45 * cold_k)
	toward.call("hor", "#d6e2f2", .5 * cold_k * day)
	toward.call("fog", "#a9c2e2", .6 * cold_k * day)
	T.fog_d *= (1.0 - .55 * hot_k) * (1.0 + .9 * cold_k)
	T.rays += .25 * hot_k * day
	for m in [["sun", [1.72, 1.48, 1.16], .75 * hot_k], ["amb", [.74, .72, .7], .6 * hot_k * day], ["sun", [1.16, 1.08, 1.0], .55 * cold_k * day], ["amb", [.6, .7, .86], .6 * cold_k * day]]:
		var v := _a(T[m[0]]).lerp(_a(m[1]), m[2])
		T[m[0]] = [v.x, v.y, v.z]
	var clean: float = washed() * day * (1.0 - state.cover)
	T.fog_d *= 1.0 + .8 * clean
	post.set_shader_parameter("sat", 1.0 + .14 * clean - .12 * hot_k - .3 * cold_k * day)
	post.set_shader_parameter("contrast", 1.0 + .06 * clean + .16 * cold_k * day)  # by day only: it would crush a night
	post.set_shader_parameter("shade_tint", Vector3.ONE.lerp(Vector3(1.06, 1.0, .94), hot_k).lerp(Vector3(.92, .99, 1.07).lerp(Vector3(.8, .96, 1.2), 1.0 - day), cold_k))
	post.set_shader_parameter("light_tint", Vector3.ONE.lerp(Vector3(1.09, 1.02, .97), hot_k).lerp(Vector3(1.0, 1.02, 1.04), cold_k))
	RenderingServer.global_shader_parameter_set("g_rime", cold_k * (1.0 - smoothstep(4.0, 9.0, wind.length())))


func apply() -> void:
	var S := season_look(today())
	var sp := sun_pos(today(), state.hour)
	haze = .6 * smoothstep(3.5, 5.0, state.hour) * (1 - smoothstep(7.0, 9.5, state.hour)) * (1 - state.cover)  # morning mist on clear days (here, not in step(), so screenshots have it too)
	var cover := open_cover()  # the clouds have gathered into the bank: the rest of the sky opens and lets the sun through
	var to_bank := -wind.normalized() * signf(bank) if wind.length() > .1 else Vector2.LEFT * signf(bank)  # upwind while it comes, downwind when it leaves
	var T := look(sp.x, cover)
	if state.fog > 0.0:  # fog: the sky goes to the look's own haze colour, a little lighter, and the view closes in
		var fc := Color(T.fog).lightened(.12)
		T.fog = Color(T.fog).lerp(fc, state.fog).to_html()
		for k in ["top", "hor"]: T[k] = Color(T[k]).lerp(fc, .9 * state.fog).to_html()
	var hot_k := dusty()
	var cold_k := bitter()
	_mood(T, hot_k, cold_k, smoothstep(-6.0, 12.0, sp.x))
	scene_ev = T.ev
	lamp_i = T.lamp_i
	win = T.win
	lit = T.lamp_i > .05  # blended looks give a trace of lamp light long before dusk; lights and windows only from a visible amount
	var el := deg_to_rad(sp.x)
	var az := deg_to_rad(sp.y)
	var sd := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))  # compass azimuth; north is -z
	var le := deg_to_rad(maxf(sp.x, 1.5))  # the light itself never comes from below the horizon
	var ld := Vector3(sin(az) * cos(le), sin(le), -cos(az) * cos(le))
	var behind := absf(bank) * smoothstep(.3, .9, to_bank.dot(Vector2(sin(az), -cos(az)))) * (1.0 - smoothstep(20.0, 32.0, sp.x))  # the sun behind the bank
	T.sun_i *= 1.0 - .85 * behind
	T.sun_i *= SUN_K * smoothstep(-1.5, 1.5, sp.x) * (1.0 - .7 * state.fog)  # fog veils the sun
	sun.visible = T.sun_i > .01
	if sun.visible: sun.look_at_from_position(Vector3.ZERO, -ld, Vector3.UP)
	RenderingServer.global_shader_parameter_set("g_sun_dir", ld)
	RenderingServer.global_shader_parameter_set("g_cover", cover)
	var sc: Vector3 = _a(T.sun) * T.sun_i
	RenderingServer.global_shader_parameter_set("g_sun", sc)
	var north := aurora * aurora_seen(sp.x, state.fog)
	post.set_shader_parameter("aurora", north)
	RenderingServer.global_shader_parameter_set("g_amb", _a(T.amb) + Vector3(.01, .06, .025) * north * (1.0 - state.cover))  # a strong one shows green on the snow
	RenderingServer.global_shader_parameter_set("g_gnd", _a(T.gnd))
	var snow: float = S.get("snow", 0.0)
	RenderingServer.global_shader_parameter_set("g_bounce", sc * maxf(sin(el), 0.0) * lerpf(.12, .6, snow))  # sunlight off the ground (grass ~12 %, snow ~60 %), on top of the look's own g_gnd; world.gdshader drops it under cloud shadows
	_ibl(T, ld, sc)
	RenderingServer.global_shader_parameter_set("g_win", T.win)
	RenderingServer.global_shader_parameter_set("g_tail_on", 1.0 if lit else 0.0)
	RenderingServer.global_shader_parameter_set("g_parch", 0.0 if fjall else state.get("parch", 0.0) * smoothstep(0.0, 3.0, high_odd()))
	RenderingServer.global_shader_parameter_set("g_grass", _v(Color(S.get("grass", "#000"))))
	RenderingServer.global_shader_parameter_set("g_leaf_a", _v(Color(S.get("la", "#000"))))
	RenderingServer.global_shader_parameter_set("g_leaf_b", _v(Color(S.get("lb", "#000"))))
	Crops.apply(today(), lat)
	RenderingServer.global_shader_parameter_set("g_stakes", float(today() >= 274 or today() <= 151))  # 1 October to 31 May
	yule_now = yule(today(), state.hour, lit)
	RenderingServer.global_shader_parameter_set("g_yule", yule_now)
	RenderingServer.global_shader_parameter_set("g_shops_lit", float(shops_lit()))
	for k in ["gm", "lm", "bare", "snow"]: RenderingServer.global_shader_parameter_set("g_" + k, S.get(k, 0.0))
	post.set_shader_parameter("sun_dir", sd)
	post.set_shader_parameter("bank", Vector3(to_bank.x, to_bank.y, absf(bank)))
	post.set_shader_parameter("bow", smoothstep(1.0, 6.0, sp.x) * (1.0 - smoothstep(.35, .7, cover)) * (1.0 - behind))
	post.set_shader_parameter("sun_col", _a(T.sun))
	post.set_shader_parameter("sun_i", T.sun_i)
	post.set_shader_parameter("glare", GLARE_K)
	post.set_shader_parameter("amb", _a(T.amb))
	post.set_shader_parameter("fog_col", _v(Color(T.fog)))
	post.set_shader_parameter("sky_top", _v(Color(T.top)))
	post.set_shader_parameter("sky_hor", _v(Color(T.hor)))
	var cel := celestial(today(), state.hour)
	post.set_shader_parameter("sky_m", cel.m.transposed())  # world to celestial
	post.set_shader_parameter("moon_dir", cel.moon)
	var morning: bool = state.hour < 12.0
	post.set_shader_parameter("moon_k", lerpf(1.0, 0.3, smoothstep(-6.0, 4.0, sp.x)))  # by day a pale ghost, evening and morning alike
	for k in ["rays", "srays", "lamp_i", "stars", "halo"]: post.set_shader_parameter(k, T[k] * (GLARE_K if k in ["rays", "srays", "halo"] else 1.0))
	if morning: post.set_shader_parameter("stars", T.stars * (1.0 - smoothstep(-11.0, -6.0, sp.x)))  # the stars go out before dawn has coloured the sky
	fall = SEASONS[state.season].get("fall", 0.0) * 1.6 * state.precip  # the season's figure was its constant snowfall; as a peak it may be heavier
	rain = 0.0 if cold(state.season) else state.precip
	drop = RAINS[state.get("rain_kind", 1)].drop
	var moist: float = state.get("moist", 0.0)
	RenderingServer.global_shader_parameter_set("g_wet", minf(1.0, S.get("wet", 0.0) + .9 * maxf(rain, moist)))  # dry roads do not shine: only rain and snowmelt wet them
	var frost: float = clampf((float(S.get("heat", 0.0)) - .5) * 2.0, 0.0, 1.0)  # winter and its edges
	RenderingServer.global_shader_parameter_set("g_frost", 0.0 if fjall else frost * maxf(cold_k, maxf(1.0 - smoothstep(8.5, 11.0, state.hour), smoothstep(18.0, 21.0, state.hour))))  # hard cold keeps it all day; else it forms in the evening, gone by late morning
	RenderingServer.global_shader_parameter_set("g_wind", wind)
	RenderingServer.global_shader_parameter_set("g_dew", (1.0 - S.get("snow", 0.0)) * smoothstep(2.0, 4.5, state.hour) * (1.0 - smoothstep(7.5, 10.0, state.hour)) * (1.0 - smoothstep(.5, .85, state.cover)) * (1.0 - clampf(state.precip * 3.0, 0.0, 1.0)))  # clear, mild mornings, not in snow or rain
	var hot: float = 0.0 if fjall else S.hot
	RenderingServer.global_shader_parameter_set("g_hot", hot * smoothstep(10.0, 13.0, state.hour) * (1.0 - smoothstep(16.0, 19.0, state.hour)) * (1.0 - smoothstep(.3, .7, state.cover)) * (1.0 - clampf(state.precip * 3.0, 0.0, 1.0)))
	RenderingServer.global_shader_parameter_set("g_fjall", float(fjall))  # stones, not earth, by its water and under its streams
	RenderingServer.global_shader_parameter_set("g_dirt", S.get("dirt", .4))  # cars: dust, mud, road salt
	RenderingServer.global_shader_parameter_set("g_puddle", moist)  # standing water on roads and gravel (world.gdshader)
	RenderingServer.global_shader_parameter_set("g_ditch", ditches(S))
	RenderingServer.global_shader_parameter_set("g_rain", rain)  # drops ringing on the water
	RenderingServer.global_shader_parameter_set("g_sky_hor", _v(Color(T.hor)))
	RenderingServer.global_shader_parameter_set("g_sky_top", _v(Color(T.top)))
	RenderingServer.global_shader_parameter_set("g_lamp_col", _v(LAMP_COL))
	RenderingServer.global_shader_parameter_set("g_lamp_i", T.lamp_i)
	RenderingServer.global_shader_parameter_set("g_fx", 1.0 if state.light else 0.0)
	post.set_shader_parameter("fog_d", T.fog_d * haze_k * (1.0 - (.3 + .25 * drop) * minf(fall, 1.0) - (.45 + .1 * drop) * minf(rain / maxf(RAINS[state.get("rain_kind", 1)].precip, .01), 1.0)) * (1.0 - .55 * haze) * (1.0 - .92 * state.fog))  # snowfall, rain, morning mist and fog thicken the haze
	var dusk: float = smoothstep(14.0, -4.0, sp.x) * (1.0 - .4 * state.cover)  # from late afternoon the ground cools and mist gathers in the low ground, most under a clear sky
	post.set_shader_parameter("mist", minf(maxf(1.3 * haze, .8 * dusk) + .5 * state.fog + .35 * moist + .25 * rain + .25 * minf(fall, 1.0), 1.2) / pow(haze_k, .75))  # ground mist (post.gdshader); the fjäll's clear air carries less
	post.set_shader_parameter("lamp_col", _v(LAMP_COL))
	post.set_shader_parameter("pal", palette(T.pal + S.get("ramps", []) + [GRANITE if fjall else METAL, PEAT] + ([ALPINE] if fjall else [])))
	post.set_shader_parameter("pal2", palette(T.pal2 + S.get("ramps", []) + [GRANITE if fjall else METAL, PEAT] + ([ALPINE] if fjall else [])))
	post.set_shader_parameter("pal_w", T.pal_w)
	post.set_shader_parameter("pal_on", 1.0 if state.pal else 0.0)
	post.set_shader_parameter("dith", 1.0 if state.dith else 0.0)
	post.set_shader_parameter("fx", 1.0 if state.light else 0.0)
