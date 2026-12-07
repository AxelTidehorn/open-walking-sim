# Open Walking Sim: app shell. Viewport and low-res pipeline, look presets (time of day, season), walking, input, HUD.
# The world comes from world/generator.gd; this file turns its data into nodes.
extends Node

# The five looks, keyed by the sun's height (look()): night, blue hour, golden hour, midday; overcast is weather and blends in by cloud cover.
const TOD := [
	{name = "Gyllene timme", ev = 12, sun = [1.3, .88, .56], sun_i = 1.0, amb = [.5, .5, .66], gnd = [.3, .24, .18], fog = "#c9a98e", fog_d = 380.0,
	 top = "#46639c", hor = "#efb47e", lamp_i = 0.0, wet = 0.0, stars = 0.0, rays = .75, srays = 1.2, halo = 1.0, win = .1,
	 pal = [["#1e2236", "#3a3a58", "#5e5674", "#8a7488"], ["#2e3a2a", "#4e5e34", "#7a8240", "#b0a85a"],
			["#5a3026", "#9a4a32", "#d07a44", "#f0aa5a", "#ffd890", "#fff4d8"], ["#5a6a90", "#8aa0c0"], ["#8a6a7c", "#c08a84"]]},
	{name = "Mitt på dagen", ev = 15, sun = [1.25, 1.08, .74], sun_i = 1.0, amb = [.5, .58, .74], gnd = [.25, .25, .2], fog = "#a2bfdc", fog_d = 620.0,
	 top = "#2c64c0", hor = "#98c0e8", lamp_i = 0.0, wet = 0.0, stars = 0.0, rays = .25, srays = .5, halo = .6, win = 0.0,  # clear summer day: deep blue sky, yellow sun
	 pal = [["#1e2630", "#34404c", "#566270", "#7e8a96", "#aab4bc", "#dfe4e6"], ["#26361e", "#3e5428", "#62763a", "#94a058", "#c4c068"],
			["#5a3428", "#8a4c38", "#b88a5c", "#e0c08a", "#f6e2a0"], ["#24509c", "#2c64c0", "#4e82d0", "#78a4dc", "#a6c6ec"]]},
	{name = "Mulet", ev = 12, sun = [0, 0, 0], sun_i = 0.0, amb = [.86, .88, .9], gnd = [.2, .2, .2], fog = "#9aa2a8", fog_d = 260.0,
	 top = "#868e95", hor = "#babebe", lamp_i = 0.0, wet = .1, stars = 0.0, rays = 0.0, srays = 0.0, halo = 0.0, win = .06,
	 pal = [["#22262a", "#383e44", "#525a60", "#6e767c", "#8e9498", "#b4b8ba", "#d6d8d8"], ["#2a3428", "#40503a", "#5c6c50"], ["#4e3632", "#764a40", "#a08060"]]},
	{name = "Blå timme", ev = 9, sun = [0, 0, 0], sun_i = 0.0, amb = [.3, .34, .56], gnd = [.1, .1, .14], fog = "#4c5272", fog_d = 300.0,
	 top = "#1e2a50", hor = "#8c7a98", lamp_i = 1.3, wet = .25, stars = .3, rays = 0.0, srays = 0.0, halo = 1.0, win = .5,
	 pal = [["#161a30", "#262a4a", "#3a3e66", "#565a84", "#7a7ca4", "#a8a4c4"], ["#1e2a2e", "#344440"],
			["#4a2e3e", "#7a4450", "#b06a60", "#e0a078"], ["#d8b070", "#f4dca4", "#fff4dc"], ["#a83838", "#f07a64"], ["#1e2a48", "#34487a", "#5a70a0"], ["#4a2a14", "#8a4a1e", "#c8742a", "#f0a040", "#ffd088"]]},
	{name = "Natt", ev = 4, sun = [0, 0, 0], sun_i = 0.0, amb = [.15, .19, .29], gnd = [.05, .05, .07], fog = "#2c3a4c", fog_d = 230.0,
	 top = "#121a28", hor = "#36465c", lamp_i = 1.8, wet = .3, stars = .6, rays = 0.0, srays = 0.0, halo = 1.0, win = .38,
	 pal = [["#141a24", "#243044", "#3a4a5e", "#5a6c80", "#8a9aa8", "#c8d0d4"], ["#1c2a24", "#34463a"], ["#3a2a2a", "#6a3e36"],
			["#7a6448", "#c8a46c", "#f0d8a0", "#fff6e0"], ["#a83c3c", "#f07a64"], ["#1e2a48", "#34487a", "#5a70a0"], ["#24221f", "#3e3a34"], ["#4a2a14", "#8a4a1e", "#c8742a", "#f0a040", "#ffd088"]]},
]
const BROWN := ["#3a2a20", "#5e4430", "#8a6a48"]
const METAL := ["#5a80b0", "#88b0dc"]  # light blue sheet metal (industrial halls); without it the palette greys them
const PEAT := ["#262628", "#3a3a40", "#5a5c64"]  # brown-blue river water: without it lit brown water falls on the grass ramp
const SNOWR := ["#b8bcc4", "#e4e8ee"]
const SEASONS := [
	{name = "Sommar", day = 186},
	{name = "Sensommar", day = 232, grass = "#a09a48", gm = .35, la = "#b4a040", lb = "#6a7a2a", lm = .3, ramps = [["#6a6a2a", "#9a9640", "#c8b85a"]]},
	{name = "Höst", day = 274, grass = "#ac8a3a", gm = .65, la = "#e0782a", lb = "#d4a634", lm = 1.0, wet = .1, ramps = [["#5a2a16", "#8a4a22", "#b0702c", "#d0702c", "#f0a040", "#f8d070"]]},
	{name = "Senhöst", day = 305, grass = "#7a6a46", gm = .7, la = "#8a5a30", lb = "#6a4a2c", lm = 1.0, bare = .55, wet = .25, ramps = [BROWN]},
	{name = "Första snön", day = 329, grass = "#6a5e44", gm = .7, la = "#6a4a2c", lb = "#5a4434", lm = 1.0, bare = .9, snow = .4, fall = .35, wet = .1, ramps = [BROWN, SNOWR]},
	{name = "Vinter", day = 20, grass = "#6a5e44", gm = .7, bare = 1.0, snow = 1.0, fall = .5, ramps = [["#9aa0ac", "#c4c8d0", "#eef0f4"]]},
	{name = "Snösmältning", day = 84, grass = "#6a5e40", gm = .75, bare = 1.0, snow = .3, wet = .45, ramps = [["#42301c", "#66502c"], SNOWR]},
	{name = "Vår", day = 115, grass = "#7a6a44", gm = .65, la = "#8aa040", lb = "#6a7a3a", lm = .3, bare = .8, wet = .2, ramps = [["#4a3a22", "#6e5a34", "#94804c"]]},
	{name = "Försommar", day = 156, grass = "#6a9a3a", gm = .3, la = "#7aa83c", lb = "#94b84a", lm = .5, ramps = [["#3a5a24", "#5e8a34", "#86ac4e"]]},
]
const LAT := 57.00436  # Moheda (the map origin, tools/build_world.py); the map has north at -z
const LON := 14.57281
const RATE := 20.0  # game seconds per real second: an hour passes in three minutes; the camera's slow-time button makes it 1
const MONTHS := ["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december"]
const LENS := [14, 20, 24, 28, 35, 40, 50, 85]
const ROWS := [270, 360, 480]
const GRAIN := [0.0, .05, .1]
const GRAIN_N := ["av", "lätt", "medel"]
const NL := 24
const NT := 4
const NP := 64
const NW := 32  # lit windows lighting the ground near the camera (world.gdshader WN)
const LAMP_COL := Color(1, .6, .26)  # high-pressure sodium, about 2000 K (04 used a cream 1, .84, .58)

var scene_ev := 9.0  # the look's EV, set by apply_tod for the meter
var state := {hour = 22.75, cover = .3, season = 0, rows = 2, lens = 5, pal = true, dith = true, light = true, hud = true, grain = 2}  # 04's baseline: blue hour (D-002), the sun at about -5° on the summer day
var vp: SubViewport
var cam: Camera3D
var post: ShaderMaterial
var view: TextureRect
var hud: Label
var sun: DirectionalLight3D
var lamp_lights: Array[SpotLight3D] = []
var tail_lights: Array[OmniLight3D] = []
var heads: Array[Vector3] = []
var tails: Array[Vector3] = []
var windows := []  # ground-floor windows [centre, outward angle, lit value]; lit ones throw light on the ground
var lit_windows: Array[Vector4] = []  # x, y, z, angle of those lit in the current preset
var solids: Array = []  # [PackedVector2Array, Rect2]
var obstacles: Array = []
var gen: WorldGenerator  # kept for its terrain height lookup
var player := {x = 0.0, z = 0.0, yaw = 0.0, pitch = 0.0}
var sky := {target = .3, next = 1800.0, wind = Vector2(6, 2), off = Vector2.ZERO, haze = 0.0}  # weather: cover drifts toward target; clouds drift with the wind
var clock_rate := RATE  # 0 in screenshot mode
var tick := 0.0
var win_key := -1.0  # the lit-window share last applied: recomputing the lit windows is not free
var wrng := RandomNumberGenerator.new()
var shot := {}  # screenshot mode for verification: --shot=path [--tod=n --season=n --frames=n --turn=deg --walk=m]
var frame_n := 0
var world_mats: Array[ShaderMaterial] = []
var shader_lamps := false  # Mobile/Compatibility: lamps lit in world.gdshader (8 spot lights per object is too few)
var touch := {move = -1, look = -1, mx = 0.0, mz = 0.0, mo = Vector2.ZERO, lo = Vector2.ZERO}
var photo := {on = false, lens = 1, ap = 3, sh = 6, iso = 1, auto = true, af = true, focus = 5.0, afp = 7, af_uv = Vector2(.5, .5), eye = 0.0, busy = false, t0 = 0, expo = 1.0, slow = false}
var acc: SubViewport  # the photo: frames of the exposure averaged here, lens effects included
var acc_rect: TextureRect
var vf: Viewfinder  # viewfinder marks
var review: TextureRect  # the last photo, shown a moment after the shutter
var photo_bar: Control
var touch_bar: Control
var menu: Menu
var playing := false  # false on the start screen: the camera turns slowly at the spawn
var spawn := Vector3.ZERO
const SAVE := "user://save.json"
const Menu := preload("res://menu.gd")


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		shot[kv[0]] = kv[1] if kv.size() > 1 else ""
	if shot.size(): clock_rate = float(shot.get("rate", "0"))  # --rate=n: let the clock run in a screenshot
	if shot.has("season"): state.season = int(shot.season)  # first: --tod finds its moment on this season's day
	if shot.has("tod"): shot_tod(int(shot.tod))
	if shot.has("hour"): state.hour = float(shot.hour)
	if shot.has("cover"): state.cover = float(shot.cover)
	if shot.has("grain"): state.grain = int(shot.grain)
	if shot.has("photo"):  # --photo [--lens=i --ap=i --iso=i --mf=metres]: photo mode for verification; --shoot takes the picture into --shot
		photo.on = true
		for k in ["lens", "ap", "iso"]: if shot.has(k): photo[k] = int(shot[k])
		if shot.has("mf"): photo.af = false; photo.focus = float(shot.mf)
		if shot.has("afp"): photo.afp = int(shot.afp)
		photo.eye = 1.0
	vp = SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	add_child(vp)
	view = TextureRect.new()
	view.texture = vp.get_texture()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/grain.gdshader")
	view.material = gm
	add_child(view)
	acc = SubViewport.new()
	acc.render_target_update_mode = SubViewport.UPDATE_DISABLED
	acc.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	add_child(acc)
	acc_rect = TextureRect.new()
	acc_rect.texture = vp.get_texture()
	acc_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	acc_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	acc_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	acc_rect.material = gm.duplicate()
	acc.add_child(acc_rect)
	vf = Viewfinder.new(photo, state)
	add_child(vf)
	review = TextureRect.new()
	review.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)
	review.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	review.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	review.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	review.mouse_filter = Control.MOUSE_FILTER_IGNORE
	review.visible = false
	add_child(review)
	hud = Label.new()
	hud.position = Vector2(12, 10)
	hud.add_theme_color_override("font_color", Color("#eef0ee"))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	hud.add_theme_font_size_override("font_size", 13)
	add_child(hud)
	if DisplayServer.is_touchscreen_available():  # buttons for the keys a tablet lacks
		var bar := HBoxContainer.new()
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
		bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		for b in [["Meny", KEY_ESCAPE], ["Kamera", KEY_C], ["+1 h", KEY_T], ["Väder", KEY_U], ["Årstid", KEY_Y], ["Ljus", KEY_L], ["Palett", KEY_K], ["Grain", KEY_G], ["Upplösn.", KEY_P], ["mm", KEY_EQUAL], ["HUD", KEY_H]]:
			var btn := Button.new()
			btn.text = b[0]
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(76, 48)
			btn.modulate = Color(1, 1, 1, .7)
			btn.pressed.connect(act.bind(b[1]))
			bar.add_child(btn)
		add_child(bar)
		touch_bar = bar
		var pb := VBoxContainer.new()  # photo controls down the right edge
		pb.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
		pb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		for b in [["Ta bild", KEY_SPACE], ["Objektiv", KEY_O], ["f −", KEY_Q], ["f +", KEY_E], ["Tid −", KEY_Z], ["Tid +", KEY_X], ["ISO", KEY_I], ["A / M", KEY_M], ["AF / MF", KEY_F], ["AF-punkt", KEY_N], ["Sakta tid", KEY_J], ["Fokus nära", KEY_R], ["Fokus långt", KEY_V]]:
			var btn := Button.new()
			btn.text = b[0]
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(96, 44)
			btn.modulate = Color(1, 1, 1, .7)
			btn.pressed.connect(act.bind(b[1]))
			pb.add_child(btn)
		pb.visible = false
		add_child(pb)
		photo_bar = pb

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	cam = Camera3D.new()
	cam.near = .3
	cam.far = 1800
	vp.add_child(cam)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	post = ShaderMaterial.new()
	post.shader = load("res://shaders/post.gdshader")
	quad.material_override = post
	quad.extra_cull_margin = 16384
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(quad)
	quad.position = Vector3(0, 0, -1)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = .05
	vp.add_child(sun)

	shader_lamps = RenderingServer.get_current_rendering_method() != "forward_plus"
	post.set_shader_parameter("gl_depth", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	RenderingServer.global_shader_parameter_set("g_shader_lamps", 1.0 if shader_lamps else 0.0)
	build()
	get_viewport().size_changed.connect(resize)
	resize()
	apply_tod()
	menu = Menu.new()
	add_child(menu)
	menu.new_walk.connect(func() -> void: player.x = spawn.x; player.z = spawn.y; player.yaw = spawn.z; player.pitch = 0.0; play())
	menu.resume.connect(func() -> void:
		if not playing: load_game()
		play())
	menu.save.connect(func() -> void: menu.say("Sparat" if save_game() else "Kunde inte spara"))
	menu.to_start.connect(func() -> void:
		save_game()
		playing = false
		if photo.on: act(KEY_C)
		menu.has_save = true
		menu.show_start())
	menu.changed.connect(ui_refresh)
	if shot.is_empty():
		menu.has_save = FileAccess.file_exists(SAVE)
		menu.show_start()
	else: playing = true
	if shot.has("menu"):  # --menu=start|pause|gallery: a menu screen for verification
		match shot.menu:
			"start": playing = false; menu.show_start()
			"pause": menu.show_pause()
			"gallery": menu.show_gallery()


var cutout: Shader


func material(cls: int, instanced: bool, line: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world.gdshader")
	if cls == WorldGenerator.MESH:  # only the cutout fence may discard: discard anywhere costs Apple GPUs their hidden-surface removal
		if not cutout:
			cutout = Shader.new()
			cutout.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define CUTOUT")
		m.shader = cutout
	m.set_shader_parameter("cls", cls)
	m.set_shader_parameter("instanced", instanced)
	m.set_shader_parameter("is_line", line)
	world_mats.append(m)
	return m


func build() -> void:  # world data from the generator -> nodes; the generator itself knows nothing about rendering
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json"))
	gen = WorldGenerator.new()
	var W: Dictionary = gen.build(D)
	for m in W.meshes: add_mesh(_mesh(Mesh.PRIMITIVE_TRIANGLES, m.verts, m.cols), material(m.cls, false, false))
	for m in W.lines:
		var c := PackedColorArray()
		c.resize(m.verts.size())
		c.fill(Color("#26282c"))
		add_mesh(_mesh(Mesh.PRIMITIVE_LINES, m.verts, c), material(m.cls, false, true))
	for g in W.inst:  # one MultiMesh per 128 m tile, so the camera and the sun's shadow only draw the tiles they see
		var mesh := _mesh(Mesh.PRIMITIVE_TRIANGLES, g.verts, PackedColorArray())
		var mat := material(g.cls, true, false)  # shared by every tile: world_mats gets L and WN each frame
		var tiles := {}
		for i in g.xforms.size():
			var o: Vector3 = g.xforms[i].origin
			var k := Vector2i(floori(o.x / 128.0), floori(o.z / 128.0))
			if not tiles.has(k): tiles[k] = []
			tiles[k].append(i)
		for k in tiles:
			var idx: Array = tiles[k]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true  # instance colour travels as custom data (see world.gdshader)
			mm.mesh = mesh
			mm.instance_count = idx.size()
			for j in idx.size():
				mm.set_instance_transform(j, g.xforms[idx[j]])
				mm.set_instance_custom_data(j, g.cols[idx[j]])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			if g.far > 0:
				mi.visibility_range_end = g.far
				mi.visibility_range_end_margin = 20.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			vp.add_child(mi)
	for p in W.lamps:
		heads.append(p)
		if shader_lamps: continue
		var s := SpotLight3D.new()  # Forward+ only: engine lamp light, no limit on how many light surfaces
		s.position = p
		s.rotation = Vector3(-PI / 2, 0, 0)
		s.light_color = LAMP_COL.linear_to_srgb()  # Godot linearises light colours; this hands the shader 04's numbers
		s.spot_range = 22
		s.spot_angle = 36
		s.spot_angle_attenuation = .6
		s.spot_attenuation = .4
		s.distance_fade_enabled = true
		s.distance_fade_begin = 140
		s.distance_fade_length = 30
		vp.add_child(s)
		lamp_lights.append(s)
	windows = W.windows
	for p in W.tails:
		tails.append(p)
		if shader_lamps: continue
		var o := OmniLight3D.new()
		o.position = p
		o.light_color = Color(1, .2, .14).linear_to_srgb()
		o.omni_range = 2.5
		o.omni_attenuation = 1.6
		vp.add_child(o)
		tail_lights.append(o)
	for pv in W.solids:
		var r := Rect2(pv[0], Vector2.ZERO)
		for q in pv: r = r.expand(q)
		solids.append([pv, r.grow(.5)])
	obstacles = W.obstacles
	player.x = W.spawn.x
	player.z = W.spawn.y
	player.yaw = W.spawn.z
	spawn = W.spawn


func _mesh(prim: int, v: PackedVector3Array, c: PackedColorArray) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if c.size(): a[Mesh.ARRAY_COLOR] = c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(prim, a)
	return am


func add_mesh(am: ArrayMesh, mat: ShaderMaterial) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	vp.add_child(mi)


func palette(ramps: Array) -> PackedVector3Array:  # one midpoint between neighbours, as in 04
	var out := PackedVector3Array()
	for r in ramps:
		for i in r.size():
			var c := Color(r[i])
			if i: out.append(_v(Color(r[i - 1]).lerp(c, .5)))
			out.append(_v(c))
	assert(out.size() <= NP, "palette too long")
	while out.size() < NP: out.append(out[0])
	return out


func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)
func _a(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])


# the sun's height and compass bearing in degrees for a day of the year and a local clock hour at Moheda (NOAA's approximation)
static func sun_pos(day: int, hour: float) -> Vector2:
	var tz := 2.0 if day >= 87 and day < 301 else 1.0  # summer time from the end of March to the end of October
	var g := TAU / 365.0 * (day - 1 + (hour - 12) / 24.0)
	var eqt := 229.18 * (.000075 + .001868 * cos(g) - .032077 * sin(g) - .014615 * cos(2 * g) - .040849 * sin(2 * g))
	var decl := .006918 - .399912 * cos(g) + .070257 * sin(g) - .006758 * cos(2 * g) + .000907 * sin(2 * g) - .002697 * cos(3 * g) + .00148 * sin(3 * g)
	var ha := deg_to_rad((hour * 60 + eqt + 4 * LON - 60 * tz) / 4 - 180)
	var lat := deg_to_rad(LAT)
	var el := asin(clampf(sin(lat) * sin(decl) + cos(lat) * cos(decl) * cos(ha), -1, 1))
	var az := atan2(sin(ha), cos(ha) * sin(lat) - tan(decl) * cos(lat)) + PI
	return Vector2(rad_to_deg(el), fposmod(rad_to_deg(az), 360))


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


func weather_name() -> String: return ["Klart", "Halvklart", "Molnigt", "Mulet"][clampi(int(state.cover * 4.0), 0, 3)]


func shot_tod(i: int) -> void:  # screenshots: the old preset index as a moment of the season's day
	var d: int = SEASONS[state.season].day
	state.cover = .95 if i == 2 else .3
	var want: float = [4.5, 0.0, 0.0, -4.5, -99.0][i]
	if i == 1 or i == 2: state.hour = 13.3; return
	if i == 4: state.hour = .5; return
	for k in 720:  # evening: the first minute the sun is below the wanted height
		var h := 12.0 + k / 60.0
		if sun_pos(d, h).x < want: state.hour = h; return
	state.hour = 23.9


func step_clock(dt: float) -> void:  # the game clock and the weather, dt in game seconds
	state.hour = fposmod(state.hour + dt / 3600.0, 24.0)
	sky.next -= dt
	if sky.next < 0:  # a new weather on the way: cover heads somewhere near where it is, the wind turns
		sky.next = wrng.randf_range(1200, 4000)
		sky.target = clampf(sky.target + wrng.randf_range(-.5, .5), 0, 1)
		sky.wind = Vector2.from_angle(wrng.randf() * TAU) * wrng.randf_range(3, 11)
	state.cover = move_toward(state.cover, sky.target, dt / 2400.0)
	sky.off += sky.wind * dt
	sky.haze = .6 * smoothstep(3.5, 5.0, state.hour) * (1 - smoothstep(7.0, 9.5, state.hour)) * (1 - state.cover)  # morning mist on clear days
	RenderingServer.global_shader_parameter_set("g_cloud_off", sky.off)


func apply_tod() -> void:
	var S: Dictionary = SEASONS[state.season]
	var sp := sun_pos(S.day, state.hour)
	var T := look(sp.x, state.cover)
	scene_ev = T.ev
	var lit: bool = T.lamp_i > .05  # blended looks give a trace of lamp light long before dusk; lights and windows only from a visible amount
	var el := deg_to_rad(sp.x)
	var az := deg_to_rad(sp.y)
	var sd := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))  # compass azimuth; north is -z
	var le := deg_to_rad(maxf(sp.x, 1.5))  # the light itself never comes from below the horizon
	var ld := Vector3(sin(az) * cos(le), sin(le), -cos(az) * cos(le))
	T.sun_i *= smoothstep(-1.5, 1.5, sp.x)
	sun.visible = T.sun_i > .01
	if sun.visible: sun.look_at_from_position(Vector3.ZERO, -ld, Vector3.UP)
	RenderingServer.global_shader_parameter_set("g_sun_dir", ld)
	RenderingServer.global_shader_parameter_set("g_cover", state.cover)
	var sc: Vector3 = _a(T.sun) * T.sun_i
	RenderingServer.global_shader_parameter_set("g_sun", sc)
	RenderingServer.global_shader_parameter_set("g_amb", _a(T.amb))
	RenderingServer.global_shader_parameter_set("g_gnd", _a(T.gnd))
	RenderingServer.global_shader_parameter_set("g_win", T.win)
	RenderingServer.global_shader_parameter_set("g_tail_on", 1.0 if lit else 0.0)
	RenderingServer.global_shader_parameter_set("g_grass", _v(Color(S.get("grass", "#000"))))
	RenderingServer.global_shader_parameter_set("g_leaf_a", _v(Color(S.get("la", "#000"))))
	RenderingServer.global_shader_parameter_set("g_leaf_b", _v(Color(S.get("lb", "#000"))))
	for k in ["gm", "lm", "bare", "snow"]: RenderingServer.global_shader_parameter_set("g_" + k, S.get(k, 0.0))
	post.set_shader_parameter("sun_dir", sd)
	post.set_shader_parameter("sun_col", _a(T.sun))
	post.set_shader_parameter("sun_i", T.sun_i)
	post.set_shader_parameter("amb", _a(T.amb))
	post.set_shader_parameter("fog_col", _v(Color(T.fog)))
	post.set_shader_parameter("sky_top", _v(Color(T.top)))
	post.set_shader_parameter("sky_hor", _v(Color(T.hor)))
	for k in ["rays", "srays", "lamp_i", "stars", "halo"]: post.set_shader_parameter(k, T[k])
	RenderingServer.global_shader_parameter_set("g_wet", minf(1.0, T.wet + S.get("wet", 0.0)))
	RenderingServer.global_shader_parameter_set("g_sky_hor", _v(Color(T.hor)))
	RenderingServer.global_shader_parameter_set("g_sky_top", _v(Color(T.top)))
	RenderingServer.global_shader_parameter_set("g_lamp_col", _v(LAMP_COL))
	RenderingServer.global_shader_parameter_set("g_lamp_i", T.lamp_i)
	RenderingServer.global_shader_parameter_set("g_fx", 1.0 if state.light else 0.0)
	post.set_shader_parameter("fog_d", T.fog_d * (1.0 - .45 * S.get("fall", 0.0)) * (1.0 - .55 * sky.haze))  # snowfall and morning mist thicken the haze
	post.set_shader_parameter("fall", S.get("fall", 0.0))
	post.set_shader_parameter("lamp_col", _v(LAMP_COL))
	post.set_shader_parameter("pal", palette(T.pal + S.get("ramps", []) + [METAL, PEAT]))
	post.set_shader_parameter("pal2", palette(T.pal2 + S.get("ramps", []) + [METAL, PEAT]))
	post.set_shader_parameter("pal_w", T.pal_w)
	post.set_shader_parameter("pal_on", 1.0 if state.pal else 0.0)
	post.set_shader_parameter("dith", 1.0 if state.dith else 0.0)
	post.set_shader_parameter("fx", 1.0 if state.light else 0.0)
	for s in lamp_lights:
		s.visible = lit and state.light
		s.light_energy = T.lamp_i
	var tl: Array[Vector3] = []
	for i in NT: tl.append(tails[i] if i < tails.size() and lit else Vector3(0, -1, 0))
	post.set_shader_parameter("TL", tl)
	var wk: float = roundf(T.win * 50) / 50 if lit else -1.0
	if wk != win_key:  # windows light up as it gets dark: refilter only when the share has moved
		win_key = wk
		lit_windows.clear()
		for w in windows: if w[2] < T.win and lit: lit_windows.append(Vector4(w[0].x, w[0].y, w[0].z, w[1]))
		if clock_rate == 0.0: frame_n = frame_n - frame_n % 10  # pick the nearest again on this frame (not while the clock runs: frame_n paces screenshots)
	for m in world_mats: m.set_shader_parameter("TL", tl)
	for o in tail_lights: o.visible = lit and state.light
	(view.material as ShaderMaterial).set_shader_parameter("grain", GRAIN[state.grain])
	cam_apply()
	draw_hud()


# exposure: the scene is graded as correctly exposed at the preset's EV (ISO 100); settings away from it brighten or darken the photo
func cam_apply() -> void:
	var L: Dictionary = PhotoCamera.CAM_LENSES[photo.lens]
	while PhotoCamera.APERTURES[clampi(photo.ap, 0, PhotoCamera.APERTURES.size() - 1)] < L.n0 - .05: photo.ap += 1
	photo.ap = clampi(photo.ap, 0, PhotoCamera.APERTURES.size() - 1)
	var N: float = PhotoCamera.APERTURES[photo.ap]
	var iso: float = PhotoCamera.ISOS[photo.iso]
	var ev := scene_ev
	if photo.auto:  # aperture priority: the shutter follows the meter
		var t := N * N / pow(2.0, ev) * 100.0 / iso
		var best := 0
		for i in PhotoCamera.SHUTTERS.size(): if absf(log(PhotoCamera.SHUTTERS[i] / t)) < absf(log(PhotoCamera.SHUTTERS[best] / t)): best = i
		photo.sh = best
	photo.sh = clampi(photo.sh, 0, PhotoCamera.SHUTTERS.size() - 1)
	var ev_set := log(N * N / PhotoCamera.SHUTTERS[photo.sh]) / log(2.0) - log(iso / 100.0) / log(2.0)
	photo.expo = pow(2.0, ev - ev_set)
	var on := 1.0 if photo.on else 0.0
	var open := clampf(1.0 - log(N / L.n0) / log(2.0) / 2.0, 0.0, 1.0)  # stopping down two stops clears vignetting, glow and swirl
	photo.af_uv = PhotoCamera.AF_POINTS[photo.afp]
	post.set_shader_parameter("cam_on", on)
	post.set_shader_parameter("f_m", L.f / 1000.0)
	post.set_shader_parameter("fnum", N)
	post.set_shader_parameter("af", photo.af)
	post.set_shader_parameter("focus_d", photo.focus)
	post.set_shader_parameter("af_uv", photo.af_uv)
	post.set_shader_parameter("expo", photo.expo)
	post.set_shader_parameter("iso_n", .015 * sqrt(iso / 100.0))
	post.set_shader_parameter("flare", L.flare)
	post.set_shader_parameter("swirl", L.get("swirl", 0.0) * open)
	post.set_shader_parameter("bubble", L.get("bubble", 0.0))
	post.set_shader_parameter("veil", L.get("veil", 0.0) * on)
	post.set_shader_parameter("tint", _a(L.get("tint", [1, 1, 1])))
	for m in [view.material, acc_rect.material]:
		m.set_shader_parameter("ca", L.ca * on)
		m.set_shader_parameter("vig", L.vig * (.25 + .75 * open) * on)
		m.set_shader_parameter("dist_k", L.dist * on)
		m.set_shader_parameter("glow", L.get("glow", 0.0) * open * on)
		m.set_shader_parameter("soft", L.get("soft", 0.0) * (.3 + .7 * open) * on)
		m.set_shader_parameter("fringe", L.get("fringe", 0.0) * on)
	acc_rect.material.set_shader_parameter("grain", 0.0)
	if photo_bar: photo_bar.visible = photo.on
	vf.queue_redraw()


func eye_to(v: float) -> void:  # raise the camera to the eye (or lower it): the picture shrinks into the eyepiece window
	photo.eye = v
	var fr := vf.frame_rect()
	view.position = fr.position
	view.size = fr.size
	vf.queue_redraw()


# the shutter: frames over the exposure time averaged (a slow shutter blurs walking and the hand's sway), then saved
func shoot() -> void:
	if photo.busy: return
	photo.busy = true
	photo.t0 = Time.get_ticks_msec()
	var t: float = PhotoCamera.SHUTTERS[photo.sh]
	var n := clampi(ceili(t * 60.0), 1, 16)  # shortcut: 8-bit averaging, so at most 16 frames; use_hdr_2d would allow more
	var am: ShaderMaterial = acc_rect.material
	for k in n:
		while (Time.get_ticks_msec() - photo.t0) / 1000.0 < t * k / n: await get_tree().process_frame
		am.set_shader_parameter("alpha", 1.0 / (k + 1))
		acc.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS if k == 0 else SubViewport.CLEAR_MODE_NEVER
		acc.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var img := acc.get_texture().get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var path: String = shot.get("shot", "")
	if not shot.has("shoot"):
		DirAccess.make_dir_recursive_absolute("user://photos")
		path = "user://photos/%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	img.save_png(path)
	photo.busy = false
	if shot.has("shoot"): get_tree().quit(); return
	review.texture = ImageTexture.create_from_image(img)
	review.visible = true
	hud.text += "\nSparad: " + ProjectSettings.globalize_path(path)
	await get_tree().create_timer(2.0).timeout
	review.visible = false


func clock_text() -> String:
	var d: int = SEASONS[state.season].day
	var m := 0
	var days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	while d > days[m]: d -= days[m]; m += 1
	return "%d %s %02d:%02d · %s%s" % [d, MONTHS[m], int(state.hour), int(fmod(state.hour, 1.0) * 60), weather_name(), " · tiden 1:1" if photo.slow else ""]


func draw_hud() -> void:
	hud.visible = state.hud and not (menu and menu.visible)
	vf.queue_redraw()
	if photo.on:
		hud.text = clock_text() + "   [%d fps]  C sänk kameran · mellanslag/klick ta bild · O objektiv · Q/E bländare · Z/X slutartid · I ISO · M auto/manuell · F AF/MF · N/högerklick/tryck AF-punkt · R/V/scroll fokus · J sakta tid" % Engine.get_frames_per_second()
		return
	hud.text = "%s · %s   [Godot %s, %d fps]\n%d rader · palett %s · dither %s · ljuseffekter %s · grain %s · %d mm\nWASD gå · Shift spring · C kamera · T +1 timme · U väder · Y årstid · P upplösning · K palett · B dither · L ljus · G grain · scroll brännvidd · H dölj" % [
		clock_text(), SEASONS[state.season].name, Engine.get_version_info().string, Engine.get_frames_per_second(), ROWS[state.rows],
		"på" if state.pal else "av", "på" if state.dith else "av", "på" if state.light else "av", GRAIN_N[state.grain], LENS[state.lens]]


func resize() -> void:
	var ws := get_viewport().get_visible_rect().size
	var th := mini(ROWS[state.rows], int(ws.y))
	vp.size = Vector2i(roundi(th * 1.5), th) if photo.on else Vector2i(roundi(ws.x * th / ws.y), th)  # photos are 3:2
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if menu: menu.size = ws
	eye_to(photo.eye)
	cam.fov = rad_to_deg(2 * atan(12.0 / (PhotoCamera.CAM_LENSES[photo.lens].f if photo.on else LENS[state.lens])))  # 24 mm high frame
	acc.size = vp.size
	RenderingServer.global_shader_parameter_set("g_pxk", 2 * tan(deg_to_rad(cam.fov) / 2) / th)  # metres per pixel per metre of distance


func blocked(x: float, z: float) -> bool:
	var q := Vector2(x, z)
	for s in solids:
		if not (s[1] as Rect2).has_point(q): continue
		var pv: PackedVector2Array = s[0]
		if Geometry2D.is_point_in_polygon(q, pv): return true
		for i in pv.size():
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, pv[i], pv[(i + 1) % pv.size()])) < .3: return true
	for o in obstacles:
		var dx := x - float(o.x)
		var dz := z - float(o.z)
		var c := cos(float(o.r))
		var s2 := sin(float(o.r))
		if absf(dx * c - dz * s2) < float(o.hw) + .3 and absf(dx * s2 + dz * c) < float(o.hl) + .3: return true
	return false


func _unhandled_input(e: InputEvent) -> void:
	if menu and menu.visible:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and menu.screen == "pause": menu.close(); play()
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if photo.on: act(KEY_V if e.button_index == MOUSE_BUTTON_WHEEL_UP else KEY_R); return  # manual focus
			state.lens = clampi(state.lens + (1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, LENS.size() - 1)
			resize(); draw_hud()
		elif photo.on and e.button_index == MOUSE_BUTTON_RIGHT: act(KEY_N)
		elif photo.on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: shoot()
		else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.yaw -= e.relative.x * .0025
		player.pitch = clampf(player.pitch - e.relative.y * .0025, -1.4, 1.4)
	elif e is InputEventScreenTouch:  # touch, as in 04: left half moves, right half looks
		if e.pressed:
			if e.position.x < get_viewport().get_visible_rect().size.x / 2 and touch.move < 0:
				touch.move = e.index; touch.mo = e.position
			elif touch.look < 0: touch.look = e.index; touch.lo = e.position
		else:
			if e.index == touch.look and photo.on and e.position.distance_to(touch.lo) < 12:  # a tap, not a look: focus there
				var fr := vf.frame_rect()
				var uv: Vector2 = (e.position - fr.position) / fr.size
				var best := 0
				for i in PhotoCamera.AF_POINTS.size(): if uv.distance_to(PhotoCamera.AF_POINTS[i]) < uv.distance_to(PhotoCamera.AF_POINTS[best]): best = i
				photo.afp = best
				photo.af = true
				apply_tod()
			if e.index == touch.move: touch.move = -1; touch.mx = 0.0; touch.mz = 0.0
			if e.index == touch.look: touch.look = -1
	elif e is InputEventScreenDrag:
		if e.index == touch.move:
			touch.mx = clampf((e.position.x - touch.mo.x) / 60.0, -1, 1)
			touch.mz = clampf((e.position.y - touch.mo.y) / 60.0, -1, 1)
		elif e.index == touch.look:
			player.yaw -= e.relative.x * .005
			player.pitch = clampf(player.pitch - e.relative.y * .005, -1.4, 1.4)
	elif e is InputEventKey and e.pressed and not e.echo: act(e.keycode)


func act(key: int) -> void:
	match key:
		KEY_T: state.hour = fposmod(state.hour + 1, 24)
		KEY_U:  # weather now: clear, half clear, cloudy, overcast
			sky.target = [.35, .6, .9, .05][clampi(int(state.cover * 4.0), 0, 3)]
			state.cover = sky.target
			sky.next = 2400.0
		KEY_Y: state.season = (state.season + 1) % SEASONS.size()
		KEY_P: state.rows = (state.rows + 1) % ROWS.size(); resize()
		KEY_K: state.pal = not state.pal
		KEY_B: state.dith = not state.dith
		KEY_L: state.light = not state.light
		KEY_G: state.grain = (state.grain + 1) % GRAIN.size()
		KEY_H: state.hud = not state.hud
		KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if playing: menu.show_pause()
		KEY_EQUAL: state.lens = (state.lens + 1) % LENS.size(); resize()  # touch button: step focal length, wrapping
		KEY_C:
			photo.on = not photo.on
			photo.slow = photo.slow and photo.on
			if photo.on: resize()
			var tw := create_tween()
			tw.tween_method(eye_to, photo.eye, 1.0 if photo.on else 0.0, .25).set_trans(Tween.TRANS_SINE)
			if not photo.on: tw.tween_callback(resize)
	if photo.on:
		match key:
			KEY_SPACE: shoot()
			KEY_J: photo.slow = not photo.slow
			KEY_O: photo.lens = (photo.lens + 1) % PhotoCamera.CAM_LENSES.size(); resize()
			KEY_Q: photo.ap -= 1
			KEY_E: photo.ap += 1
			KEY_Z: photo.sh += 1; photo.auto = false
			KEY_X: photo.sh -= 1; photo.auto = false
			KEY_I: photo.iso = (photo.iso + 1) % PhotoCamera.ISOS.size()
			KEY_M: photo.auto = not photo.auto
			KEY_F: photo.af = not photo.af
			KEY_BRACKETRIGHT, KEY_N: photo.afp = (photo.afp + 1) % PhotoCamera.AF_POINTS.size(); photo.af = true
			KEY_BRACKETLEFT: photo.afp = (photo.afp + PhotoCamera.AF_POINTS.size() - 1) % PhotoCamera.AF_POINTS.size(); photo.af = true
			KEY_R: photo.af = false; photo.focus = maxf(photo.focus / 1.25, .4)
			KEY_V: photo.af = false; photo.focus = minf(photo.focus * 1.25, 1000.0)
	apply_tod()


func play() -> void:
	playing = true
	menu.close()
	apply_tod()


func ui_refresh() -> void:  # a menu covers the HUD, the viewfinder marks and the touch buttons
	var free: bool = not menu.visible
	if touch_bar: touch_bar.visible = free
	if photo_bar: photo_bar.visible = free and photo.on
	vf.visible = free
	draw_hud()


# one save: where you stand, the preset and the camera. shortcut: plain JSON of these dictionaries; the persistence model is still a hypothesis
func save_game() -> bool:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f == null: return false
	var ph := photo.duplicate()
	for k in ["on", "busy", "t0", "eye", "af_uv", "expo", "slow"]: ph.erase(k)
	f.store_string(JSON.stringify({player = player, state = state, photo = ph}))
	return true


func load_game() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary: return
	for pair in [[player, d.get("player", {})], [state, d.get("state", {})], [photo, d.get("photo", {})]]:
		for k in pair[1]: if pair[0].has(k): pair[0][k] = int(pair[1][k]) if pair[0][k] is int else pair[1][k]  # JSON numbers come back as floats
	sky.target = state.cover  # the weather carries on from the saved sky instead of drifting back to the default
	resize()


func _notification(what: int) -> void:  # iPadOS may end a backgrounded app without warning, so save on the way out
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and playing: save_game()


func _process(dt: float) -> void:
	dt = minf(dt, .05)
	var sp := (6.0 if Input.is_key_pressed(KEY_SHIFT) else 2.2) * dt
	var f := (1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0)
	var s := (1.0 if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) else 0.0)
	f -= touch.mz
	s += touch.mx
	if playing and not menu.visible and clock_rate > 0:
		step_clock(dt * (1.0 if photo.slow else clock_rate))
		tick += dt
		if tick > .25: tick = 0.0; apply_tod()  # the light follows the clock four times a second
	if not playing or menu.visible:
		f = 0.0; s = 0.0
		if not playing: player.yaw += dt * .04  # start screen: a slow look round
	if frame_n == 0 and shot.has("at"):  # --at=x,z,heading_deg (heading 0 looks north, 90 east)
		var a: PackedStringArray = shot.at.split(",")
		player.x = float(a[0])
		player.z = float(a[1])
		player.yaw = -deg_to_rad(float(a[2]))
	if frame_n == 0 and shot.has("turn"): player.yaw += deg_to_rad(float(shot.turn))
	if frame_n == 0 and shot.has("walk"):
		player.x -= sin(player.yaw) * float(shot.walk)
		player.z -= cos(player.yaw) * float(shot.walk)
	var nx: float = player.x + (-sin(player.yaw) * f + cos(player.yaw) * s) * sp
	var nz: float = player.z + (-cos(player.yaw) * f - sin(player.yaw) * s) * sp
	if not blocked(nx, player.z): player.x = nx
	if not blocked(player.x, nz): player.z = nz
	cam.position = Vector3(player.x, 1.65 + gen.height(player.x, player.z), player.z)
	cam.rotation = Vector3(player.pitch, player.yaw, 0)
	if photo.busy:  # the hand drifts while the shutter is open, ~8 mrad a second
		var el: float = minf((Time.get_ticks_msec() - photo.t0) / 1000.0, PhotoCamera.SHUTTERS[photo.sh])  # never more than the exposure, however slow the frames
		cam.rotation += Vector3(sin(el * 2.3 + 1.0), sin(el * 3.1), 0) * .008 * el
	var me := cam.position
	heads.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(me) < b.distance_squared_to(me))
	var near: Array[Vector3] = []
	for i in NL: near.append(heads[i] if i < heads.size() else Vector3(0, -1, 0))
	post.set_shader_parameter("L", near)
	for m in world_mats: m.set_shader_parameter("L", near)
	if frame_n % 10 == 0:  # the nearest lit windows; thousands of them, so pre-filtered and not every frame
		var cand := lit_windows.filter(func(w: Vector4) -> bool: return absf(w.x - me.x) < 60 and absf(w.z - me.z) < 60)
		cand.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x - me.x, a.z - me.z).length_squared() < Vector2(b.x - me.x, b.z - me.z).length_squared())
		var wn: Array[Vector4] = []
		for i in NW: wn.append(cand[i] if i < cand.size() else Vector4(0, -1000, 0, 0))
		for m in world_mats: m.set_shader_parameter("WN", wn)
	frame_n += 1
	if frame_n % 30 == 0: draw_hud()
	if shot.has("shoot") and frame_n == int(shot.get("frames", "8")): shoot()
	elif shot.has("shot") and not shot.has("shoot") and frame_n == int(shot.get("frames", "8")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.shot)
		get_tree().quit()
