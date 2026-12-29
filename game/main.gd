# Somewhere: app shell. Viewport and low-res pipeline, walking, input, HUD, photo mode.
# The world comes from world/generator.gd; this file turns its data into nodes.
extends Node

const LENS := [14, 20, 24, 28, 35, 40, 50, 85]
const ROWS := [270, 360, 480]
const GRAIN := [0.0, .15, .3]
const GRAIN_N := ["av", "lätt", "medel"]

var state := {hour = 22.75, cover = .3, precip = 0.0, rain_kind = 1, moist = 0.0, soak = 0.0, fog = 0.0, odd = 0.0, parch = 0.0, season = 0, day = 0, rows = 2, lens = 3, pal = true, dith = true, light = true, hud = true, grain = 2}  # 04's baseline: blue hour (D-002), the sun at about -5° on the summer day
var vp: SubViewport
var ground := Node3D.new()  # all that is drawn hangs under it (_near_zero)
var cam: Camera3D
var post: ShaderMaterial
var snow: Snow
var swarm: Swarm
var midge := 0.0  # how thick the swarms are, 0..1 (Swarm.amount)
var leaves: Leaves
var sward := preload("res://world/sward.gd").new()
var smoke: Smoke
var fountain: Fountain
var steam := Steam.new()
var spray: Spray
var dust: Dust
var motes: Motes
var prints: Footprints
var view: TextureRect
var hud: Label
var sun: DirectionalLight3D
var walker := Walker.new()
const SoundScape = preload("res://audio.gd")
const MusicNode = preload("res://music.gd")
var audio: SoundScape
var music: Node
var music_on := true
var snd := {kind = "grass", water = 0.0, house = 0.0}  # what the ears ask the world, a few times a second
var player := {x = 0.0, z = 0.0, yaw = 0.0, pitch = 0.0}
var foot := INF  # the walker's feet last frame: over or under a deck (walk_height); INF takes the deck
var traffic  # Traffic: cars on the roads of Moheda (none on the fjäll: no roads)
var drive_mode := "auto" if "--drive-powertrain=auto" in OS.get_cmdline_user_args() else "weighted" if "--drive-feel=weighted" in OS.get_cmdline_user_args() else "original"
var moped
var car  # Car: the player's own (car.gd); null where there are no roads
var by_moped := false
var at_car := false  # near enough to get in, or in it
var train  # Train: the passing train on Moheda's main line (#58)
var discoveries: Discoveries
var finch_clock := -1.0  # day and hour when show_finches was last told, -1 a new place
var ducks  # Ducks: the mallards on the towns' rivers and lakes
var town_life
var oddities
var moose
var festivals
var world: WorldView  # the generator's data as nodes, lamps and window light
var area := "moheda"  # which map (areas.gd)
var camera: PhotoCamera  # exposure, lens effects and the shutter (cam is the 3D camera)
var sky: Atmosphere  # the look: sun, seasons, clock, weather
var clock_rate := Atmosphere.RATE  # 0 in screenshot mode
var tick := 0.0
var note := ""  # the last photo's save result, shown under the HUD for a moment
const Route := preload("res://route.gd")
var route = null  # a walk being replayed through the input path (#63): --route=<fixture>, or start_route() from a test
var route_out := {}  # the last replay's result
var resize_pending := false  # the window changed while the shutter was open
var shots := 0  # pictures taken; a review timer only hides its own picture
var shot := {}  # screenshot mode for verification: --shot=path [--tod=n --season=n --frames=n --turn=deg --walk=m]
var frame_n := 0
var mist_at := Vector2.INF  # where the mist's floor was last measured (mist_floor)
var touch := {move = -1, look = -1, mx = 0.0, mz = 0.0, mo = Vector2.ZERO, lo = Vector2.ZERO, far = {}}  # far: finger index -> has moved beyond TAP
const BUSY_KEYS := [KEY_O, KEY_Q, KEY_E, KEY_Z, KEY_X, KEY_I, KEY_M, KEY_TAB, KEY_F, KEY_N, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_C, KEY_P, KEY_PLUS, KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]
const FINE := .07  # the arrow keys' share of the walking pace with the camera up: about 15 cm a second, to set the picture (#43)
const TAP := 12.0  # px a finger may wander and still be a tap
var photo := {body = 0, on = false, lens = 1, ap = 3, sh = 6, iso = 1, auto = true, comp = 0, af = true, focus = 5.0, afp = 7, af_uv = Vector2(.5, .5), eye = 0.0, busy = false, expo = 1.0, slow = false, tripod = false}
var acc: SubViewport  # the photo: frames of the exposure averaged here, lens effects included
var acc_rect: TextureRect
var film := {}  # the rest of the photo's layers (photo_camera.gd expose())
var vf: Viewfinder  # viewfinder marks
var review: TextureRect  # the last photo, shown a moment after the shutter
var photo_bar: Control  # touch: shutter, focus, aperture and shutter time down the right edge in photo mode
var car_btn: Button  # and the car, when by it
var touch_bar: Control  # touch: map, camera and menu while walking
var touch_ui: MarginContainer  # every touch control, inside the screen's safe area
var more: GridContainer  # touch: the rest, behind Mer
var more_open := false
var more_btns: Array[Button] = []  # the two Mer toggles, walking and in photo mode
var help := false  # F1: the key help
var diag := false  # F3: fps, rendering flags and the developer's look keys
var info_until := 0  # ticks_msec: place, time and weather shown until then (on arrival and when they change, not every minute)
var seen := ""  # the place, season and weather last shown
var map: Map  # the paper map in the hand (M)
var menu: Menu
var playing := false  # false on the start screen: the camera turns slowly at the spawn
const Journeys := preload("res://journeys.gd")
const Discoveries := preload("res://discoveries.gd")
const Trails := preload("res://trails.gd")
const FRESH := {hour = 22.75, cover = .3, precip = 0.0, rain_kind = 1, moist = 0.0, soak = 0.0, fog = 0.0, odd = 0.0, parch = 0.0, season = 0, day = 0}  # the conditions in `state` a walk starts from; the rest of it is how the game looks
var save_path := Journeys.session  # the walk being walked, or the one Fortsätt opens (journeys.gd)
var walk_id := ""  # the walk's own, from its first step and for good; its photos carry it
var free_mode := false  # free mode: time, weather and season at will, never a journey (D-009)
var moving := false  # on the way to another place or tile: no saving (place and position do not belong together yet), no second journey
const Traffic := preload("res://traffic.gd")
const Moped := preload("res://moped.gd")
const Car := preload("res://car.gd")
const Train := preload("res://train.gd")
const Ducks := preload("res://ducks.gd")
const Moose := preload("res://moose.gd")
const Festivals := preload("res://festivals.gd")
const Oddities := preload("res://oddities.gd")
const TownLife := preload("res://world/town/life.gd")
var pigment := 0.0  # set_pigment()
var stale := false  # the place was changed in the map editor since it was built: set_area builds it again
const Menu := preload("res://menu.gd")


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		shot[kv[0]] = kv[1] if kv.size() > 1 else ""
	var fixture := {}
	if shot.has("route"):  # --route=res://tests/routes/x.json [--realtime] [--trace=path]: its place and moment, unless given on the command line
		fixture = JSON.parse_string(FileAccess.get_file_as_string(shot.route)) if FileAccess.file_exists(shot.route) else {}
		if fixture.is_empty(): printerr("ROUTE cannot read ", shot.route); get_tree().quit(2); return
		fixture.file = shot.route
		for k in ["area", "hour", "season", "cover"]: if fixture.has(k) and not shot.has(k): shot[k] = str(fixture[k])
	if shot.size(): clock_rate = float(shot.get("rate", "0"))  # --rate=n: let the clock run in a screenshot
	if shot.has("area") and Areas.ALL.has(shot.area): use_area(shot.area)  # first of all: the sun's place decides what --tod finds
	if shot.has("stance"): walker.stance = int(shot.stance); walker.eye = Walker.EYE[walker.stance]  # --stance=0..2
	if shot.has("eye"): walker.eye = float(shot.eye)  # --eye=m: look from that height, over the roofs
	if shot.has("day"): state.day = int(shot.day); state.season = Atmosphere.season_on(state.day)  # --day=1..365: any day of the year
	if shot.has("season"): state.season = int(shot.season)  # first: --tod finds its moment on this season's day
	if shot.has("tod"): shot_tod(int(shot.tod))
	if shot.has("hour"): state.hour = float(shot.hour)
	if shot.has("cover"): state.cover = float(shot.cover)
	if shot.has("precip"): state.precip = float(shot.precip)  # --precip=1: rain, or snow in a cold season
	if shot.has("rain"): state.rain_kind = clampi(int(shot.rain), 0, Atmosphere.RAINS.size() - 1)  # --rain=0..3: drizzle, rain, showers, cloudburst
	state.moist = float(shot.get("moist", state.precip)) if shot.size() else state.moist  # --moist=n: the ground's wetness after rain (Atmosphere.step); a rain shot is wet
	if shot.size(): state.soak = float(shot.get("soak", state.moist))  # --soak=n: the ditches after days of rain (Atmosphere.ditches)
	if shot.has("odd"): state.odd = float(shot.odd)  # --odd=n: degrees over or under the date's normal (Atmosphere.temp)
	if shot.has("parch"): state.parch = float(shot.parch)
	if shot.has("fog"): state.fog = float(shot.fog)
	if shot.has("grain"): state.grain = int(shot.grain)
	if shot.has("nohud"): state.hud = false  # --nohud: no text on the picture (posters, trailer)
	if shot.has("photo"):  # --photo [--lens=i --ap=i --iso=i --sh=i --mf=metres --tripod]: photo mode for verification (--body=2: the rangefinder); --shoot takes the picture into --shot
		photo.on = true
		for k in ["lens", "ap", "iso", "comp"]: if shot.has(k): photo[k] = int(shot[k])
		if shot.has("sh"): photo.sh = int(shot.sh); photo.auto = false
		photo.tripod = shot.has("tripod")
		if shot.has("body"): photo.body = int(shot.body); photo.af = photo.body == 0  # --body=1: the manual camera
		if shot.has("mf"): photo.af = false; photo.focus = float(shot.mf)
		if shot.has("afp"): photo.afp = int(shot.afp)
		photo.eye = 1.0
	vp = SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.audio_listener_enable_3d = true  # the traffic is heard from the camera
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
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/film.gdshader")
	var out := film_layer(self, fm)  # a viewport is drawn after those in it, so each layer finds the one it reads ready in the same frame
	var mean := film_layer(out[0], fm.duplicate())
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/trail.gdshader")
	var trail := film_layer(out[0], tm)
	trail[0].transparent_bg = true  # cleared to black, not to the project's grey
	var frames := film_layer(mean[0], gm.duplicate())
	acc = frames[0]
	acc_rect = frames[1]
	for r in [acc_rect, trail[1]]: r.texture = vp.get_texture()
	mean[1].texture = acc.get_texture()
	out[1].texture = mean[0].get_texture()
	fm.set_shader_parameter("burnt", 1.0)
	fm.set_shader_parameter("trail", trail[0].get_texture())
	film = {out = out[0], mean = mean[0], mean_rect = mean[1], trail = trail[0], trail_rect = trail[1]}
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
	hud.theme = preload("res://ui/camera.tres")
	hud.theme_type_variation = &"CameraReadout"
	hud.add_theme_color_override("font_color", Color("#eef0ee"))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	hud.add_theme_font_size_override("font_size", 13)
	add_child(hud)
	map = Map.new()
	map.open = shot.has("map")  # --map: a screenshot with the map out
	add_child(map)
	if DisplayServer.is_touchscreen_available() or shot.has("touch"):  # buttons for the keys a tablet lacks; --touch: draw them in a screenshot
		build_touch()
		more_open = shot.has("more")  # --more: with the Mer panel open
	help = shot.has("legend")  # --legend, --diag: the key help and the diagnostics in a screenshot
	diag = shot.has("diag")

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true  # bloom of what post.gdshader puts over 1 (sun, lamps, glints, lit windows): nothing else is that bright
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = .55
	env.glow_strength = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	pigment = float(shot.get("pigment", "0"))  # --pigment=0..1 (Experiment, #229)
	for l in [1, 2, 3, 4, 5]: env.set_glow_level(l, 1.0)  # wide: the glow spreads over many pixels
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	vp.add_child(ground)
	cam = Camera3D.new()
	cam.near = .3
	cam.far = 30000.0 if Atmosphere.fjall else 1800.0  # the fjäll shows peaks 25 km away; the haze takes them in long before that
	ground.add_child(cam)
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
	quad.layers = 2  # not seen by discoveries.gd's camera, whose own pass is on layer 3
	cam.cull_mask &= ~12  # nor the mirrors' sun
	quad.position = Vector3(0, 0, -1)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = .05
	sun.shadow_blur = 6.0  # soft shadow edges (with the filter quality in project.godot)
	sun.light_angular_distance = .5  # penumbra widening with distance from the caster where the renderer does PCSS
	sun.layers = 16
	var plain := DirectionalLight3D.new()  # the same sun without shadows, for the car's mirrors alone (cabin.gd): the shadow map drawn again was near half of what they drew
	plain.layers = 8
	sun.add_child(plain)
	ground.add_child(sun)
	sky = Atmosphere.new(state, post, sun)
	if shot.has("bank"): sky.bank = float(shot.bank)  # --bank=1: a shower cloud upwind, on its way; -1: downwind, drawing off
	if shot.has("wind"): sky.wind = Vector2(float(shot.wind), 0); sky.wind_to = sky.wind  # --wind=m/s: the weather's wind until it turns (midges keep off in more than ~5)
	if shot.has("aurora"): sky.aurora = float(shot.aurora); sky.aurora_to = sky.aurora; sky.aurora_next = 7200.0  # --aurora=0..1: northern lights, where and when they can be seen
	snow = Snow.new()
	ground.add_child(snow)
	swarm = Swarm.new()
	ground.add_child(swarm)
	ground.add_child(sward)
	leaves = Leaves.new()
	ground.add_child(leaves)
	spray = Spray.new()
	ground.add_child(spray)
	dust = Dust.new()
	ground.add_child(dust)
	smoke = Smoke.new()
	ground.add_child(smoke)
	fountain = Fountain.new()
	ground.add_child(fountain)
	motes = Motes.new()
	ground.add_child(motes)
	prints = Footprints.new()
	ground.add_child(prints)
	camera = PhotoCamera.new(photo, post, view.material, acc, acc_rect)
	camera.film = film

	post.set_shader_parameter("gl_depth", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	discoveries = Discoveries.new()
	add_child(discoveries)
	audio = SoundScape.new()
	add_child(audio)
	music = MusicNode.new()
	add_child(music)
	get_viewport().size_changed.connect(resize)
	resize()
	if not shot.is_empty() and not ["start", "places", "journeys", "editor"].has(shot.get("menu", "")):  # automation starts in its place; a player chooses one first and only that is built (#47)
		set_area(area)
		if traffic and shot.has("trafficnear"): traffic.near = float(shot.trafficnear)
		to_spawn()
		if traffic and shot.has("truck"):  # --truck=kind,s[,side[,ahead]]: that truck set off 30 m or more away s seconds ago; with side, you ride along and stand side m off its left (and ahead m in front) looking at it
			var tk: PackedStringArray = shot.truck.split(",")
			traffic.truck_kind = tk[0]
			traffic.truck_near = 30.0
			traffic.truck_t = 0.0
			var by := func(): for c in traffic.cars: if c.type == tk[0]: return c
			for i in int(float(tk[1] if tk.size() > 1 else "0") * 10):
				var c = by.call() if tk.size() > 2 else null
				traffic.tick(.1, Vector3(c.pos.x, 0, c.pos.y) if c else Vector3(player.x, 0, player.z), false, true, 12.0)
			var c = by.call()
			if tk.size() > 2 and c:
				var left := Vector2(cos(c.yaw), -sin(c.yaw))
				var ahead := float(tk[3]) if tk.size() > 3 else 0.0
				player.x = c.pos.x + left.x * float(tk[2]) + sin(c.yaw) * ahead
				player.z = c.pos.y + left.y * float(tk[2]) + cos(c.yaw) * ahead
				player.yaw = atan2(player.x - c.pos.x, player.z - c.pos.y)
		if traffic and shot.has("car"):  # --car=side,ahead[,1[,turn]]: stand side m to the left of a driving car and ahead m in front of it, looking across its road
			var by_car: PackedStringArray = shot.car.split(",")
			if shot.has("at"):
				player.x = float(shot.at.split(",")[0])
				player.z = float(shot.at.split(",")[1])
			var driving := []
			for i in 1200:  # with a third figure, 1: a car well on its way along a gravel road, and its dust
				traffic.tick(.1, Vector3(player.x, 0, player.z), false, true, 12.0)
				dust.tick(.1, traffic.cars, Vector3(player.x, 0, player.z), sky.road_dust(Atmosphere.season_look(sky.today())), world, traffic.hubs)
				driving = traffic.cars.filter(func(o: Dictionary) -> bool: return o.speed > 6.0 and absf(o.curvature) < .01 and (by_car.size() < 3 or (traffic.gen.on_gravel(o.pos) and traffic.gen.on_gravel(o.pos - Vector2(sin(o.yaw), cos(o.yaw)) * 40.0))))
				if i >= 59 and driving: break
			if driving:
				var o: Dictionary = driving[0]
				player.x = o.pos.x + cos(o.yaw) * float(by_car[0]) + sin(o.yaw) * float(by_car[1])
				player.z = o.pos.y - sin(o.yaw) * float(by_car[0]) + cos(o.yaw) * float(by_car[1])
				player.yaw = atan2(cos(o.yaw), -sin(o.yaw)) + (float(by_car[3]) if by_car.size() > 3 else .5)
		if shot.has("tree"):  # --tree=kind,m[,nth]: stand m metres from the nth (0: nearest) large tree of that kind (WorldGenerator.SPRUCE...), looking at it
			var tr: PackedStringArray = shot.tree.split(",")
			var gen: WorldGenerator = world.tiles[0].gen
			var me := Vector2(player.x, player.z)
			var big: Array = gen.trees[int(tr[0])].filter(func(o: Array) -> bool: return o[2] > .85)
			big.sort_custom(func(p: Array, q: Array) -> bool: return me.distance_squared_to(Vector2(p[0], p[1])) < me.distance_squared_to(Vector2(q[0], q[1])))
			var o: Array = big[int(tr[2]) if tr.size() > 2 else 0]
			var from := Vector2(o[0], o[1])
			for i in 16:  # from the south if one can stand there, else the nearest way round
				var a := (i + 1) / 2 * TAU / 16 * (1 if i % 2 else -1)
				var q := Vector2(o[0], o[1]) + Vector2(sin(a), cos(a)) * float(tr[1])
				if i == 0: from = q
				if [q, q.lerp(Vector2(o[0], o[1]), .35), q.lerp(Vector2(o[0], o[1]), .7)].any(func(m: Vector2) -> bool: return gen._house_dist(m, 1.5) < 1.5) or gen._wet(q.x, q.y): continue
				from = q
				break
			player.x = from.x
			player.z = from.y
			player.yaw = atan2(from.x - o[0], from.y - o[1])
		if fixture: start_route(fixture)
	apply_tod()
	menu = Menu.new()
	add_child(menu)
	menu.new_walk.connect(func(a: String, season: int, hour: float, free_: bool) -> void:
		if moving: return
		if not begin(free_): menu.show_start("Den förra promenaden gick inte att spara undan"); return
		await go_to(a, Vector2.INF)
		if car: car.put(null)
		if moped: moped.put(null)
		state.merge(FRESH, true)
		state.season = season
		state.hour = dusk(-4.5) if is_nan(hour) else hour
		sky.settle()
		to_spawn()
		play())
	menu.edited.connect(func(a: String) -> void: if a == area: stale = true)
	menu.resume.connect(resume_walk)
	menu.revisit.connect(revisit)
	menu.save.connect(func() -> void: menu.say("Sparat" if save_game() else "Kunde inte spara"))
	menu.to_start.connect(func() -> void:
		if save_path == Journeys.session and not free_mode: menu.show_end(); return  # keep it as a journey or not: the player's choice
		if save_game(): leave()
		else: menu.say("Kunde inte spara: promenaden är kvar här"))
	menu.ask_rest.connect(func() -> void: menu.show_rest(rests()))
	menu.rest.connect(rest)
	menu.keep.connect(func() -> void:
		var to := Journeys.keep() if save_game() else ""
		if to == "": menu.say("Kunde inte spara: promenaden är kvar här"); return
		save_path = to
		leave())
	menu.discard.connect(func() -> void:  # the walk only: its photos are the profile's
		if FileAccess.file_exists(save_path) and DirAccess.remove_absolute(save_path) != OK: menu.say("Kunde inte ta bort promenaden"); return
		save_path = Journeys.latest()
		leave())
	menu.open_journey.connect(func(path: String) -> void:
		if moving: return
		save_path = path
		resume_walk())
	menu.journeys_changed.connect(func() -> void:
		save_path = Journeys.latest()
		menu.has_save = FileAccess.file_exists(save_path))
	menu.lens_chosen.connect(func(i: int) -> void:
		photo.lens = i
		resize()
		apply_tod())
	menu.visor_changed.connect(func() -> void:
		if car and car.cabin: car.cabin.refresh_print())
	menu.charm_chosen.connect(func(id: String) -> void:
		if car and car.cabin: car.cabin.hang(id))
	menu.cabin_chosen.connect(func(style: String) -> void:
		if car: car.set_cabin_style(style))
	menu.drive_chosen.connect(func(mode: String) -> void:
		drive_mode = mode
		if car: car.set_drive_mode(mode))
	menu.changed.connect(ui_refresh)
	if shot.is_empty():
		save_path = Journeys.latest()
		menu.has_save = FileAccess.file_exists(save_path)
		menu.show_start()
	else: free_mode = true; playing = true; announce()
	if shot.has("switch"):  # --switch=area: build another area after the first (verifies choosing a place from the menu)
		set_area(shot.switch)
		to_spawn()
	if shot.has("menu"):  # --menu=start|places|journeys|journal|bingo|end|rest|editor|pause|gallery|lenses: a menu screen for verification
		match shot.menu:
			"start": playing = false; menu.show_start()
			"places": playing = false; menu.show_places()
			"editor": playing = false; menu.show_editor(area)
			"journeys": playing = false; menu.show_journeys()
			"journal": menu.back_to = "pause"; menu.show_journal()
			"end": menu.show_end()
			"rest": menu.show_rest(rests())
			"pause": pause_menu()
			"gallery": menu.show_gallery()
			"bingo": menu.back_to = "pause"; menu.show_bingo()
			"lenses": menu.show_lenses(photo.lens)


func begin(free_: bool) -> bool:  # a new walk in the session's place; false if the one there could not be moved out of the way
	if not Journeys.make_way(): return false
	save_path = Journeys.session
	walk_id = Journeys.new_id()
	free_mode = free_
	return true


func rests() -> Array:  # [name, hour] to rest until, the soonest first; no dawn or blue hour where the sun does not pass
	var a := [["Gryning", Atmosphere.sun_at(sky.today(), -4.5, true)], ["Middag", 12.0], ["Kväll", 19.0], ["Blå timmen", Atmosphere.sun_at(sky.today(), -4.5, false)]].filter(func(x: Array) -> bool: return not is_nan(x[1]))
	a.sort_custom(func(x: Array, y: Array) -> bool: return Atmosphere.hours_to(state.hour, x[1]) < Atmosphere.hours_to(state.hour, y[1]))
	return a.map(func(x: Array) -> Array: return [x[0], x[1], Atmosphere.moment_text(sky.today() % 365 + 1 if x[1] <= state.hour else sky.today(), x[1])])


func rest(hour: float) -> void:  # anywhere, for now (#80): the time goes by in the dark, the place and the walker as they were
	if moving or not playing: return
	moving = true
	menu.resting()
	await get_tree().create_timer(1.2).timeout
	sky.rest(hour)
	moving = false
	play()


func leave() -> void:  # from a walk to the start screen
	playing = false
	camera.cancel()
	if photo.on: act(KEY_C)
	menu.has_save = FileAccess.file_exists(save_path)
	menu.show_start()


func go_to(a: String, p: Vector2) -> void:  # the place a, with the tile that holds p, built behind the loading screen if it is not there
	moving = true
	photo.tripod = false
	if car: car.get_out()
	if moped: moped.get_out()
	var other := a != area or world == null or stale
	if other or (p.is_finite() and world.needs_tile(p)):
		menu.loading(Areas.ALL[a].name)
		await get_tree().process_frame  # the loading text gets drawn before the world is built
		await get_tree().process_frame
		if other: set_area(a, p)
		else: await world.load_at(p)
	moving = false


func resume_walk() -> void:  # Fortsätt: from the pause menu, or the saved walk from the start screen
	if moving: return
	if playing: play(); return
	var d := Journeys.read(save_path)
	if d.err: menu.show_start(d.err); return  # no world is built and the file is left alone
	var note_ := await load_game(d)
	play()
	if note_: flash(note_)


func revisit(r: Dictionary, compose: bool) -> void:  # back to where a photo was taken (#41): same place or another; today's light and weather stay. To another place it is a walk of its own, in free mode: a journey stays where it is
	var a = r.get("area")
	var num := func(k: String, or_else: float) -> float:
		var v = r.get(k)
		return float(v) if (v is float or v is int) and is_finite(float(v)) else or_else
	var p := Vector2(num.call("x", NAN), num.call("z", NAN))
	if not (a is String and Areas.ALL.has(a)) or not p.is_finite(): menu.say("Bilden säger inte var den togs"); return
	if moving: return
	camera.cancel()
	var moved_place: bool = a != area or world == null
	var own: bool = not playing or (a != area and not free_mode)
	if own and playing and not save_game(): menu.say("Kunde inte spara: promenaden är kvar här"); return
	await go_to(a, p)
	if state.day: state.season = Atmosphere.season_on(state.day)  # the fjäll's autumn comes earlier
	var q := free_spot(p)
	var lost := not q.is_finite()
	if lost:  # the spot is inside something now (the world changed) or off the map
		if not moved_place: menu.say("Platsen går inte att nå"); return
	if own and not begin(true): playing = false; menu.show_start("Den förra promenaden gick inte att spara undan"); return
	if lost:
		to_spawn()
		q = Vector2(player.x, player.z)
	player.x = q.x
	foot = INF  # a new place or start: the level comes afresh
	player.z = q.y
	walker.vel = Vector2.ZERO
	if compose:
		player.yaw = num.call("yaw", player.yaw)
		player.pitch = clampf(num.call("pitch", 0.0), -1.4, 1.4)
		walker.stance = clampi(int(num.call("stance", 0.0)), 0, 2)
		walker.eye = Walker.EYE[walker.stance]
		var b := PhotoCamera.BODIES.find(r.get("body"))
		if b >= 0: photo.body = b
		var l := PhotoCamera.CAM_LENSES.map(func(L: Dictionary) -> String: return L.name).find(r.get("lens"))
		if l < 0: l = PhotoCamera.CAM_LENSES.map(func(L: Dictionary) -> float: return L.f).find(num.call("mm", 0.0))  # renamed lens: the same focal length
		if l >= 0: photo.lens = l
		if r.get("af") is bool: photo.af = r.af
		if not photo.af: photo.focus = num.call("focus_m", photo.focus)
		PhotoCamera.sane(photo)
		if not photo.on: act(KEY_C)
		else: resize()  # the lens or body may have changed the field of view
	menu.close()
	play()
	var off := q.distance_to(p)
	flash("Platsen gick inte att nå: vid starten" if lost else "Där bilden togs" + (" (%.1f m bredvid)" % off if off > .05 else ""))


func flash(t: String) -> void:  # a line on the HUD for a few seconds, even with the HUD hidden
	note = t
	draw_hud()
	await get_tree().create_timer(4.0).timeout
	if note == t: note = ""; draw_hud()


func free_spot(p: Vector2) -> Vector2:  # p, or the nearest free point within 5 m (rings of .5 m, 16 bearings); NAN if there is none
	for ring in 11:
		for k in (1 if ring == 0 else 16):
			var q := p + Vector2.from_angle(k * TAU / 16.0) * ring * .5
			if world.inside(q.x, q.y) and not world.blocked(q.x, q.y): return q
	return Vector2(NAN, NAN)


func start_route(fx: Dictionary) -> void:  # stand at the fixture's start; _process then walks it frame by frame
	route = Route.new(fx)
	route.realtime = shot.has("realtime")
	var a: Array = fx.at
	player.x = float(a[0])
	foot = INF  # a new place or start: the level comes afresh
	player.z = float(a[1])
	player.yaw = -deg_to_rad(float(a[2]))
	player.pitch = 0.0
	walker.stop()
	walker.stance = int(fx.get("stance", 0))
	walker.eye = Walker.EYE[walker.stance]
	if world.blocked(player.x, player.z): route._fail("start", {name = "start"}, Vector2(player.x, player.z), float(a[2]), "the start is inside something")


func end_route() -> void:  # the result and the whole trace to a file; from the command line the exit code says pass or fail
	var res: Dictionary = route.finish()
	res.backend = RenderingServer.get_current_rendering_method() + (" (headless)" if DisplayServer.get_name() == "headless" else "")
	res.build = "Godot %s, Somewhere v%s" % [Engine.get_version_info().string, Menu.VERSION]
	res.repro = "godot --headless --path game -- --route=%s" % route.r.get("file", "<fixture>")
	var path: String = shot.get("trace", "user://route_%s.json" % res.route)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({result = res, events = route.events, trace = route.trace}))
	print("ROUTE ", JSON.stringify(res))
	route_out = res
	route = null
	if shot.has("route"): get_tree().quit(0 if res.ok else 1)


func to_spawn() -> void:
	player.x = world.spawn.x
	foot = INF  # a new place or start: the level comes afresh
	player.z = world.spawn.y
	player.yaw = world.spawn.z
	player.pitch = 0.0


func use_area(a: String) -> void:
	area = a
	Atmosphere.lat = Areas.ALL[a].lat  # the sun and the clock follow the map's place
	Atmosphere.lon = Areas.ALL[a].lon
	Atmosphere.haze_k = Areas.ALL[a].haze
	Atmosphere.fjall = Areas.ALL[a].fjall
	if cam: cam.far = 30000.0 if Atmosphere.fjall else 1800.0


func set_area(a: String, at := Vector2.INF) -> void:  # another place: the old world's nodes go and the new one is built; at: where you will stand, if not at the spawn (its tiles are built first)
	if a == area and world and not stale: return
	stale = false
	camera.cancel()
	use_area(a)
	if world:  # the old place goes before the new one is built, so the two are never in memory together (#60: Moheda then Jokkmokk peaked at 543 MiB)
		world.close()
		world.root.free()
	traffic = null
	car = null
	moped = null
	train = null
	ducks = null
	town_life = null
	oddities = null
	moose = null
	festivals = null
	world = null
	world = WorldView.new(ground, post)
	mist_at = Vector2.INF
	finch_clock = -1.0
	world.sync = not shot.is_empty() and not shot.has("stream")  # automation: a tile you near is built in that frame, so every run draws the same; --stream: as in play
	if (shot.is_empty() or shot.has("built")) and not OS.has_feature("web"): world.built_dir = "user://built"  # --built: in automation too; the web has no room for it
	world.stream = not shot.has("bench")  # the bench keeps measuring every tile of the place in view (tests/bench.sh's budgets)
	if not at.is_finite() and shot.has("at"): at = Vector2(float(shot.at.split(",")[0]), float(shot.at.split(",")[1]))
	world.build(a, at)
	map.setup(world, Atmosphere.fjall)
	world.tile_added.connect(map.add_tile)
	if not Atmosphere.fjall:
		traffic = Traffic.new(world)
		world.tile_added.connect(traffic.add_tile)
		car = Car.new(world, traffic)
		if a == "moheda": moped = Moped.new(world, traffic)
		if car.home:
			car.set_drive_mode(drive_mode)
			if menu: car.set_cabin_style(menu.cabin_style)
		ducks = Ducks.new(world, world.gen.out.ducks)
		if shot.has("bus"):  # --bus=s: a bus set off just before the stop s seconds ago (8: waiting there)
			traffic.bus_far = 0.0
			traffic.bus_t = 0.0
			for i in int(float(shot.bus) * 10): traffic.tick(.1, Vector3(player.x, 0, player.z), false, true, 12.0)
		town_life = TownLife.new(world)
		oddities = Oddities.new(world)
		moose = Moose.new(world)
		festivals = Festivals.new(world)
	if a == "moheda":
		train = Train.new(world)
		if shot.has("train"): train.start(String(shot.get("trainmodel", "x2000")), float(shot.train), 1.0)  # --train=m: a train now, its front m along the line (--trainmodel=)
	apply_tod()


func film_layer(parent: Node, mat: ShaderMaterial) -> Array:  # [viewport, the rect that fills it with a texture through mat], drawn only when asked
	var v := SubViewport.new()
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	parent.add_child(v)
	var r := TextureRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.material = mat
	v.add_child(r)
	return [v, r]


func shot_tod(i: int) -> void:  # screenshots: the old preset index as a moment of the season's day
	state.cover = .95 if i == 2 else .3
	var want: float = [4.5, 0.0, 0.0, -4.5, -99.0][i]
	if i == 1 or i == 2: state.hour = 13.3; return
	if i == 4: state.hour = .5; return
	state.hour = dusk(want)


func dusk(want: float) -> float:  # evening on the season's own day: the first minute the sun is below the wanted height
	var h := Atmosphere.sun_at(Atmosphere.day_of(state.season), want, false)
	return 23.9 if is_nan(h) else h


func set_pigment(k: float) -> void:  # Experiment (#229): the light changes the surfaces' colour, and everything bright glows, not only what is over 1
	pigment = k
	RenderingServer.global_shader_parameter_set("g_pigment", k)
	var env := vp.find_world_3d().environment
	var sunny := smoothstep(9.0, 12.0, sky.scene_ev)  # most at dusk and night (lamps, windows are small), least in a low sun, where whole walls glow and would drown the picture
	var noon := smoothstep(12.0, 15.0, sky.scene_ev)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN if k > 0.0 else Environment.GLOW_BLEND_MODE_ADDITIVE  # never burns out what it lies over
	env.glow_hdr_threshold = lerpf(1.0, lerpf(.55, .5, sunny), k)
	env.glow_hdr_scale = lerpf(2.0, lerpf(.7, .6, sunny), k)
	env.glow_intensity = lerpf(.55, lerpf(lerpf(.6, .2, sunny), .28, noon), k)


func apply_tod() -> void:
	sky.apply()
	snow.set_fall(sky.fall, sky.rain, sky.drop)
	var LS := Atmosphere.season_look(sky.today())
	var lk := .3 if Atmosphere.fjall else 1.0  # the fjäll has dwarf birch only
	leaves.set_amounts(0.0 if Atmosphere.fjall else LS.get("leaf", 0.0), LS.get("litter", 0.0) * lk)  # no falling leaves above the tree line
	if world:
		world.show_snow(LS.get("snow", 0.0) > .1)
		world.show_yule(Atmosphere.yule(sky.today(), 0.0, true).x > 0.0)
	if world and world.apply_lighting(sky, state.light) and clock_rate == 0.0: frame_n = frame_n - frame_n % 10  # pick the nearest windows again on this frame (not while the clock runs: frame_n paces screenshots)
	(view.material as ShaderMaterial).set_shader_parameter("grain", GRAIN[state.grain])
	if pigment > 0.0: set_pigment(pigment)
	camera.apply(sky.scene_ev)
	touch_refresh()
	if playing and info_key() != seen:  # the place, season or weather changed: say so, but a sky wavering between two names at most once a minute
		if Time.get_ticks_msec() > info_until + 60000: announce()
		else: seen = info_key()
	draw_hud()


func eye_to(v: float) -> void:  # raise the camera to the eye (or lower it): the picture shrinks into the eyepiece window
	photo.eye = v
	var fr := vf.frame_rect()
	view.position = fr.position
	view.size = fr.size
	vf.queue_redraw()


func shoot() -> void:  # the picture is saved and shown for a moment
	if photo.busy: return
	if photo.tripod: walker.eye = Walker.EYE[walker.stance]  # at its height, not still on the way there
	audio.shutter(PhotoCamera.SHUTTERS[photo.sh])
	var rec := capture_record()  # as the shutter opens: walking on during a long exposure does not move it
	var seen_things: Array = []
	if Journeys.counts(rec) or shot.has("look"):
		var there := {domherre = world.finch_spots()}
		var j := Discoveries.journal()
		for id in there.keys(): if j.has(id) or j.has("err"): there.erase(id)  # it is in the journal already
		if not discoveries.busy: discoveries.look(cam, float(vp.size.x) / vp.size.y, there, seen_things)  # beside the exposure: it sees what the opening shutter sees
	if photo.body == 2:  # the rangefinder takes the picture through the lens, not through its finder window
		photo.busy = true
		lens_fov()
		apply_tod()
		await RenderingServer.frame_post_draw
	var img: Image = await camera.expose()
	if photo.body == 2: lens_fov(); apply_tod()  # back to the finder window, also after a cancel
	if resize_pending: resize_pending = false; resize()
	if img == null: return  # cancelled: the walk ended or the place changed
	while discoveries.busy: await get_tree().process_frame
	if shot.has("shoot"):
		if shot.has("look"): print("in the picture: ", seen_things)  # --shoot --look: what a photo would put in the journal
		img.save_png(shot.shot); get_tree().quit(); return
	var path := Menu.save_photo(img, Menu.PHOTOS, Time.get_datetime_string_from_system().replace(":", "-"))
	var noted := path != "" and Menu.save_record(path, rec)
	var found := PackedStringArray()
	for id: String in seen_things if path else []:
		if Discoveries.enter(id, rec, path): found.append(Discoveries.KINDS[id].name.to_lower())
	shots += 1
	var me := shots
	review.texture = ImageTexture.create_from_image(img)
	review.visible = true
	note = ("Sparad: " + ProjectSettings.globalize_path(path) + ("" if noted else " (utan anteckning)")) if path else "Kunde inte spara bilden"
	draw_hud()
	await get_tree().create_timer(2.0 if path else 5.0).timeout
	if me != shots: return  # a newer picture is on show
	review.visible = false
	note = ""
	draw_hud()
	if found: flash("Ny i fältjournalen: " + ", ".join(found))


func capture_record() -> Dictionary:  # where, when and how a photo is taken, kept beside it so the spot can be found again (#40)
	var L: Dictionary = PhotoCamera.CAM_LENSES[photo.lens]
	return {v = 1, walk = walk_id, free = free_mode, area = area, x = player.x, z = player.z, eye_y = cam.position.y, yaw = player.yaw, pitch = player.pitch, stance = walker.stance,
		season = state.season, day = sky.today(), hour = state.hour, weather = sky.weather_name(), cover = state.cover, precip = state.precip, fog = state.fog,
		lens = L.name, mm = L.f, body = PhotoCamera.BODIES[photo.body], f = PhotoCamera.APERTURES[photo.ap], s = PhotoCamera.SHUTTERS[photo.sh],
		iso = PhotoCamera.ISOS[photo.iso], auto = photo.auto, af = photo.af, focus_m = null if photo.af else photo.focus}  # AF depth is measured in the shader: no distance to give


func clock_text() -> String: return sky.clock_text() + (" · tiden 1:1" if photo.slow else "")


func info_key() -> String: return "%s|%d|%d|%s" % [here(), state.season, sky.today(), sky.weather_name()]


func announce() -> void:  # place, time and weather on the HUD for a few seconds
	seen = info_key()
	info_until = Time.get_ticks_msec() + 6000
	draw_hud()


func here() -> String:  # the place one is in: on a road between places, the town or village one is by, else the start's name with the road's
	var along := Areas.names(area)
	for n: String in along: if along[n].distance_to(Vector2(player.x, player.z)) < (1300.0 if n in ["Moheda", "Vrigstad", "Jönköping", "Växjö"] else 700.0): return n
	return Areas.ALL[area].name if along.is_empty() else "Växjö–Jönköping"


func draw_hud() -> void:  # quiet by default: what changed for a moment, the help (F1) and the diagnostics (F3) on demand, save messages always
	vf.queue_redraw()
	var lines := PackedStringArray()
	if state.hud:  # H or --nohud: a clean picture
		if Time.get_ticks_msec() < info_until: lines.append("%s · %s · %s%s" % [here(), clock_text(), Atmosphere.SEASONS[state.season].name, "" if help else "   Hjälp: Mer" if touch_ui else "   F1 hjälp"])
		if help and photo.on: lines.append("C sänk kameran · mellanslag/klick ta bild · O objektiv · Tab kamerahus · Q/E bländare · Z/X slutartid · I ISO · piltangenter små steg\nM auto/manuell exponering · +/− ljusare/mörkare · F AF/MF · N/högerklick/tryck AF-punkt · R/V/scroll fokus · P stativ · J sakta tid · Esc meny · F1 dölj hjälpen")
		elif help: lines.append("WASD gå · Shift spring · Ctrl huka · Alt ligg · M karta · C kamera · E bilen · Esc meny · . musik\nH ren bild · F1 dölj hjälpen · F3 diagnostik")
		if help and touch_ui: lines.append("Pekskärm: vänster halva går, höger halva tittar; i sökaren väljer ett tryck AF-punkt")
		var rid := vp.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, diag or shot.has("bench"))
		if diag:  # what holds the frame rate down: over 16.7 ms in any of the three is under 60 fps (0: the device does not tell)
			var info := func(i: int) -> int: return RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, i) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, i)
			lines.append("Bildruta: skript %.1f ms · rita (CPU) %.1f ms · grafik (GPU) %.1f ms · %d ritanrop · %.2f M trianglar" % [script_ms, RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid),
				info.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), info.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6])
		if diag: lines.append("Godot %s · %s · %d fps · %s\n%d rader · palett %s · dither %s · ljuseffekter %s · grain %s · %d mm\nT +1 timme · U väder · Y årstid (fritt läge) · P upplösning · K palett · B dither · L ljus · G grain · F2 nytt ljus · F3 dölj" % [
			Engine.get_version_info().string, RenderingServer.get_current_rendering_method(), Engine.get_frames_per_second(), clock_text(), ROWS[state.rows],
			"på" if state.pal else "av", "på" if state.dith else "av", "på" if state.light else "av", GRAIN_N[state.grain], LENS[state.lens]])
	if note: lines.append(note)  # a save message or failure shows even with the HUD hidden
	hud.text = "\n".join(lines)
	hud.visible = not lines.is_empty() and not (menu and menu.visible)


func build_touch() -> void:  # compact: a few controls at hand, the rest behind Mer; every button presses a key through act()
	touch_ui = MarginContainer.new()
	touch_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE  # only the buttons take touches: the screen between them walks, looks and focuses
	add_child(touch_ui)
	var box := func(c: Container, v: int) -> Container:  # in a corner of the safe area
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.size_flags_horizontal = Control.SIZE_SHRINK_END
		c.size_flags_vertical = v
		for k in ["separation", "h_separation", "v_separation"]: c.add_theme_constant_override(k, 6)
		touch_ui.add_child(c)
		return c
	touch_bar = box.call(HBoxContainer.new(), Control.SIZE_SHRINK_END)
	for b in [["Mer", -1], ["Karta", KEY_M], ["Kamera", KEY_C], ["Meny", KEY_ESCAPE]]: touch_bar.add_child(touch_button(b[0], b[1], Vector2(84, 52)))
	car_btn = touch_button("Bilen", KEY_E, Vector2(84, 52))
	touch_bar.add_child(car_btn)
	touch_bar.move_child(car_btn, 0)
	photo_bar = box.call(VBoxContainer.new(), Control.SIZE_SHRINK_END)
	for row in [[["Ta bild", KEY_SPACE]], [["Nära", KEY_R], ["Långt", KEY_V]], [["f −", KEY_Q], ["f +", KEY_E]], [["Tid −", KEY_Z], ["Tid +", KEY_X]], [["Mer", -1], ["Sänk", KEY_C]]]:
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 6)
		for b in row:
			var btn := touch_button(b[0], b[1], Vector2(84, 72 if b[1] == KEY_SPACE else 52))
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(btn)
		photo_bar.add_child(h)
	var end := Control.new()  # sized in resize(): the column ends at the picture's foot, so the LCD strip under it stays readable
	end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_bar.add_child(end)
	more = box.call(GridContainer.new(), Control.SIZE_SHRINK_BEGIN)
	more.columns = 3
	# mode: p photo only, w walking only (the panel has room for five rows over the shutter button), "" both, d walking with the diagnostics on (instant time, weather and season are the developer's, D-009)
	for b in [["Objektiv", KEY_O, "p"], ["ISO", KEY_I, "p"], ["Auto / Man.", KEY_M, "p"], ["Kamerahus", KEY_TAB, "p"], ["AF / MF", KEY_F, "p"], ["AF-punkt", KEY_N, "p"], ["Sakta tid", KEY_J, "p"], ["Meny", KEY_ESCAPE, "p"],
			["Huka", KEY_CTRL, ""], ["Ligg", KEY_ALT, ""], ["Musik", KEY_PERIOD, "w"], ["Hjälp", KEY_F1, ""], ["Diagnostik", KEY_F3, "w"], ["Ren bild", KEY_H, ""], ["Stativ", KEY_P, "p"], ["Mörkare", KEY_MINUS, "p"], ["Ljusare", KEY_PLUS, "p"],
			["+1 h", KEY_T, "d"], ["Väder", KEY_U, "d"], ["Årstid", KEY_Y, "d"], ["Ljus", KEY_L, "d"], ["Nytt ljus", KEY_F2, "d"], ["Palett", KEY_K, "d"], ["Dither", KEY_B, "d"], ["Grain", KEY_G, "d"], ["Upplösn.", KEY_P, "d"]]:
		var btn := touch_button(b[0], b[1], Vector2(84, 52))
		btn.add_theme_font_size_override("font_size", 14)
		btn.set_meta("mode", b[2])
		more.add_child(btn)


func touch_button(text: String, key: int, size: Vector2) -> Button:  # key -1: the Mer toggle
	var btn := Button.new()
	btn.text = text
	btn.set_meta("key", key)
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = size
	btn.theme = preload("res://ui/camera.tres")
	if key < 0:
		btn.toggle_mode = true
		more_btns.append(btn)
		btn.toggled.connect(func(on: bool) -> void: more_open = on; touch_refresh())
	else: btn.pressed.connect(act.bind(key))
	btn.gui_input.connect(func(e: InputEvent) -> void:  # a finger presses it here: Godot 4.5's Button ignores touches without mouse emulation (off, project.godot), 4.7's takes them; taken first, it is one press on both
		if e is InputEventScreenTouch:
			if e.pressed:
				if btn.toggle_mode: btn.button_pressed = not btn.button_pressed
				else: btn.pressed.emit()
			btn.accept_event())
	return btn


func touch_refresh() -> void:  # which touch controls show: walking or photo mode, Mer open, the diagnostics; none over a menu
	if not touch_ui: return
	touch_ui.visible = not (menu and menu.visible)
	touch_bar.visible = not photo.on
	photo_bar.visible = photo.on
	car_btn.text = "Moppen" if by_moped else "Bilen"
	car_btn.visible = at_car
	more.visible = more_open
	for btn in more.get_children(): btn.visible = btn.get_meta("mode") in ["", "p" if photo.on else "w"] or (diag and not photo.on and btn.get_meta("mode") == "d")
	for btn in more_btns: btn.set_pressed_no_signal(more_open)


var bench := {}  # --bench: what a frame costs, looking round from the spawn (or --at); tests/bench.sh


func bench_step() -> void:  # 8 headings, HOLD frames each, the second half measured; prints one line per heading and a summary, then quits
	const HOLD := 20
	var rid := vp.get_viewport_rid()
	if bench.is_empty():
		RenderingServer.viewport_set_measure_render_time(rid, true)
		bench = {yaw = player.yaw, startup = Time.get_ticks_msec(), n = 0, cpu = 0.0, gpu = 0.0, proc = 0.0, draws = 0, prims = 0, objs = 0, sdraws = 0}
		print("BENCH area=%s  heading  objects  draws(view+shadow)  primitives(view+shadow)  cpu_ms  gpu_ms" % area)
	var h := (frame_n - 1) / HOLD
	var f := (frame_n - 1) % HOLD
	if f == 0: player.yaw = bench.yaw + h * TAU / 8.0
	if f < HOLD / 2: return
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	bench.cpu += cpu; bench.gpu += gpu; bench.proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0; bench.n += 1
	if f < HOLD - 1: return
	var info := func(t: int, i: int) -> int: return RenderingServer.viewport_get_render_info(rid, t, i)
	var V := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var SH := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var objs: int = info.call(V, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	var d: Array[int] = [info.call(V, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), info.call(SH, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]
	var p: Array[int] = [info.call(V, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), info.call(SH, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
	bench.objs = maxi(bench.objs, objs); bench.draws = maxi(bench.draws, d[0] + d[1]); bench.prims = maxi(bench.prims, p[0] + p[1])
	print("BENCH %7d %8d %8d+%-8d %9d+%-9d %7.2f %7.2f" % [h * 45, objs, d[0], d[1], p[0], p[1], cpu, gpu])
	if h < 7: return
	print("BENCH_SUMMARY area=%s startup_ms=%d max_objects=%d max_draws=%d max_primitives=%d cpu_ms=%.2f gpu_ms=%.2f process_ms=%.2f video_mb=%.0f" % [area, bench.startup, bench.objs, bench.draws, bench.prims,
		bench.cpu / bench.n, bench.gpu / bench.n, bench.proc / bench.n, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()


func resize() -> void:
	if photo.busy: resize_pending = true; return  # the picture keeps the size it was started at
	var ws := get_viewport().get_visible_rect().size
	var th := mini(ROWS[state.rows], int(ws.y))
	vp.size = Vector2i(roundi(th * 1.5), th) if photo.on else Vector2i(roundi(ws.x * th / ws.y), th)  # photos are 3:2
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if menu: menu.size = ws
	if touch_ui:  # 16 px in from the edge, more where a tablet's notch or home bar cuts in (a desktop window's work area is no safe area)
		var sa := Rect2(DisplayServer.get_display_safe_area()) if OS.has_feature("mobile") else Rect2(Vector2.ZERO, ws)
		var inset := [sa.position.x, sa.position.y, ws.x - sa.end.x, ws.y - sa.end.y]
		for i in 4: touch_ui.add_theme_constant_override(["margin_left", "margin_top", "margin_right", "margin_bottom"][i], 16 + maxi(0, int(inset[i])))
		photo_bar.get_child(-1).custom_minimum_size.y = ceilf(maxf(0.0, ws.y - vf.frame_rect(1.0).end.y - 16 - maxf(0.0, inset[3]) - 6))  # whole pixels: 4.5 rounds the buttons above onto the picture's last row
	eye_to(photo.eye)
	for v: SubViewport in [acc, film.out, film.mean, film.trail]: v.size = vp.size
	lens_fov()


func lens_fov() -> void:  # the field of view: the lens's, or the rangefinder's window (wider for long lenses) except while the shutter is open
	var f: float = PhotoCamera.CAM_LENSES[photo.lens].f
	if photo.body == 2 and not photo.busy: f = minf(f, PhotoCamera.RF_FINDER_F)
	cam.fov = rad_to_deg(2 * atan(12.0 / (f if photo.on else LENS[mini(state.lens, 2)] if driven() else LENS[state.lens])))  # 24 mm high frame; at the wheel 24 mm at most: a longer one is cramped, a wider one stretches the mirror and the posts
	RenderingServer.global_shader_parameter_set("g_pxk", 2 * tan(deg_to_rad(cam.fov) / 2) / vp.size.y)  # metres per pixel per metre of distance


func pause_menu() -> void:
	menu.drive_mode = drive_mode if car and car.home else ""
	menu.show_pause()


func _unhandled_input(e: InputEvent) -> void:
	if menu and menu.visible:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and menu.screen == "pause": menu.close(); play()
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and menu.screen in ["places", "journeys"]: menu.show_start()
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and menu.screen in ["end", "rest", "charms", "drive", "cabin"]: pause_menu()
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and menu.screen == "journal": menu._back()
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and menu.screen == "bingo": menu.show_gallery()
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and menu.screen == "editor": menu.show_places()
		if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE, KEY_O] and menu.screen == "lenses": menu.close()
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if photo.on: act(KEY_V if e.button_index == MOUSE_BUTTON_WHEEL_UP else KEY_R); return  # manual focus
		elif photo.on and photo.body == 0 and e.button_index == MOUSE_BUTTON_RIGHT: act(KEY_N)
		elif photo.on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: shoot()
		else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_by(e.relative * .0025)
	elif e is InputEventScreenTouch:  # touch, as in 04: left half moves, right half looks; in the finder a tap on either half picks the focus point
		if e.pressed:
			if e.position.x < get_viewport().get_visible_rect().size.x / 2 and touch.move < 0:
				touch.move = e.index; touch.mo = e.position
			elif touch.look < 0: touch.look = e.index; touch.lo = e.position
			touch.far[e.index] = false
		else:
			if photo.on and not touch.far.get(e.index, true) and (e.index == touch.move or e.index == touch.look) and not e.canceled: focus_tap(e.position)
			if e.index == touch.move: touch.move = -1; touch.mx = 0.0; touch.mz = 0.0
			if e.index == touch.look: touch.look = -1
			touch.far.erase(e.index)
	elif e is InputEventScreenDrag:
		if not touch.far.get(e.index, true) and e.position.distance_to(touch.mo if e.index == touch.move else touch.lo) >= TAP: touch.far[e.index] = true  # once dragged, never a tap
		if photo.on and not touch.far.get(e.index, true): return  # in the finder a finger that has not left its spot may still be a tap: no walking or turning yet
		if e.index == touch.move:
			touch.mx = clampf((e.position.x - touch.mo.x) / 60.0, -1, 1)
			touch.mz = clampf((e.position.y - touch.mo.y) / 60.0, -1, 1)
		elif e.index == touch.look:
			look_by(e.relative * .005)
	elif e is InputEventKey and e.pressed and not e.echo:
		if not (photo.on and e.keycode in [KEY_R, KEY_V]): act(KEY_F1 if e.unicode == 63 else e.keycode)  # ? is help on any layout; the keyboard turns the focus ring smoothly in _process; the wheel and the touch buttons step it


func look_by(d: Vector2) -> void:  # radians; the head of a tripod is locked while the shutter is open
	if photo.tripod and photo.busy: return
	player.yaw -= d.x
	player.pitch = clampf(player.pitch - d.y, -1.4, 1.4)


func focus_tap(p: Vector2) -> void:  # the A1's focus point nearest a tap inside the picture (not the LCD strip or the black surround)
	var fr := vf.frame_rect()
	if photo.body != 0 or photo.busy or not fr.has_point(p): return
	var uv := (p - fr.position) / fr.size
	var best := 0
	for i in PhotoCamera.AF_POINTS.size(): if uv.distance_squared_to(PhotoCamera.AF_POINTS[i]) < uv.distance_squared_to(PhotoCamera.AF_POINTS[best]): best = i
	photo.afp = best
	photo.af = true
	apply_tod()


func act(key: int) -> void:
	if photo.busy and (key in BUSY_KEYS or (photo.tripod and key in [KEY_CTRL, KEY_ALT])): return  # the shutter is open: one picture, one camera setting
	if photo.on and key in [KEY_Q, KEY_E, KEY_Z, KEY_X, KEY_I, KEY_M, KEY_O, KEY_TAB, KEY_F, KEY_PLUS, KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]: audio.click()
	if key in [KEY_T, KEY_U, KEY_Y] and not free_mode: flash("Tid, väder och årstid ändras bara i fritt läge"); return
	var vehicle = driven()
	if vehicle:
		if key in [KEY_CTRL, KEY_ALT]: return
		if key == KEY_C and not photo.on and absf(vehicle.c.speed) > .5: flash("Stanna moppen först" if vehicle == moped else "Stanna bilen först"); return
	match key:
		KEY_T: state.hour = fposmod(state.hour + 1, 24); announce()
		KEY_U: sky.set_weather_now(); announce()
		KEY_Y: state.season = (state.season + 1) % Atmosphere.SEASONS.size(); state.day = 0; announce()
		KEY_P: if not photo.on: state.rows = (state.rows + 1) % ROWS.size(); resize()  # in photo mode P is the tripod
		KEY_K: state.pal = not state.pal
		KEY_B: state.dith = not state.dith
		KEY_PERIOD: music_on = not music_on
		KEY_CTRL: walker.toggle_crouch()
		KEY_ALT: walker.toggle_lie()
		KEY_L: state.light = not state.light
		KEY_G: state.grain = (state.grain + 1) % GRAIN.size()
		KEY_H: state.hud = not state.hud
		KEY_F1: help = not help
		KEY_F2:  # Experiment (#229)
			set_pigment(0.0 if pigment > 0.0 else 1.0)
			flash("Nytt ljus: %s" % ("på" if pigment > 0.0 else "av"))
		KEY_F3: diag = not diag
		KEY_M:  # in photo mode M is the camera's A / M
			if not photo.on: map.turn()
		KEY_E: if not photo.on: use_car()
		KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if playing: camera.cancel(); walker.stop(); pause_menu()  # a paused walk stands still: no picture, no glide on resume (#38)
		KEY_C:
			photo.on = not photo.on
			photo.slow = photo.slow and photo.on
			photo.tripod = false
			if photo.on: resize()
			var tw := create_tween()
			tw.tween_method(eye_to, photo.eye, 1.0 if photo.on else 0.0, .25).set_trans(Tween.TRANS_SINE)
			if not photo.on: tw.tween_callback(resize)
	if photo.on:
		match key:
			KEY_SPACE: shoot()
			KEY_J: photo.slow = not photo.slow
			KEY_P: photo.tripod = not photo.tripod; walker.stop()  # planted: the view turns, the feet stay (_process), nothing shakes (hand_drift)
			KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT: if photo.tripod: flash("Kameran står på stativ. P tar upp det")
			KEY_O: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; menu.show_lenses(photo.lens)
			KEY_Q: photo.ap -= 1
			KEY_E: photo.ap += 1
			KEY_Z: photo.sh += 1; photo.auto = false
			KEY_X: photo.sh -= 1; photo.auto = false
			KEY_I: photo.iso = (photo.iso + 1) % PhotoCamera.ISOS.size()
			KEY_M: photo.auto = not photo.auto
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: compensate(1)
			KEY_MINUS, KEY_KP_SUBTRACT: compensate(-1)
			KEY_TAB:  # the other camera body: autofocus, or manual focus only with a split-prism screen
				photo.body = (photo.body + 1) % PhotoCamera.BODIES.size()
				photo.af = photo.body == 0
				resize()
			KEY_F: photo.af = not photo.af and photo.body == 0
			KEY_BRACKETRIGHT, KEY_N: photo.afp = (photo.afp + 1) % PhotoCamera.AF_POINTS.size(); photo.af = photo.body == 0
			KEY_BRACKETLEFT: photo.afp = (photo.afp + PhotoCamera.AF_POINTS.size() - 1) % PhotoCamera.AF_POINTS.size(); photo.af = photo.body == 0
			KEY_R: photo.af = false; photo.focus = maxf(photo.focus / 1.25, .4)
			KEY_V: photo.af = false; photo.focus = minf(photo.focus * 1.25, 1000.0)
	apply_tod()


func driven():
	if moped and moped.driving(): return moped
	return car if car and car.driving() else null


func nearby_vehicle():
	var p := Vector2(player.x, player.z)
	if moped and moped.near(p) and (not car.near(p) or p.distance_to(moped.c.pos) < p.distance_to(car.c.pos)): return moped
	return car if car and car.near(p) else null


func use_car() -> void:
	var vehicle = driven()
	if not vehicle:
		vehicle = nearby_vehicle()
		if not vehicle: return
		walker.stop()
		vehicle.get_in()
		player.yaw = vehicle.c.yaw + PI
		player.pitch = -.32 if vehicle == moped else -.08
		if not state.hud: return
		if vehicle == moped: flash("Vänster halva: kör och styr · Moppen: kliv av" if touch_ui else "W gas · S bromsa och rulla bakåt · A/D styr · E kliv av")
		else: flash("Vänster halva: gasa, bromsa och styr · Bilen: kliv ur" if touch_ui else "W gas · S broms och back · A/D styr · E kliv ur")
	elif absf(vehicle.c.speed) > .5: flash("Stanna moppen först" if vehicle == moped else "Stanna bilen först")
	else:
		vehicle.get_out()
		var q := free_spot(vehicle.door())
		if not q.is_finite():
			vehicle.get_in()
			flash("Här går det inte att kliva av" if vehicle == moped else "Dörren går inte att öppna här")
			return
		player.x = q.x
		player.z = q.y


func compensate(d: int) -> void:  # lighter or darker than the meter says, in thirds of a stop (#42)
	if not photo.auto: flash("Kompensationen gäller i autoläge. M byter"); return
	photo.comp = clampi(photo.comp + d, -PhotoCamera.COMP, PhotoCamera.COMP)


func play() -> void:
	playing = true
	menu.close()
	apply_tod()
	announce()  # arriving, or back from the menu: where and when


func ui_refresh() -> void:  # a menu covers the HUD, the viewfinder marks and the touch buttons
	var free: bool = not menu.visible
	touch_refresh()
	vf.visible = free
	draw_hud()


func save_game() -> bool:  # where you stand, the conditions and the camera, to the walk's own file (journeys.gd has the format). shortcut: plain JSON of these dictionaries
	if moving or world == null: return false
	var ph := {}
	for k in PhotoCamera.SAVED: ph[k] = photo[k]
	return Journeys.write(save_path, {v = Journeys.V, id = walk_id, free = free_mode, area = area, player = player, state = state, weather = sky.coming(), photo = ph, car = car.where() if car else [], moped = moped.where() if moped else []})


func load_game(d: Dictionary) -> String:  # stand where the save says; returns what to tell the player, "" when all is as it was
	walk_id = save_path.get_file().get_basename() if save_path != Journeys.session else d.id if d.get("id") is String and d.id else Journeys.new_id()
	free_mode = d.get("free") is bool and d.free
	var at = d.get("player")
	var ok: bool = at is Dictionary and at.get("x") is float and at.get("z") is float
	var p := Vector2(at.x, at.z) if ok else Vector2.INF  # INF: the start
	camera.cancel()
	await go_to(d.area, p)
	if car: car.put(d.get("car"))
	if moped: moped.put(d.get("moped"))
	state.merge(FRESH, true)  # nothing of the walk before
	for pair in [[player, d.get("player", {}), player.keys()], [state, d.get("state", {}), state.keys()], [photo, d.get("photo", {}), PhotoCamera.SAVED]]:
		if not pair[1] is Dictionary: continue
		for k in pair[1]:
			var v = pair[1][k]
			if k in pair[2] and typeof(v) in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL] and is_finite(float(v)): pair[0][k] = int(v) if pair[0][k] is int else v  # JSON numbers come back as floats
	PhotoCamera.sane(photo)
	state.day = clampi(state.day, 0, 365)  # 0 in saves from before the calendar (build 23): the season's own day
	state.season = Atmosphere.season_on(state.day) if state.day else clampi(state.season, 0, Atmosphere.SEASONS.size() - 1)
	state.rows = clampi(state.rows, 0, ROWS.size() - 1)
	state.grain = clampi(state.grain, 0, GRAIN.size() - 1)
	state.lens = clampi(state.lens, 0, LENS.size() - 1)
	state.rain_kind = clampi(state.rain_kind, 0, Atmosphere.RAINS.size() - 1)
	state.moist = clampf(state.moist, 0.0, 1.0)
	state.soak = clampf(state.soak, 0.0, 1.0)
	state.parch = clampf(state.parch, 0.0, 1.0)
	state.odd = clampf(state.odd, -20.0, 15.0)
	sky.settle(d.get("weather"))
	resize()
	player.pitch = clampf(player.pitch, -1.4, 1.4)
	foot = INF  # a new place or start: the level comes afresh
	walker.stop()
	var q := free_spot(p) if p.is_finite() else Vector2.INF
	if not q.is_finite(): to_spawn(); return "Den sparade platsen gick inte att nå: vid starten"
	player.x = q.x if q != p else float(at.x)
	player.z = q.y if q != p else float(at.z)
	return ""


func _exit_tree() -> void: Kept.wait()  # the place being written


func _notification(what: int) -> void:  # iPadOS may end a backgrounded app without warning, so save on the way out
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and playing: save_game()


var began := 0  # when this frame's scripts started, us
var script_ms := 0.0  # what they take, evened out (draw_hud's diagnostics)


func _process(dt: float) -> void:
	began = Time.get_ticks_usec()
	var frame_ms := dt * 1000.0  # before clipping: what a replay's timing reports
	dt = minf(dt, .05)
	if route and not route.realtime: dt = 1.0 / 60.0  # the same walk every run, however fast the frames come
	var axis := func(plus: Key, minus: Key) -> float: return float(Input.is_key_pressed(plus)) - float(Input.is_key_pressed(minus))
	var arrows := FINE if photo.on else 1.0
	var f: float = axis.call(KEY_W, KEY_S) + axis.call(KEY_UP, KEY_DOWN) * arrows
	var s: float = axis.call(KEY_D, KEY_A) + axis.call(KEY_RIGHT, KEY_LEFT) * arrows
	f -= touch.mz * (absf(touch.mz) if photo.on else 1.0)  # with the camera up a short pull of the finger is a slow step
	if shot.has("go"): f += float(shot.go)  # --go=1: walk forward by itself (--write-movie), --spin=deg/s turns
	if shot.has("spin"): player.yaw += deg_to_rad(float(shot.spin)) * dt
	s += touch.mx * (absf(touch.mx) if photo.on else 1.0)
	if route:  # held keys, as a player would: through the same slope, step and collision below
		var ri: Dictionary = route.step(dt)
		f = ri.f
		s = ri.s
		player.yaw -= ri.turn
		for k in ri.keys:
			route.events.append([snappedf(route.t, .01), k, snappedf(player.x, .01), snappedf(player.z, .01)])
			if k.begins_with("Lens "):  # a row of the lens menu, as a click on it: "Lens 135" picks the 135 mm
				menu.close()
				menu.lens_chosen.emit(PhotoCamera.CAM_LENSES.map(func(L: Dictionary) -> float: return L.f).find(float(k.substr(5))))
			else: act(OS.find_keycode_from_string(k))
		if route.done: end_route()
	if playing and not menu.visible and clock_rate > 0:
		sky.step(dt * (1.0 if photo.slow else clock_rate))
		tick += dt
		if tick > .25: tick = 0.0; apply_tod()  # the light follows the clock four times a second
	if not (playing and menu.visible): sky.blow(dt)
	while sky.rumbles.size() and sky.rumbles[0][0] <= 0.0: audio.thunder(sky.rumbles.pop_front()[1])
	if not playing or menu.visible:
		f = 0.0; s = 0.0
		touch.move = -1; touch.look = -1; touch.mx = 0.0; touch.mz = 0.0; touch.far.clear()  # a menu may take a finger's release: never walk on by itself after it
		if not playing: player.yaw += dt * .04  # start screen: a slow look round
	if photo.tripod: f = 0.0; s = 0.0
	var vehicle = driven()
	var at_wheel: bool = vehicle != null
	if at_wheel:
		vehicle.gas = 0.0 if photo.on else clampf(f, -1.0, 1.0)
		vehicle.turn = -clampf(s, -1.0, 1.0)
		f = 0.0; s = 0.0
	if frame_n == 0 and shot.has("at") and not shot.has("car"):  # --at=x,z,heading_deg (heading 0 looks north, 90 east)
		var a: PackedStringArray = shot.at.split(",")
		player.x = float(a[0])
		foot = INF  # a new place or start: the level comes afresh
		player.z = float(a[1])
		player.yaw = -deg_to_rad(float(a[2]))
		var at := Vector2(player.x, player.z)  # the pose comes from map data alone (tools/review_views.py): step out of a parked car or a hedge it does not know of
		for k in 48:
			if not world.blocked(player.x, player.z): break
			var q := at + Vector2.from_angle(k * 2.4) * (.5 + k * .16)
			player.x = q.x
			player.z = q.y
	if frame_n == 0 and shot.has("turn"): player.yaw += deg_to_rad(float(shot.turn))
	if frame_n == 0 and shot.has("pitch"): player.pitch = deg_to_rad(float(shot.pitch))  # --pitch=deg (negative looks down), --rise=m: review shots from above
	if frame_n == 0 and shot.has("walk"):
		player.x -= sin(player.yaw) * float(shot.walk)
		player.z -= cos(player.yaw) * float(shot.walk)
	if photo.on and not menu.visible:  # the focus ring: held keys turn it smoothly, in ratios like a real ring (faster with Shift)
		var ring := (1.0 if Input.is_key_pressed(KEY_V) else 0.0) - (1.0 if Input.is_key_pressed(KEY_R) else 0.0)
		if ring != 0.0:
			if photo.body == 0: photo.af = false
			photo.focus = clampf(photo.focus * exp(ring * dt * (2.4 if Input.is_key_pressed(KEY_SHIFT) else .9)), .4, 1000.0)
	music.tick(dt, {on = music_on, fjall = Atmosphere.fjall, duck = photo.on, night = state.hour < 5.0 or state.hour > 21.5})
	if world == null:  # the start screen before a place is chosen: nothing to walk in yet
		end_frame()
		return
	var dir := Vector2(-sin(player.yaw) * f + cos(player.yaw) * s, -cos(player.yaw) * f - sin(player.yaw) * s)
	var slope := 0.0
	if dir.length() > .01:
		var d1 := dir.normalized() * .6
		slope = (world.walk_height(player.x + d1.x, player.z + d1.y, foot) - world.walk_height(player.x, player.z, foot)) / .6
	if frame_n % 8 == 0:
		snd.kind = world.ground_kind(player.x, player.z)
		snd.house = world.house_near(player.x, player.z)
		var wt: Array = world.near_water(Vector2(player.x, player.z))
		var near := 0.0 if wt.is_empty() else pow(clampf(1.0 - maxf(wt[0], 0.0) / 70.0, 0.0, 1.0), 2.0)  # the midges keep close to the water
		snd.water = maxf(world.water_sound(Vector2(player.x, player.z)), Fountain.sound(world.fountain(Vector2(player.x, player.z)), Vector2(player.x, player.z), sky.today()))  # by the width of the river or stream; a lake is still
		midge = Swarm.amount(sky.today(), state.hour, sky.wind.length(), sky.rain, Atmosphere.lat, near) * float(not at_wheel)  # none of them in the car
		swarm.set_amount(midge)
		swarm.set_ground(world.walk_height(player.x, player.z, foot), near)
		motes.set_air(sky.dusty(), sky.bitter())
		smoke.set_heat(0.0 if Atmosphere.fjall else float(Atmosphere.season_look(sky.today()).heat) * (1.0 + .5 * sky.bitter()), state.hour, sky.wind)  # the fjäll has no houses with chimneys in it
	var S := Atmosphere.season_look(sky.today())
	audio.tick(dt, {rain = minf(sky.rain * (.55 + .55 * sky.drop), 1.0), summer = sky.today() >= 160 and sky.today() <= 215, litter = S.get("litter", 0.0) * (.3 if Atmosphere.fjall else 1.0), fjall = Atmosphere.fjall, phase = walker.phase, speed = walker.vel.length(), stance = walker.stance, kind = snd.kind, wind = Atmosphere.wind_sound(sky.wind.length()), gust = sky.gust,
		water = snd.water, day = state.hour > 5.0 and state.hour < 21.5, hush = sky.bank > .4 or sky.thundery() > .5, house = snd.house, drip = sky.dripping(), hoppers = sky.hoppers() if snd.kind == "grass" else .5 * sky.hoppers(), chill = sky.bitter(), snow = S.get("snow", 0.0), midge = midge, ring = 1.0 if photo.on and (Input.is_key_pressed(KEY_R) or Input.is_key_pressed(KEY_V)) else 0.0, mute = menu.visible or not playing})
	var held := playing and menu.visible  # the pause menu or gallery over a walk: the walker and the cars wait (#38); the start screen lives on
	var d := Vector2.ZERO if held else walker.step(dt, Vector2(s, f), Input.is_key_pressed(KEY_SHIFT), player.yaw, slope)
	var nx: float = player.x + d.x
	var nz: float = player.z + d.y
	if not world.blocked(nx, player.z, foot): player.x = nx
	else: walker.vel.x = 0.0
	if not world.blocked(player.x, nz, foot): player.z = nz
	else: walker.vel.y = 0.0
	foot = world.walk_height(player.x, player.z, foot)
	prints.tick(world, Vector3(player.x, foot, player.z), d, float(S.get("snow", 0.0)) >= .8 and not held, snd.kind)
	if route: route.record(frame_ms, Vector2(player.x, player.z), foot, fposmod(-rad_to_deg(player.yaw), 360.0))
	map.tick(playing and not photo.on and not menu.visible, player.x, player.z, player.yaw, walker.phase, walker.vel.length())
	var sw := walker.sway(photo.eye)
	var rt := Vector3(cos(player.yaw), 0, -sin(player.yaw))
	cam.position = Vector3(player.x, walker.eye + sw.y + foot + float(shot.get("rise", "0")), player.z) + rt * sw.x
	cam.rotation = Vector3(player.pitch, player.yaw, sw.z) + camera.hand_drift()
	var was: float = vehicle.c.yaw if at_wheel else 0.0
	if moped: moped.tick(0.0 if held else dt, menu.visible or not playing)
	if traffic: traffic.tick(0.0 if held else dt, cam.position, sky.lit and state.light, menu.visible or not playing, state.hour)  # dt 0: still mutes the engines
	if at_wheel: vehicle.sit(dt, cam, player, was, state.hour, sky.rain, camera.hand_drift())  # after the car has moved
	if at_wheel != (cam.near < .2):
		cam.near = .08 if at_wheel else .3
		lens_fov()
	for n in [snow, leaves.fall]: n.multimesh.mesh.material.set_shader_parameter("clear", 1.5 if at_wheel else 0.0)  # nothing falls inside the car
	motes.visible = not at_wheel
	var close = vehicle if at_wheel else nearby_vehicle()
	var bike: bool = close != null and close == moped
	if at_car != (close != null) or by_moped != bike:
		at_car = close != null
		by_moped = bike
		touch_refresh()
		if at_car and not at_wheel and playing and state.hud:
			if bike: flash("Moppen: kliv på" if touch_ui else "E kliv på flakmoppen")
			else: flash("Bilen: kliv in" if touch_ui else "E kliv in i bilen")
	map.moped = moped.c.pos if moped and moped.home else Vector2.INF
	map.car = car.c.pos if car and car.home else Vector2.INF
	if traffic: traffic.muffle = 5.0 * float(S.get("snow", 0.0))  # snow swallows the street
	camera.streak(cam, traffic.lamps if traffic else {})
	if traffic:
		var snowy := float(S.get("snow", 0.0))
		spray.update(traffic.cars, cam.position, 0.0 if snowy > .3 else clampf(maxf(sky.rain * 2.0, state.moist), 0.0, 1.0), snowy, float(S.heat), traffic.hubs)
		dust.tick(0.0 if held else dt, traffic.cars, cam.position, sky.road_dust(S), world, traffic.hubs)
	else:
		spray.visible = false
		dust.visible = false
	if train: train.tick(0.0 if held else dt, cam.position, state.hour, menu.visible or not playing)
	if ducks: ducks.tick(0.0 if held else dt, cam.position, float(S.get("snow", 0.0)) > .6)  # frozen water: none
	if town_life: town_life.tick(0.0 if held else dt, cam.position, state.season, traffic.cars)
	if oddities: oddities.tick(0.0 if held else dt, cam, sky.today(), state.hour, sky.win, sky.lit)
	if moose: moose.tick(0.0 if held else dt, cam.position, player.yaw, sky.today(), sky.dawn_mist(), walker.vel.length())
	if festivals: for k in festivals.tick(0.0 if held else dt, cam.position, sky.today(), state.hour, photo.busy, sky.wind): audio.bang(k)
	_near_zero()
	world.update_near(cam.position, frame_n)
	sward.update(world, cam.position)
	if Vector2(player.x, player.z).distance_to(mist_at) > 300.0: mist_floor()
	if frame_n % 30 == 0:
		var now: float = sky.today() * 24.0 + state.hour
		world.show_finches(Discoveries.finches_out(sky.today(), state.hour, sky.wind.length(), state.precip), cam.position, finch_clock < 0.0 or absf(now - finch_clock) > .5)
		finch_clock = now
	if frame_n % 15 == 0 and playing and not (free_mode or menu.visible or moving or route or at_wheel) and Trails.TRAILS.values().any(func(t: Dictionary) -> bool: return t.area == area):
		var done := Trails.walk(area, Vector2(player.x, player.z), {area = area, day = sky.today(), hour = state.hour, weather = sky.weather_name(), walk = walk_id})
		if done: flash("Nytt märke i fältjournalen: " + Trails.TRAILS[done].name)
	if frame_n % 15 == 0 and map.open: map.ink(Trails.path_walked(area))
	if frame_n % 30 == 0: world.update_stream(Vector2(player.x, player.z), WorldView.DRIVE_AT if driven() else WorldView.LOAD_AT)  # the place's tiles come and go as you walk (D-007)
	if frame_n % 15 == 0: smoke.update(world.chimneys, cam.position)
	if frame_n % 15 == 0: fountain.update(world.fountain(Vector2(cam.position.x, cam.position.z)), cam.position, sky.today())
	if frame_n % 2 == 0: steam.update(world, post, player.x, player.z, foot, sky.steam() if state.light else 0.0)
	if frame_n % 15 == 0: leaves.update(world._at(cam.position.x, cam.position.z), cam.position, Atmosphere.wind_sound(sky.wind.length()))
	end_frame()


# Ground mist lies in the low ground round the walker: its floor is the 10th percentile of the ground's height over a grid 1 km across
# (the fjäll 4 km, so it lies in the valley floor), measured again every 300 m. shortcut: the floor steps when it is measured again; ease it if that shows
func mist_floor() -> void:
	var r := 2000.0 if Atmosphere.fjall else 500.0
	var h := PackedFloat32Array()
	for i in 11:
		for j in 11: h.append(world.height(player.x + (i - 5) * r / 5, player.z + (j - 5) * r / 5))
	h.sort()
	mist_at = Vector2(player.x, player.z)
	post.set_shader_parameter("mist_y", Vector2(h[12], 12.0 if Atmosphere.fjall else 3.5))  # floor, and the height over which it thins by e


func _near_zero() -> void:  # Far from the place's middle 32 bits are too coarse to draw with: 39 km off, at Vrigstad from Moheda, 4 mm, and the car's dials shook 7 pixels. So what is
	# drawn is moved back to near zero in one piece; every script goes on in the world's own metres, and the shaders are told how far (g_o)
	var at := Vector3(cam.position.x, 0, cam.position.z)
	if maxf(absf(at.x + ground.position.x), absf(at.z + ground.position.z)) < 1500.0: return
	ground.position = -at.snapped(Vector3.ONE * 1024.0)
	RenderingServer.global_shader_parameter_set("g_o", -ground.position)


func end_frame() -> void:  # the frame counter and the automation's screenshot, benchmark and exposure
	script_ms = lerpf(script_ms, (Time.get_ticks_usec() - began) / 1000.0, .1)
	frame_n += 1
	if frame_n % 30 == 0: draw_hud()
	if shot.has("bench"): bench_step()
	if shot.has("shoot") and frame_n == int(shot.get("frames", "8")): shoot()
	elif shot.has("shot") and not shot.has("shoot") and frame_n == int(shot.get("frames", "8")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.shot)
		get_tree().quit()
