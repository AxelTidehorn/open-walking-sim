# The inside of the player's own car as its driver sees it (Experiment, D-035), built here in code. The owner's model (CarModels) keeps its bonnet, doors and
# mirror housings; from the windows up it is swapped for slimmer posts and a lighter roof while one sits in it, for seen from inside its own were in the way.
# Drawn to fit the estate90's body: x to the car's left, y up, z towards the nose. Another type needs its own measures below. No make's interior is copied.
extends Node3D

const Visor := preload("res://visor.gd")
const Charms := preload("res://charms.gd")
const Signs := preload("res://world/signs.gd")
const EYE := Vector3(.36, 1.19, -.14)  # the driver's, from the middle of the car on the road
const BELT := .955  # the side windows' lower edge
const SILL := .945
const HUB := Vector3(.36, .85, .4)  # the steering wheel's middle
const RIM := .185
const DIALS := Vector3(.36, .883, .618)  # the middle of the instruments behind the wheel
const EXTRA := Vector3(.02, .951, .648)  # and of the three small ones on the dash
const DIAL := .046  # a big dial's radius
const SMALL := .022
const TOP_KMH := 180.0
const TOP_RPM := 7000.0
const SWEEP := 4.2  # radians from nothing to the top of a big dial
const ARC := 1.9  # and of a small one
const RAIL := [[.37, 1.378], [.2, 1.385], [-.8, 1.385], [-1.6, 1.37], [-1.93, 1.335]]  # the side windows' upper edge [z, y], which the roof rises from
const WIDE := .575  # half the roof's width
const LAMPS := {  # the warning lamps: colour, place from DIALS in metres, drawn as lines in millimetres
	engine = ["#ffa21a", Vector2(0, -.013), [[-7, -4, 4, -4, 6, -2, 8, -2, 8, 3, 6, 3, 4, 5, -3, 5, -5, 3, -7, 3, -7, -4], [-10, -2, -10, 3], [-10, .5, -7, .5], [.5, 5, .5, 7], [-2, 7, 3, 7]]],
	brake = ["#ff3a26", Vector2(-.036, -.013), [[5, 0, 3.5, 3.5, 0, 5, -3.5, 3.5, -5, 0, -3.5, -3.5, 0, -5, 3.5, -3.5, 5, 0], [0, 0, 0, 2.6], [0, -2.4]]],
	oil = ["#ff3a26", Vector2(.036, -.013), [[-6, 1, -3, 2, 3, 2, 7, 4, 3, -3, -3, -3, -3, 2]]],
	battery = ["#ff3a26", Vector2(-.036, -.03), [[-6, -3, 6, -3, 6, 3, -6, 3, -6, -3], [-4, 5, -2, 5], [2, 5, 4, 5], [-4, 0, -2, 0], [2, 0, 4, 0]]],
	beam = ["#4fd66a", Vector2(.036, -.03), [[0, 4, 3, 3, 4, 0, 3, -3, 0, -4, 0, 4], [-2, 3, -6, 2], [-2, 0, -6, -1], [-2, -3, -6, -4]]]}
const FLAT := .91  # how far out, of WIDE, the roof is one sheet; beyond it bends down round the windows
const POSTS := [  # the four posts of the left side, front to back: foot, top, which way it faces, z where it meets the roof, and how far before and behind it (z) the side windows end
	[Vector3(.75, .955, 1.0), Vector3(.572, 1.38, .37), Vector3(-.9, -.65, -.7), .315, .045, 0.0],
	[Vector3(.775, .945, -.47), Vector3(.585, 1.375, -.45), Vector3(-1, -.44, 0), -.45, .036, .036],
	[Vector3(.775, .945, -1.24), Vector3(.585, 1.37, -1.18), Vector3(-1, -.44, 0), -1.18, .032, .032],
	[Vector3(.745, .95, -2.04), Vector3(.565, 1.335, -1.93), Vector3(-1, -.5, .9), -1.87, 0.0, .045]]
const SCREEN := [Vector3(.735, .985, 1.0), Vector3(.565, 1.385, .37)]  # the windscreen's foot and top on the left
const ARMS := Vector3(.55, .02, 1.47)  # the wipers (pane.gdshader): the pivots' x, and how far they turn, radians: until the driver's lies along the post
const REACH := Vector2(.72, .7)  # how far out their blades go, the driver's and the other
const COWL := .05  # the pivots sit this far below the glass, under the bonnet's edge
const BESIDE := Vector2(.072, .05)  # the blades lie this far beside the line from their pivots, so at rest the driver's is just above the other
const WIPE := .75  # seconds one sweep takes
const REAR := Vector3(0, 1.1, -2.42)  # the mirrors' camera
const DARK := "#4b4f55"
const DASH := "#777b80"
const TRIM := "#232427"
const CARPET := "#4d5058"
const CLOTH := "#717a88"
const INSERT := "#98a0aa"  # the seats' middles
const STRIPE := "#5d4a48"
const HEADLINER := "#dcdce2"
const SEAM := "#a9a9ae"  # what stands out from the lining
const CHROME := "#b4b7ba"
const LEATHER := "#5a3b28"
const LEAN := .25  # the dials tip back, radians
const LIT := "#e88a34"  # the dials' marks and hands
const LINING := .98  # and of the roof's lining (cls 28)
# Surface codes in the cabin mesh's vertex alpha (world.gdshader).
const FABRIC := .9
const CHECK_BACK := .85
const CHECK_BASE := .8
const CHECK_DOOR := .75
const HIDE := .7
const PILE := .65
const RUBBER := .6
const PAINTED := .8  # vertex alpha of a mark: burns while the street lamps do (world.gdshader cls 27)

var world: WorldView
var mats: Array
var print_photo: MeshInstance3D
var hook: Vector3
var charm: Node3D
var swing_rate := Vector2.ZERO
var wheel: Node3D
var speed: Node3D  # the hands
var revs: Node3D
var fuel: Node3D
var heat: Node3D
var hours: Node3D
var minutes: Node3D
var oil: Node3D
var volts: Node3D
var lamps := {}  # LAMPS' names -> their lit picture
var counter: Node3D  # the kilometres
var awake := 0.0  # seconds since one got in
var moved := false  # and has it rolled since
var warm := .08  # the engine's heat, 0..1
var km := 142807.0  # shortcut: not saved, so petrol and kilometres start over with the game; put them in the walk's file when they come to matter
var trip := 0.0
var grime := .6  # on the panes, 0..1
var flies := .4
var swept := .7  # how clean the wipers have left what they reach
var fault := 30.0  # seconds until the engine lamp comes on; below 0 it is on
var wipers: Array[Node3D] = []
var rear: SubViewport  # what the mirrors show
var back: Camera3D
var mirror := ShaderMaterial.new()
var pane := ShaderMaterial.new()
var frame := 0
var clock := 9.0  # seconds into the wipers' round
var wet := 0.0
var solid := [PackedVector3Array(), PackedColorArray()]  # what is being built, per material: corners and their colours
var marks := [PackedVector3Array(), PackedColorArray()]


# Change only the two batches of fittings. Glass, mirror view, instruments and
# the driver's things stay live, even when changing style halfway through a turn.
var fittings := Node3D.new()
var style := ""
var nordic := false
var sport := false
var speed_at := Vector3.ZERO
var revs_at := Vector3.ZERO
var extra := EXTRA
var dial_light := LIT
var accent := STRIPE
var upholstery := CLOTH
var insert := INSERT
var dash_top := DARK
var dash_face := DASH


func _init(world_: WorldView, initial := "original") -> void:
	world = world_
	mats = [world.material(WorldGenerator.CABIN, false, false), world.material(WorldGenerator.NEON, false, false)]
	add_child(fittings)
	wheel = _facing(HUB, .45)
	set_style(initial)
	speed = _hand(speed_at, .04, .004)
	revs = _hand(revs_at, .04, .004)
	fuel = _hand(_on(DIALS, Vector2(-.027, .022)), .016, .0025)
	heat = _hand(_on(DIALS, Vector2(.027, .022)), .016, .0025)
	hours = _hand(extra, .011, .003)
	minutes = _hand(extra, .018, .002)
	oil = _hand(extra + Vector3(.058, 0, 0), .016, .0025)
	volts = _hand(extra + Vector3(-.058, 0, 0), .016, .0025)
	counter = _facing(speed_at, LEAN)
	for k: String in LAMPS:
		var mi := MeshInstance3D.new()
		mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, MeshKit.xf(_lamp(k), Transform3D(_face(LEAN), DIALS)), PackedColorArray())
		var lit := StandardMaterial3D.new()
		lit.cull_mode = BaseMaterial3D.CULL_DISABLED
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = Color(LAMPS[k][0]).linear_to_srgb()  # as the haze in tick
		mi.material_override = lit
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		lamps[k] = mi
	refresh_print()
	_mirrors()
	hang(Charms.chosen())
	_panes()


func set_style(id: String) -> void:
	if style == id: return
	style = id
	nordic = id == "nordic"
	sport = id == "sport"
	wheel.position = HUB + Vector3.UP * .014 if sport else HUB
	dial_light = "#6ef6a1" if nordic else "#ff682f" if sport else LIT
	accent = "#a46238" if nordic else "#abb3bd" if sport else STRIPE
	upholstery = "#c4a785" if nordic else "#472f2d" if sport else CLOTH
	insert = "#ead2af" if nordic else "#a55238" if sport else INSERT
	dash_top = "#504b45" if nordic else "#292b32" if sport else DARK
	dash_face = "#b69b79" if nordic else "#393b43" if sport else DASH
	extra = Vector3(.02, .620, .493) if nordic or sport else EXTRA
	# Keep both large dials inside the smaller rim and the hands in the same plane.
	var offset := Vector2(.100, -.013) if nordic or sport else Vector2(.108, 0)
	speed_at = _on(DIALS, offset)
	revs_at = _on(DIALS, Vector2(-offset.x, offset.y))
	if hours:
		speed.position = speed_at
		counter.position = speed_at
		revs.position = revs_at
		hours.position = extra
		minutes.position = extra
		oil.position = extra + Vector3(.058, 0, 0)
		volts.position = extra - Vector3(.058, 0, 0)
	for batch in [fittings, wheel]:
		for child in batch.get_children(): child.free()
	_house()
	_dash()
	_middle()
	_doors()
	_seats()
	_wear()
	_things()
	_dials()
	_put(fittings)
	_wheel()
	_put(wheel)


func body(model: Dictionary, part: String, cls: int, colour: Color) -> void:  # a part of the owner's model without what stands over the doors
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var from: PackedVector3Array = model.normals.get(part, PackedVector3Array())
	for i in range(0, model[part].size(), 3):
		var mid: Vector3 = (model[part][i] + model[part][i + 1] + model[part][i + 2]) / 3.0
		if mid.y > BELT + .012 and mid.z < 1.02 and mid.z > -2.1 and not (absf(mid.x) > .8 and mid.z > .5): continue
		v.append_array(model[part].slice(i, i + 3))
		if from.size(): n.append_array(from.slice(i, i + 3))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = MultiMesh.new()
	mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mi.multimesh.use_custom_data = true
	mi.multimesh.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, v, PackedColorArray(), PackedInt32Array(), {}, n)
	mi.multimesh.instance_count = 1
	mi.multimesh.set_instance_transform(0, Transform3D())
	mi.multimesh.set_instance_custom_data(0, colour)
	mi.material_override = world.material(cls, true, false)
	add_child(mi)


func tick(dt: float, turned: float, kmh: float, rpm: float, hour: float, rain: float) -> void:  # turned: the steering wheel's angle, + to the left
	wheel.basis = _face(.45) * Basis(Vector3.BACK, turned)
	awake += dt
	moved = moved or kmh > 1.0
	_instruments(dt, kmh, rpm)
	_point(hours, TAU, fposmod(hour / 12.0 + .5, 1.0))
	_point(minutes, TAU, fposmod(hour + .5, 1.0))
	wet = rain if rain > wet else move_toward(wet, rain, dt * .05)  # it dries off slowly
	var every := lerpf(6.0, 1.7, clampf(rain * 1.6, 0.0, 1.0))
	clock += dt
	if clock > every and (rain > .02 or wet > .02): clock = 0.0
	var a := (1.0 - cos(PI * clampf(clock / WIPE, 0.0, 2.0))) / 2.0  # a motor's crank drives them, so they slow down where they turn
	for w in wipers: w.basis = w.get_meta("rest") * Basis(Vector3.BACK, -a * ARMS.z)
	var far := kmh * dt / 3600.0
	grime = clampf(grime + far / 60.0 - rain * dt / 400.0, .35, 1.0)  # shortcut: dirt and flies are not saved
	swept = clampf(swept - far / 25.0 + (dt / 5.0 if rain > .02 else 0.0), 0.0, 1.0)
	flies = minf(flies + far / 40.0, 1.0)
	pane.set_shader_parameter("grime", Vector3(grime, swept, flies))
	pane.set_shader_parameter("wet", wet)
	pane.set_shader_parameter("wipe", Vector3(clock, every, WIPE))
	frame += 1
	if frame % 3: return  # shortcut: the mirrors move at a third of the picture's rate, for their frames cost a third more; oftener if it shows on a real computer
	back.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, -.03), REAR)
	var haze = world.post.get_shader_parameter("sky_hor")
	if haze is Vector3: back.environment.fog_light_color = Color(haze.x, haze.y, haze.z).linear_to_srgb()  # the shaders' numbers, which the engine would have made linear
	mirror.set_shader_parameter("to_rear", back.get_camera_projection() * Projection(back.global_transform.affine_inverse()))
	rear.render_target_update_mode = SubViewport.UPDATE_ONCE


# shortcut: only speed, revs and clock are true. Petrol falls with the distance, the engine warms with time, oil and volts follow the revs, and the engine lamp
# comes on by itself: nothing in the game depends on them. Take them from the car's own state when it gets a tank and faults.
func _instruments(dt: float, kmh: float, rpm: float) -> void:
	trip += kmh * dt / 3600.0
	warm = move_toward(warm, .5, dt / 150.0)
	fault -= dt
	if fault < -9.0: fault = randf_range(50.0, 180.0)
	_point(speed, SWEEP, kmh / TOP_KMH)
	_point(revs, SWEEP, (rpm + 25.0 * sin(awake * 7.0) * sin(awake * 2.3)) / TOP_RPM)  # it idles a little unevenly
	_point(fuel, ARC, fposmod(.78 - trip / 600.0, 1.0))
	_point(heat, ARC, warm)
	_point(oil, ARC, .25 + .5 * smoothstep(600.0, 4000.0, rpm))
	_point(volts, ARC, .5 + .12 * smoothstep(700.0, 2000.0, rpm))
	var test := awake < 2.5  # all of them light up when the key is turned
	lamps.engine.visible = test or fault < 0.0 and (fault < -4.0 or fmod(-fault, .7) < .4)  # it blinks, then stays on for a while
	lamps.brake.visible = test or not moved
	lamps.oil.visible = test
	lamps.battery.visible = test
	lamps.beam.visible = true
	var shown := str(int(km + trip))
	if shown == counter.get_meta("shown", ""): return
	counter.set_meta("shown", shown)
	for c in counter.get_children(): c.queue_free()
	_mark(Signs.text(shown, -.037, .0017, .6, .001, .3), Transform3D(), "#d8d4c4")
	_put(counter)


static func _point(hand: Node3D, sweep: float, w: float) -> void: hand.basis = _face(LEAN) * Basis(Vector3.BACK, sweep / 2.0 - sweep * clampf(w, 0.0, 1.0))


static func _on(at: Vector3, p: Vector2) -> Vector3: return at + _face(LEAN) * Vector3(p.x, p.y, 0)  # a place on the dials' plane: to the right and up as the driver sees it


static func _lamp(k: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for line: Array in LAMPS[k][2]:
		var p := PackedVector2Array()
		for i in range(0, line.size(), 2): p.append(LAMPS[k][1] + Vector2(line[i], line[i + 1]) * .001)
		out.append_array(Signs.ribbon(p, .0007, .002))
	return out


static func _face(lean: float) -> Basis:  # turned to the driver: x to the right as the driver sees it, y up, z out of it towards the eyes; lean: tipped back, radians
	return Basis(Vector3.LEFT, Vector3(0, cos(lean), sin(lean)), Vector3(0, sin(lean), -cos(lean)))


func _facing(at: Vector3, lean: float) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(_face(lean), at)
	add_child(n)
	return n


func _add(col: String, tris: PackedVector3Array, a := 1.0, low := true, to := solid) -> void:  # low: darker towards the floor, where little daylight comes
	for v in tris:
		var c := Color(col) * (lerpf(.5, .85, smoothstep(.3, 1.0, v.y)) if low else .85)
		c.a = a
		to[0].append(v)
		to[1].append(c)


func _at(col: String, tris: PackedVector3Array, t: Transform3D, a := 1.0) -> void: _add(col, MeshKit.xf(tris, t), a)


func _mark(tris: PackedVector3Array, t: Transform3D, col := "") -> void: _add(dial_light if col.is_empty() else col, MeshKit.xf(tris, t), PAINTED, false, marks)


func _put(node: Node3D) -> void:  # what has been added since the last time becomes node's meshes
	for i in 2:
		var b: Array = [solid, marks][i]
		if b[0].is_empty(): continue
		var mi := MeshInstance3D.new()
		mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, b[0], b[1])
		mi.material_override = mats[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	solid = [PackedVector3Array(), PackedColorArray()]
	marks = [PackedVector3Array(), PackedColorArray()]


static func _sweep(line: Array, x0: float, x1: float) -> PackedVector3Array:  # a line of [z, y] drawn out from x0 to x1
	var out := PackedVector3Array()
	for i in line.size() - 1:
		var a := Vector3(0, line[i][1], line[i][0])
		var b := Vector3(0, line[i + 1][1], line[i + 1][0])
		var p := Vector3(x0, 0, 0)
		var q := Vector3(x1, 0, 0)
		out.append_array([a + p, a + q, b + q, a + p, b + q, b + p])
	return out


static func _side(s: float, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> PackedVector3Array:  # a box on the left (s 1) or the right (-1), x from the middle
	return MeshKit.box(minf(s * x0, s * x1), maxf(s * x0, s * x1), y0, y1, z0, z1)


static func _knob(at: Vector3, r: float, deep: float, lean := 0.0) -> PackedVector3Array:  # a round knob facing the driver
	return MeshKit.xf(MeshKit.cylinder(r * .88, r, deep, 12), Transform3D(_face(lean) * Basis(Vector3.RIGHT, PI / 2), at))


static func _rail(z: float) -> float:
	for i in RAIL.size() - 1:
		if z >= RAIL[i + 1][0]: return lerpf(RAIL[i + 1][1], RAIL[i][1], (z - RAIL[i + 1][0]) / (RAIL[i][0] - RAIL[i + 1][0]))
	return RAIL[-1][1]


static func _roof(x: float, z: float) -> Vector3:  # the lining over [x, z], x -1..1 from side to side: up from the windows in a curve, then nearly flat
	return Vector3(x * WIDE, _rail(z) + .045 * smoothstep(0.0, .3, .37 - z) * smoothstep(0.0, .3, z + 1.93) * (1.0 - pow(absf(x), 4.0)), z)


func _patch(col: String, x0: float, x1: float, z0: float, z1: float, under := 0.0) -> void:  # a piece of the lining, or something that lies this far under it
	var n := maxi(3, ceili((x1 - x0) * 8.0))
	var m := maxi(2, ceili((z1 - z0) * 14.0))
	var at := func(i: int, j: int) -> Vector3: return _roof(lerpf(x0, x1, float(i) / n), lerpf(z0, z1, float(j) / m)) + Vector3(0, -under, 0)
	for i in n: for j in m: _add(col, PackedVector3Array([at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j), at.call(i + 1, j + 1), at.call(i, j + 1)]), LINING, false)


# The posts and the roof are one moulded piece: round each window's opening, which has round corners and a rubber edge, the lining swells inwards to a ridge it
# shares with the next window (the middle of a post, the edge of the roof), where both lie level. _post is such a ridge, _frame what goes round one opening.
func _post(k: int, s: float, v: float) -> Array:  # post k of POSTS on side s, v 0..1 from the door to the roof: [the ridge, which way the lining faces there]
	var e: Array = POSTS[k]
	var n: Vector3 = e[2].normalized()
	var top := _roof(FLAT, e[3])
	var over := (_roof(FLAT, e[3] - .02) - _roof(FLAT, e[3] + .02)).cross(_roof(FLAT + .02, e[3]) - _roof(FLAT - .02, e[3])).normalized()
	if over.y > 0.0: over = -over
	var w := smoothstep(.7, 1.0, v)  # it widens out into the roof
	var at: Vector3 = (e[0].lerp(e[1], v) + n * .02).lerp(top, w * w)
	n = n.lerp(over, w).normalized()
	return [Vector3(at.x * s, at.y, at.z), Vector3(n.x * s, n.y, n.z)]


func _frame(size: Vector2, glass: Callable, ridge: Callable) -> void:  # both take u, v 0..1 across and up the opening; size: its own, in metres
	var r := Vector2(.06, .06) / size
	var loop := PackedVector2Array()
	for i in 80:  # closest together at the corners, and the same up every post, so that two windows meet without a crack
		var t := (1.0 - cos(PI * (i % 20) / 20.0)) / 2.0
		loop.append([Vector2(t, 0), Vector2(1, t), Vector2(1.0 - t, 1), Vector2(0, 1.0 - t)][i / 20])
	var rows := []
	for q in loop:
		var mid := q.clamp(r, Vector2.ONE - r)
		var d := ((q - mid) / r).normalized()
		var on := func(k: float) -> Vector3:
			var a := mid + r * d * k
			return glass.call(a.x, a.y)
		var edge: Vector3 = on.call(1.0)
		var to: Array = ridge.call(q.x, q.y)
		var n: Vector3 = to[1]
		var deep: Vector3 = n * (to[0] - edge).dot(n)
		var line := [on.call(.87), on.call(.89) + n * .008, edge + n * .008]
		for k in 8:
			var a := PI / 2 * k / 7.0
			line.append(edge + (to[0] - edge - deep) * (1.0 - cos(a)) + deep * sin(a))
		rows.append(line)
	for i in rows.size():
		var a: Array = rows[i]
		var b: Array = rows[(i + 1) % rows.size()]
		var sill := i < 20
		for k in a.size() - 1:
			var tris := PackedVector3Array([a[k], b[k], b[k + 1], a[k], b[k + 1], a[k + 1]])
			var col := TRIM if k < 3 else DARK if sill else "#" + Color(HEADLINER).darkened(.22 * pow(1.0 - (k - 3) / 7.0, 2.0)).to_html(false)  # duller in towards the rubber
			_add(col, tris, LINING if a[k].y > 1.25 else 1.0, false)


func _house() -> void:  # roof, posts and floor
	_patch(HEADLINER, -FLAT - .03, FLAT + .03, POSTS[-1][3] - .015, POSTS[0][3] + .015)  # a little in over what bends down round the windows
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var a: Array = POSTS[k]
			var b: Array = POSTS[k + 1]
			var glass := func(u: float, v: float) -> Vector3:
				var z := lerpf(lerpf(a[0].z, a[1].z, v) - a[4], lerpf(b[0].z, b[1].z, v) + b[5], u)
				var y := lerpf(SILL + .012, _rail(z) - .008, v)
				return Vector3(s * lerpf(.775, .58, (y - SILL) / .445), y, z)
			var ridge := func(u: float, v: float) -> Array:
				if u == 0.0: return _post(k, s, v)
				if u == 1.0: return _post(k + 1, s, v)
				var c := _post(k, s, v)
				var d := _post(k + 1, s, v)
				var at: Vector3 = c[0].lerp(d[0], u)
				return [_roof(s * FLAT, at.z) if v == 1.0 else at, c[1].lerp(d[1], u).normalized()]
			_frame(Vector2((a[0].z + a[1].z - b[0].z - b[1].z) / 2.0 - .1, .4), glass, ridge)
	for e: Array in [[0, SCREEN[0] + Vector3(-.028, .0, .0), SCREEN[1] + Vector3(-.024, -.01, .016)], [3, Vector3(.685, .955, -2.045), Vector3(.52, 1.324, -1.943)]]:  # windscreen and back window
		var glass := func(u: float, v: float) -> Vector3:
			var p: Vector3 = e[1].lerp(e[2], v)
			return Vector3(p.x * (1.0 - 2.0 * u), p.y, p.z)
		var ridge := func(u: float, v: float) -> Array:
			if u == 0.0: return _post(e[0], 1.0, v)
			if u == 1.0: return _post(e[0], -1.0, v)
			var c := _post(e[0], 1.0, v)
			var d := _post(e[0], -1.0, v)
			var at: Vector3 = c[0].lerp(d[0], u)
			return [_roof(FLAT * (1.0 - 2.0 * u), at.z) if v == 1.0 else at, c[1].lerp(d[1], u).normalized()]
		_frame(Vector2(e[1].x + e[2].x, e[1].distance_to(e[2])), glass, ridge)
	for s: float in [-1.0, 1.0]:
		_add(TRIM, _side(s, .775, .8, SILL - .01, SILL + .012, -2.0, .92))
		# the belt, from its reel in the post over the shoulder down to the sill, and the lock by the seat
		_add(TRIM, MeshKit.bar(Vector3(s * .625, 1.17, -.46), Vector3(s * .715, .42, -.44), .042, .005))
		_add(TRIM, MeshKit.cbox(.03, .06, .035, Vector3(s * .628, 1.18, -.46)))
		_add(TRIM, MeshKit.bar(Vector3(s * .133, .46, -.3), Vector3(s * .13, .57, -.27), .03))
		_add("#c43a22", MeshKit.cbox(.02, .008, .016, Vector3(s * .13, .573, -.27)))
		var visor := [.13, .8] if s > 0.0 else [-.8, -.13]
		_patch(SEAM, visor[0] - .012, visor[1] + .012, .118, .268, .009)  # the sun visors, folded up, and the shadow round them
		_patch(HEADLINER, visor[0], visor[1], .125, .26, .013)
		for z: float in [-.05, -.85]:
			if s < 0.0 or z < -.5:  # handles to hold on to: none for the driver
				_add(SEAM, MeshKit.bar(Vector3(s * .5, 1.375, z), Vector3(s * .5, 1.375, z - .17), .018), 1.0, false)
				for e: float in [0.0, -.17]: _add(SEAM, MeshKit.cbox(.02, .03, .022, Vector3(s * .502, 1.39, z + e)), 1.0, false)
	_patch(SEAM, -.12, .12, -.02, .07, .008)  # the lamp in the roof
	_patch("#f4f0dc", -.05, .1, -.008, .058, .012)
	_patch(TRIM, -.1, -.075, .01, .04, .012)
	_add(CARPET, MeshKit.box(-.8, .8, .3, .32, -1.4, 1.0), PILE)
	_add(CARPET, MeshKit.box(-.74, .74, .6, .62, -2.05, -1.4), PILE)  # the boot's
	# Carpet climbs the gearbox tunnel, the door sills and the bulkhead.
	for s: float in [-1., 1.]:
		_at("#383b44", _pad(.156, .089, 1.35, .038), Transform3D(Basis(), Vector3(s * .721, .339, .14)), PILE)
		_at(TRIM, _pad(.089, .022, 1.02, .021), Transform3D(Basis(), Vector3(s * .692, .39, .09)))
		for offset: float in [-.017, 0., .017]:
			_add("#464951", MeshKit.cbox(.006, .004, .88, Vector3(s * .69 + offset, .402, .09)), RUBBER)
		_at("#45464c", _pad(.13, .153, .52, .043), Transform3D(Basis(Vector3.RIGHT, -.28), Vector3(s * .665, .342, .631)), PILE)
		_at("#37383f", _pad(.121, .104, .98, .045), Transform3D(Basis(), Vector3(s * .109, .327, .29)), PILE)
	_add("#373841", _sweep([[.776, .319], [.814, .341], [.877, .46], [.908, .532]], -.7, .7), PILE)
	for x: float in [.38, -.4]:  # rubber mats with ribs
		_at(TRIM, _pad(.38, .006, .48, .027), Transform3D(Basis(), Vector3(x, .323, .54)), RUBBER)
		for edge: float in [-.18, .18]:
			_add("#37383c", MeshKit.cbox(.006, .008, .425, Vector3(x + edge, .329, .54)), RUBBER)
		for end: float in [.314, .766]:
			_add("#55555a", MeshKit.cbox(.354, .007, .007, Vector3(x, .329, end)), RUBBER)
		for k in 7:
			_at("#3e4147", _pad(.34, .006, .015, .007), Transform3D(Basis(), Vector3(x, .328, .3475 + k * .06)), RUBBER)
	for p: Array in [[.24, .05, .07], [.34, .05, .055], [.45, .035, .11]]:  # clutch, brake, accelerator
		var tread := Transform3D(Basis(Vector3.RIGHT, .7), Vector3(p[0], .46, .74))
		_at(TRIM, _pad(p[1], p[2], .012, .005), tread, RUBBER)
		for k in 3: _at(DARK, MeshKit.cbox(p[1] * .8, .006, .004, Vector3(0, (k - 1) * p[2] * .28, -.008)), tread)
		_add(CHROME, MeshKit.bar(Vector3(p[0], .47, .75), Vector3(p[0], .66, .84), .012))


func _dash() -> void:
	_add(dash_top, _sweep([[1.02, .97], [.86, .955], [.71, .935], [.66, .922], [.638, .91], [.627, .894], [.624, .883], [.624, .872]], -.79, .79))  # its padded top, up to the windscreen
	_add(TRIM, _sweep([[.624, .873], [.625, .869], [.636, .865]], -.79, .79))  # the joint under it
	_add(dash_face, _sweep([[.636, .868], [.634, .8], [.65, .735], [.67, .7]], -.79, .79))
	_add(dash_top, _sweep([[.67, .7], [.7, .6], [.76, .5], [.96, .36], [.99, .3]], -.79, .79))
	for k in 13: _add(TRIM, MeshKit.cbox(.075, .004, .016, Vector3(-.6 + k * .1, .961, .9)))  # where the warm air comes up against the glass
	for s: float in [-1.0, 1.0]:  # loudspeakers
		for k in 6: _add(TRIM, MeshKit.cbox(.1, .003, .006, Vector3(s * .68, .95 - k * .0016, .83 - k * .014)))
	# the glove box: its lid stands out a little, with a catch and a lock; a shelf over it
	_add(TRIM, MeshKit.cbox(.47, .115, .01, Vector3(-.47, .755, .648)))
	_at(dash_face, _pad(.455, .1, .012, .005), Transform3D(Basis(Vector3.RIGHT, .12), Vector3(-.47, .755, .641)))
	_at(TRIM, _pad(.102, .028, .016, .007), Transform3D(Basis(), Vector3(-.47, .782, .633)))
	_at(DARK, _pad(.087, .012, .017, .006), Transform3D(Basis(), Vector3(-.47, .787, .63)))
	_add(CHROME, _knob(Vector3(-.4, .782, .631), .007, .008))
	if nordic or sport:
		_fascia()
		return
	_add(STRIPE, _sweep([[.632, .824], [.629, .82], [.631, .816]], -.79, -.15))  # a thin line of colour along the dash
	# the hood over the dials
	_add(dash_top, _sweep([[.78, .95], [.66, .982], [.6, .984], [.575, .977], [.575, .968], [.66, .97]], .185, .535))
	for x: float in [.185, .535]: _add(DARK, MeshKit.quads([Vector3(x, .977, .575), Vector3(x, .982, .66), Vector3(x, .945, .78), Vector3(x, .82, .645), Vector3(x, .83, .585)], [[0, 1, 2, 3], [0, 3, 4, 0]]))
	_add("#101114", _sweep([[.651, .975], [.61, .815]], .19, .53))
	_add(dash_top, _sweep([[.61, .82], [.585, .825], [.585, .81], [.62, .805]], .185, .535))
	# the three small dials' own box, in the middle of the dash
	_at(DARK, MeshKit.prism([.1, -.05, .06, -.032], [.092, -.043, .02, .03]), Transform3D(Basis(Vector3.UP, PI), EXTRA + Vector3(0, 0, .052)))
	# air vents: one at each end, two in the middle; slats and a little wheel
	for x: float in [.09, -.05, .69, -.69]:
		_at("#424449", _pad(.132, .064, .017, .008), Transform3D(Basis(), Vector3(x, .838, .633)))
		_at("#16181d", _pad(.124, .055, .013, .006), Transform3D(Basis(), Vector3(x, .838, .629)))
		for k in 4: _at(DARK, MeshKit.cbox(.1, .003, .02), Transform3D(Basis(Vector3.RIGHT, .5), Vector3(x + .006, .82 + k * .0125, .626)))
		_add(DARK, MeshKit.cbox(.003, .046, .014, Vector3(x + .006, .838, .622)))
		_add(CHROME, MeshKit.cbox(.006, .022, .008, Vector3(x - .055, .838, .625)))
	for k in 3:  # switches by the driver's door: lamps, fog lamps, their level
		_add(TRIM, MeshKit.cbox(.028, .02, .012, Vector3(.62 - k * .034, .775, .636)))
		_mark(MeshKit.cbox(.01, .003, .001, Vector3(.62 - k * .034, .778, .629)), Transform3D(), "#8fd0a0" if k == 0 else "#77776f")
	_add(TRIM, _knob(Vector3(.665, .77, .632), .02, .02))


# The new fascias share the hard points of the windscreen, steering column and glovebox.
func _fascia() -> void:
	# A squared brow on the estate, a curved binnacle on the sport trim.
	var hood := Transform3D(Basis(), Vector3(.36, .874, .709))
	_at(dash_top, _pad(.383, .128 if sport else .175, .124, .039 if sport else .017), hood)
	_at("#101114", _pad(.35, .135, .033, .015), Transform3D(_face(LEAN), DIALS + Vector3(0, -.013, .021)))
	for x: float in [.177, .543]:
		_at(dash_top, _pad(.022, .14 if sport else .16, .126, .009), Transform3D(Basis(), Vector3(x, .884, .615)))
	if sport:
		for i in 16:
			var a := PI * i / 16.
			var b := PI * (i + 1) / 16.
			var u := Vector3(.194 * cos(a), .096 * sin(a), 0)
			var v := Vector3(.194 * cos(b), .096 * sin(b), 0)
			var p := Vector3(.36, .9, .555)
			var q := Vector3(.36, .898, .757)
			var under := Vector3(.36, .897, .656)
			_add("#18191e", MeshKit.quads([p + u * .925, p + v * .925, under + v * .93, under + u * .93], [[0, 1, 2, 3]]))
			_add(dash_top, MeshKit.quads([p + u, p + v, q + v * .73, q + u * .73,
				p + u * .925, p + v * .925], [[0, 1, 2, 3], [0, 1, 5, 4]]))
	else:
		_at(dash_top, _pad(.397, .033, .187, .016), Transform3D(Basis(Vector3.RIGHT, .12), Vector3(.36, .975, .638)))
		_add("#282421", MeshKit.cbox(.377, .009, .032, Vector3(.36, .966, .562)))
	_add(dash_top, MeshKit.cbox(.37, .024, .077, Vector3(.36, .807, .601)))
	# Trim runs from the centre vents to the door. A narrow bright bevel catches the sky.
	for span: Vector2 in [Vector2(-.741, -.107), Vector2(.538, .741)]:
		_add(TRIM, _sweep([[.64, .871], [.609, .87], [.609, .808], [.64, .803]], span.x, span.y))
		_add(accent, _sweep([[.61, .865], [.604, .86], [.604, .825], [.609, .819]], span.x, span.y))
		_add("#e0c296" if nordic else "#dae0e2", _sweep([[.604, .861], [.603, .857]], span.x, span.y))
		if nordic:
			# Short, wandering streaks in the veneer.
			for k in 8:
				var x := lerpf(span.x, span.y, .26 * (1. + sin(3. * k)))
				var y := .825 + k * .004
				var end := lerpf(x, span.y, .55 + .4 * cos(4. * k))
				_add("#845032" if k % 2 else "#b57648", MeshKit.bar(Vector3(x, y, .603), Vector3(end, y + .002, .603), .0017))
	for s: float in [-1., 1.]:
		_vent(Transform3D(Basis(Vector3.UP, s * .18) * _face(.05), Vector3(s * .676, .842, .595)), .119, .076)
	_add(TRIM, _knob(Vector3(.655, .765, .619), .032, .046))
	_add(CHROME, MeshKit.bar(Vector3(.659, .774, .595), Vector3(.667, .787, .595), .004))
	for k in 3:
		_add(TRIM, MeshKit.cbox(.022, .038, .046, Vector3(.565 + k * .024, .767, .619)))
		_mark(MeshKit.cbox(.011, .003, .002, Vector3(.565 + k * .024, .775, .595)), Transform3D())


func _vent(t: Transform3D, width: float, height: float) -> void:
	_at(dash_top, _pad(width, height, .038, .009), t)
	_at("#101114", MeshKit.cbox(width - .011, height - .011, .006, Vector3(0, 0, .017)), t)
	if nordic:
		for k in 8:
			var x := (width - .023) * (k - 3.5) / 7.
			_at("#504c45", MeshKit.cbox(.005, height - .013, .012, Vector3(x, 0, .021)), t)
		_at(dash_top, MeshKit.cbox(width - .012, .006, .011, Vector3(0, 0, .024)), t)
		_at("#c3b099", MeshKit.cbox(.018, .013, .01, Vector3(-.014, 0, .029)), t)
		return
	for k in 5:
		var y := (height - .021) * (k - 2) / 4.
		_at("#46454a", MeshKit.cbox(width - .014, .004, .012, Vector3(0, y, .021)), t)
	for x: float in [-.022, .022]:
		_at(TRIM, MeshKit.cbox(.004, height - .01, .01, Vector3(x, 0, .021)), t)
	_at(CHROME, MeshKit.cbox(.022, .007, .01, Vector3(.009, 0, .026)), t)


func _stack() -> void:
	# The sport panel leans in towards the driver. Work in its own plane, x right, y up.
	var t := Transform3D(Basis(Vector3.UP, -.23 if sport else 0.) * _face(.14), Vector3(.02, .79, .55))
	_at(dash_top, _pad(.28, .264, .195, .027), t.translated_local(Vector3(0, 0, -.09)))
	_at(TRIM, _pad(.253, .233, .028, .013), t)
	for s: float in [-1., 1.]:
		_vent(t.translated_local(Vector3(.062 * s, .072, .011)), .109, .071)
		_at(accent, _pad(.011, .22, .018, .005), t.translated_local(Vector3(s * .13, 0, .007)))
	# Hazard switch between the vents and a cassette deck below them.
	_at("#a22e1f", MeshKit.cbox(.014, .028, .009, Vector3(0, .072, .019)), t)
	_mark(Signs.ribbon([Vector2(-.005, .068), Vector2(.005, .068), Vector2(0, .077), Vector2(-.005, .068)], .001, .024), t, "#ffc5a4")
	_at("#0f1114", MeshKit.cbox(.235, .066, .007, Vector3(0, -.001, .016)), t)
	_at("#414143", MeshKit.cbox(.131, .009, .003, Vector3(0, .024, .021)), t)
	_at("#08090b", MeshKit.cbox(.119, .004, .003, Vector3(0, .024, .023)), t)
	_mark(MeshKit.cbox(.14, .023, .002, Vector3(0, .005, .021)), t, "#234a38" if nordic else "#39160d")
	_mark(Signs.text("96,4", -.005, .0022, .54, .023, .3), t)
	for k in 5:  # signal bars
		var h := .002 + k * .002
		_mark(MeshKit.cbox(.003, h, .001, Vector3(-.061 + k * .005, .001 + h / 2, .023)), t)
	for k in 6:
		var x := -.06 + k * .024
		_at(dash_top, MeshKit.cbox(.021, .014, .008, Vector3(x, -.02, .023)), t)
		_mark(MeshKit.cbox(.009, .002, .002, Vector3(x, -.02, .028)), t)
	for s: float in [-1., 1.]:
		_dial_knob(t, .094 * s, .003, .016, .34 * s)
	if nordic:
		for k in 3:
			_dial_knob(t, (k - 1) * .074, -.074, .022, -.5 + k * .8)
			for j in 9:
				var pos := Vector2.from_angle(PI * (1.14 - .16 * j)) * .031
				var col := ("#638cd5" if j < 4 else "#df5433") if k == 0 else "#bbb9a9"
				_mark(MeshKit.cbox(.005, .005, .002, Vector3((k - 1) * .074 + pos.x, -.074 + pos.y, .016)), t, col)
	else:
		_mark(MeshKit.cbox(.116, .028, .002, Vector3(0, -.057, .016)), t, "#38190e")
		_mark(Signs.text("21    21", -.068, .0023, .56, .018, .3), t)
		for s: float in [-1., 1.]: _dial_knob(t, s * .088, -.074, .021, .6 * s)
		for k in 4:
			var x := -.045 + k * .03
			_at("#424248", MeshKit.cbox(.027, .019, .01, Vector3(x, -.09, .018)), t)
			_mark(MeshKit.cbox(.014, .003, .002, Vector3(x, -.09, .024)), t)
	# Keep the original working clock and auxiliary gauges lower down, under the heater.
	_add(dash_top, MeshKit.xf(MeshKit.prism([.11, .428, .713, .389], [.134, .56, .736, .697]), Transform3D(Basis(), Vector3(.02, 0, 0))))
	_at("#17171b", _pad(.235, .077, .081, .016), Transform3D(_face(LEAN), extra + Vector3(0, -.011, .042)))


func _dial_knob(t: Transform3D, x: float, y: float, r: float, angle: float) -> void:
	var knob := t * Transform3D(Basis(Vector3.BACK, angle), Vector3(x, y, .022))
	_at(accent, MeshKit.cylinder(r, r, .014, 16), knob.rotated_local(Vector3.RIGHT, PI / 2))
	_at("#323238", MeshKit.cylinder(r * .83, r, .009, 16), knob.translated_local(Vector3(0, 0, .011)).rotated_local(Vector3.RIGHT, PI / 2))
	_mark(MeshKit.cbox(.003, r * .55, .002, Vector3(0, r * .56, .016)), knob)


func _middle() -> void:  # radio, heater and the console between the seats
	if nordic or sport:
		_stack()
		_console()
		return
	var x := .02
	# The centre stack flares out at the dash and steps down to the transmission tunnel.
	_add(DARK, _sweep([[.64, .806], [.61, .8], [.605, .79], [.6, .6], [.52, .49], [.415, .45], [.415, .32]], x - .125, x + .125))
	for side: float in [-1., 1.]:
		var edge := x + side * .125
		var cheek := [Vector3(edge, .8, .61), Vector3(edge, .6, .6), Vector3(edge, .49, .52),
			Vector3(edge, .45, .415), Vector3(edge, .32, .415), Vector3(edge, .32, .95), Vector3(edge, .816, .7)]
		_add("#373940", MeshKit.quads(cheek, [[0, 1, 5, 6], [1, 2, 4, 5]]))
		_add("#373940", PackedVector3Array([cheek[2], cheek[3], cheek[4]]))
		_at("#565960", _pad(.026, .213, .048, .012), Transform3D(Basis(Vector3.RIGHT, .025), Vector3(x + side * .111, .7, .61)))
		_add(TRIM, MeshKit.bar(Vector3(x + side * .099, .599, .591), Vector3(x + side * .099, .79, .595), .005))
	var front := Transform3D(_face(-.02), Vector3(x, .76, .6))  # its face: x to the right as one sees it
	_at("#15161a", MeshKit.cbox(.19, .056, .01), front)
	_mark(MeshKit.cbox(.09, .022, .002, Vector3(0, .008, .006)), front, "#2c5236")
	_mark(Signs.text("96,4", .001, .0021, .5, .0075, .3), front, "#b6f2b0")
	for s: float in [-1.0, 1.0]:
		_at(TRIM, MeshKit.xf(MeshKit.cylinder(.012, .013, .016, 12), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * .075, 0, .012))), front)
		_at(CHROME, MeshKit.cbox(.002, .01, .002, Vector3(s * .075, .004, .021)), front)
	for k in 6: _at(DASH, MeshKit.cbox(.013, .008, .006, Vector3(-.043 + k * .017, -.016, .006)), front)
	# a row of buttons, the middle one with the red triangle
	for k in 5: _at(TRIM, MeshKit.cbox(.03, .018, .008, Vector3(-.072 + k * .036, -.045, .004)), front)
	_mark(Signs.ribbon(PackedVector2Array([Vector2(-.006, -.0495), Vector2(.006, -.0495), Vector2(0, -.0395), Vector2(-.006, -.0495)]), .0011, .009), front, "#e8402c")
	for k: int in [0, 1, 3, 4]: _mark(MeshKit.cbox(.008, .002, .001, Vector3(-.072 + k * .036, -.045, .0085)), front, "#77776f")
	for k in 3:  # the heater: how warm, how strong, where to
		var c := Vector3(-.066 + k * .066, -.092, .008)
		_at(TRIM, MeshKit.xf(MeshKit.cylinder(.019, .022, .018, 14), Transform3D(Basis(Vector3.RIGHT, PI / 2), c)), front)
		_at(HEADLINER, MeshKit.xf(MeshKit.cbox(.003, .015, .003, Vector3(0, .01, .011)), Transform3D(Basis(Vector3.BACK, [.9, -.5, .2][k]), c)), front)
		for j in 7: _mark(MeshKit.xf(MeshKit.cbox(.002, .004, .001, Vector3(0, .028, -.002)), Transform3D(Basis(Vector3.BACK, 1.8 - j * .6), c)), front, ["#3a5f90", "#3a5f90", "#77776f", "#77776f", "#77776f", "#90382a", "#90382a"][j] if k == 0 else "#77776f")
	_at("#0d0e10", MeshKit.cbox(.19, .035, .004, Vector3(0, -.137, .002)), front)  # an ashtray nobody has used, and the lighter
	_at(TRIM, MeshKit.cbox(.12, .028, .008, Vector3(-.03, -.137, .004)), front)
	_at(CHROME, MeshKit.xf(MeshKit.cylinder(.009, .009, .01, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(.065, -.137, .008))), front)
	_console()


func _console() -> void:
	# A shallow cubby under the controls, with a lip to keep things from sliding out.
	_add("#323437", MeshKit.xf(MeshKit.prism([.092, .429, .53, .453], [.104, .462, .56, .507]), Transform3D(Basis(), Vector3(.02, 0, 0))))
	_at(TRIM, _pad(.215, .021, .119, .014), Transform3D(Basis(), Vector3(.02, .512, .517)))
	_add("#111216", MeshKit.cbox(.185, .031, .009, Vector3(.02, .54, .483 if nordic or sport else .547)))
	_add("#606369", MeshKit.cbox(.214, .012, .012, Vector3(.02, .524, .463)))
	for s: float in [-1., 1.]:
		_add(DARK, MeshKit.cbox(.016, .058, .097, Vector3(.02 + s * .099, .541, .516)))
	_add("#32353b", MeshKit.prism([.144, -.363, .491, .315], [.109, -.35, .445, .448]))
	_at(DARK, _pad(.225, .03, .793, .025), Transform3D(Basis(), Vector3(0, .435, .043)))
	for s: float in [-1., 1.]:
		var rim := Transform3D(Basis(), Vector3(s * .103, .456, .048))
		_at("#53565d", _pad(.018, .035, .771, .008), rim)
		_at(accent, _pad(.014 if nordic or sport else .006, .004, .74, .002), rim.translated(Vector3(0, .018, 0)))
	# Rubber gaiter folding back on itself, with a narrow metal collar and the shift diagram.
	var gear := Transform3D(Basis(), Vector3(0, .457, .302))
	_at(accent if nordic or sport else "#85848a", _pad(.174, .016, .208, .023), gear)
	_at(TRIM, _pad(.164, .017, .199, .022), gear.translated(Vector3(0, .005, 0)))
	for k in 4:
		var r := .072 - k * .013
		var fold := gear.translated(Vector3(0, .021 + k * .023, -.004 * k))
		_at("#252528", MeshKit.cylinder(r - .021, r, .024, 12), fold, HIDE)
		_at("#3b3a3b", MeshKit.cylinder(r, r - .01, .009, 12), fold.translated(Vector3(0, -.01, 0)), HIDE)
	_add("#898786", MeshKit.bar(Vector3(0, .551, .29), Vector3(0, .67, .27), .014))
	_at(CHROME, MeshKit.cylinder(.019, .021, .008, 12), gear.translated(Vector3(0, .117, -.012)))
	var knob := Transform3D(Basis(Vector3.RIGHT, -.17), Vector3(0, .678, .269))
	_at(accent if nordic else TRIM, _pad(.061, .069, .057, .028), knob, HIDE)
	_at("#737576", MeshKit.cylinder(.018, .02, .004, 16), knob.translated_local(Vector3(0, .035, 0)))
	_at("#191a1d", MeshKit.cylinder(.016, .016, .002, 16), knob.translated_local(Vector3(0, .037, 0)))
	for x: float in [-.008, 0., .008]:
		_at(HEADLINER, MeshKit.cbox(.0017, .001, .016, Vector3(x, .0385, 0)), knob)
	_at(HEADLINER, MeshKit.cbox(.016, .001, .0017, Vector3(0, .0385, 0)), knob)
	# Ribbed change tray, handbrake in a separate slot and a cassette in its case.
	_at("#17181b", _pad(.193, .009, .144, .012), Transform3D(Basis(), Vector3(0, .453, .114)), RUBBER)
	for k in 10: _add("#303138", MeshKit.cbox(.171, .003, .003, Vector3(0, .458, .061 + k * .012)))
	for z: float in [.04, .187]:
		_at(DARK, _pad(.19, .023, .017, .007), Transform3D(Basis(), Vector3(0, .46, z)))
	for c: Array in [[-.026, .1, "#c79a4a"], [.008, .124, CHROME], [.024, .093, "#b8763a"]]:
		var coin := Transform3D(Basis(), Vector3(c[0], .461, c[1]))
		_at(c[2], MeshKit.cylinder(.012, .012, .003, 12), coin)
		_at("#887759", MeshKit.cylinder(.009, .009, .001, 12), coin.translated(Vector3(0, .002, 0)))
	_at(TRIM, _pad(.064, .023, .273, .024), Transform3D(Basis(), Vector3(-.045, .452, -.117)))
	_add("#303136", MeshKit.bar(Vector3(-.045, .454, -.229), Vector3(-.045, .507, -.055), .026))
	_at("#474449", _pad(.041, .041, .137, .019), Transform3D(Basis(Vector3.RIGHT, -.294), Vector3(-.045, .512, -.043)), HIDE)
	_add(CHROME, MeshKit.bar(Vector3(-.045, .527, .019), Vector3(-.045, .533, .039), .016))
	var tape := Transform3D(Basis(Vector3.UP, -.088), Vector3(.044, .46, -.049))
	_at("#161719", _pad(.068, .019, .109, .004), tape)
	_at("#a89f83", MeshKit.cbox(.058, .002, .098, Vector3(0, .01, 0)), tape)
	for z: float in [-.019, -.01, -.001]:
		_at("#943e2d", MeshKit.cbox(.058, .001, .006, Vector3(0, .0115, z)), tape)
	_at("#353840", MeshKit.cbox(.058, .001, .031, Vector3(0, .0115, .024)), tape)
	for z: float in [.012, .035]:
		_at("#191a1c", MeshKit.cylinder(.006, .006, .001, 10), tape.translated_local(Vector3(0, .0125, z)))
	_at(TRIM, _pad(.195, .055, .097, .02), Transform3D(Basis(), Vector3(0, .472, -.3)))
	_at(DARK, _pad(.201, .038, .103, .027), Transform3D(Basis(), Vector3(0, .512, -.3)), HIDE)


func _doors() -> void:
	for s: float in [-1.0, 1.0]:
		_add(dash_top, _sweep([[.93, SILL], [-2.02, SILL]], s * .8, s * .745))  # the padded top of the doors, and its edge
		_add(dash_top, MeshKit.quads([Vector3(s * .745, SILL, .93), Vector3(s * .745, SILL, -2.02), Vector3(s * .752, .885, -2.02), Vector3(s * .752, .885, .93)], [[0, 1, 2, 3]]))
		_add(dash_face, _side(s, .768, .8, .3, .9, -2.02, .95))
		for z: float in [.62, -.52]:  # front and back door
			var back_ := z - (1.06 if z > 0.0 else .72)
			var span: float = z - back_
			var panel := Transform3D(Basis(), Vector3(s * .771, .614, (back_ + z) / 2))
			_at("#383c43", _pad(.025, .539, span - .022, .012), panel)
			_at(dash_face if nordic or sport else "#696c72", _pad(.025, .506, span - .044, .012), panel.translated(Vector3(-s * .007, 0, 0)))
			_at("#31343b", _pad(.022, .023, span - .057, .009), panel.translated(Vector3(-s * .013, .063, 0)))
			var card := Transform3D(Basis(), Vector3(s * .766, .78, (back_ + z) / 2))
			_at("#444953", _pad(.04, .192, span - .095, .018), card)
			_at(upholstery, _pad(.037, .175, span - .11, .015), card.translated_local(Vector3(-s * .009, 0, 0)), HIDE if sport else FABRIC if nordic else CHECK_DOOR)
			_add(TRIM, _side(s, .764, .8, .878, .884, back_ + .05, z - .06))
			if nordic or sport:
				_at(accent, _pad(.024, .031, span - .075, .009), card.translated_local(Vector3(-s * .029, .097, 0)))
				_add("#e0c296" if nordic else CHROME, _side(s, .724, .73, .884, .887, back_ + .046, z - .046))
			else:
				_add(STRIPE, _side(s, .751, .767, .887, .895, back_ + .05, z - .06))
			var arm := Transform3D(Basis(), Vector3(s * .731, .666, card.origin.z - .05))
			# A hollow grip, with a raised padded lip around a lower, dark floor.
			var pull := z - .35
			_at("#313339", _pad(.095, .068, span - .36, .033), arm.translated(Vector3(s * .009, -.039, 0)))
			_at("#15171b", _pad(.074, .01, .178, .023), Transform3D(Basis(), Vector3(s * .725, .647, pull)))
			for edge: float in [-1., 1.]:
				_at("#52555c", _pad(.026, .046, .181, .012), Transform3D(Basis(), Vector3(s * .73 + edge * .035, .662, pull)))
			var start: float = back_ + .12
			_at("#8a735d" if nordic else DARK, _pad(.098, .049, pull - .068 - start, .019), Transform3D(Basis(), Vector3(s * .73, .6605, (pull - .068 + start) / 2)))
			_at("#8a735d" if nordic else DARK, _pad(.098, .049, .072, .018), Transform3D(Basis(), Vector3(s * .73, .6605, pull + .106)))
			_at("#42454a", _pad(.028, .071, .167, .013), Transform3D(Basis(), Vector3(s * .738, .825, z - .17)))
			_at(TRIM, _pad(.021, .055, .144, .01), Transform3D(Basis(), Vector3(s * .715, .826, z - .17)))
			_add("#55555a", MeshKit.xcyl(.014, .02, Vector3(s * .705, .821, z - .22), 10))
			_add("#969593", MeshKit.bar(Vector3(s * .699, .821, z - .22), Vector3(s * .689, .834, z - .124), .014, .016))
			_add("#a4402e", _side(s, .701, .712, .82, .837, z - .114, z - .107))
			var pin := Vector3(s * .762, SILL + .012, back_ + .1)
			_at(TRIM, MeshKit.cylinder(.006, .007, .03, 8), Transform3D(Basis(), pin))
			if nordic or sport:
				# Electric window switches in the armrest.
				for dz: float in [-.015, .015]:
					var rocker := Vector3(s * .727, .686, pull + .106 + dz)
					_add(TRIM, MeshKit.cbox(.037, .008, .025, rocker))
					_add(CHROME, MeshKit.cbox(.015, .002, .003, rocker + Vector3(0, .005, .006)))
				if sport:
					_add(TRIM, MeshKit.bar(Vector3(s * .709, .672, pull - .079), Vector3(s * .718, .809, z - .231), .036, .029), HIDE)
			else:
				var hub := Vector3(s * .751, .535, z - .32)  # the window's handle
				_add(TRIM, MeshKit.xcyl(.024, .03, hub, 12))
				_add(CHROME, MeshKit.bar(hub + Vector3(-s * .014, 0, 0), hub + Vector3(-s * .024, .044, -.074), .014))
				_add(TRIM, MeshKit.xcyl(.017, .045, hub + Vector3(-s * .039, .044, -.074), 12))
			# The map pocket stands away from the door, with a folded leaflet in front.
			var length := .444 if z > 0. else .208  # clear the rear cushion
			var pocket := Transform3D(Basis(), Vector3(s * .72, .427, z - .094 - length / 2))
			_at(TRIM, _pad(.091, .022, length, .028), pocket.translated(Vector3(0, -.048, 0)))
			_at("#121317", _pad(.079, .044, length - .029, .023), pocket.translated(Vector3(0, -.026, 0)))
			for end: float in [-1., 1.]:
				_at(DARK, _pad(.092, .086, .019, .008), pocket.translated(Vector3(0, -.006, end * (length / 2 - .01))))
			_at("#444852", _pad(.023, .087, length - .004, .011), pocket.translated(Vector3(-s * .038, -.006, 0)))
			_at("#636770", _pad(.03, .014, length - .004, .013), pocket.translated(Vector3(-s * .038, .034, 0)))
			if z > 0.:
				var paper := pocket * Transform3D(Basis(Vector3.RIGHT, -.12), Vector3(0, .027, -.069))
				_at("#c5b99c", MeshKit.cbox(.011, .102, .172), paper)
				_at("#b05332" if s > 0. else "#406375", MeshKit.cbox(.012, .012, .172, Vector3(0, .033, 0)), paper)
				_at("#dfd9c6", MeshKit.cbox(.003, .095, .08, Vector3(-s * .014, .006, .027)), paper)
			var speaker := Vector3(s * .75, .551, z - .152)
			_add("#46474a", MeshKit.xcyl(.074, .04, speaker, 24))
			_add("#757477", MeshKit.xcyl(.066, .006, speaker + Vector3(-s * .021, 0, 0), 24))
			_add("#15171c", MeshKit.xcyl(.062, .009, speaker + Vector3(-s * .022, 0, 0), 24))
			for k in range(-5, 6):
				var r := sqrt(.061 * .061 - k * k * .0001)
				_add(DARK, MeshKit.cbox(.004, .004, r * 2, speaker + Vector3(-s * .028, k * .01, 0)))


# A soft-edged block. Chamfer the corners in plan and roll both rims inwards.
static func _pad(width: float, height: float, depth: float, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var prev := PackedVector3Array()
	var bevel := minf(height * .42, r * .8)
	var steps := 1 if r < .014 else 2
	var rows := [Vector2(-height / 2, bevel), Vector2(-height / 2 + bevel, 0),
		Vector2(height / 2 - bevel, 0), Vector2(height / 2, bevel)]
	if bevel > .008:
		rows.insert(3, Vector2(height / 2 - bevel * .28, bevel * .3))
		rows.insert(1, Vector2(-height / 2 + bevel * .28, bevel * .3))
	for row: Vector2 in rows:
		var ring := PackedVector3Array()
		for i in 4:
			var a := i * PI / 2
			var corner := Vector3(signf(cos(a + PI / 4)) * (width / 2 - r), row.x, signf(sin(a + PI / 4)) * (depth / 2 - r))
			for j in steps + 1:
				var b := a + j * PI / (2 * steps)
				ring.append(corner + Vector3(cos(b), 0, sin(b)) * (r - row.y))
		for i in ring.size():
			if is_equal_approx(row.y, bevel): out.append_array([Vector3(0, row.x, 0), ring[i - 1], ring[i]])
			if not prev.is_empty(): out.append_array([prev[i - 1], prev[i], ring[i], prev[i - 1], ring[i], ring[i - 1]])
		prev = ring
	return out


# A section from the centre out to the side and round to the underside.
# Half-width fraction, height above the insert (mm), extra rise at full bolster (mm), shade.
const PAD := [
	[0., 0, 0, 1.04], [.48, 2, 0, 1.0], [.60, -1, 0, .90], [.637, -8, 0, .56],
	[.65, -7, 4, .58], [.71, 0, 24, .81], [.79, 3, 43, 1.08], [.87, 2, 46, 1.13],
	[.91, -1, 42, 1.0], [.93, -3, 38, .92], [.97, -14, 26, .82], [1., -40, 4, .76]
]


# Sweep the upholstery along local Y, with Z out of the cushion. Pinches between
# panels stop at the welt, so the side bolsters stay continuous through the seams.
func _cushion(t: Transform3D, width: float, length: float, depth: float, upright: bool, rear: bool) -> void:
	var to_bag := _bag_pose().inverse()
	var seams := [.22, .39, .56, .73] if nordic else [.35, .67] if sport else [.29, .5, .71]
	var lift := (.34 if rear else 1.0) * (1.0 if upright else .78)
	if not rear: lift *= 1.65 if sport else .78 if nordic else 1.
	var rows := [0., .023, .06, .105]
	for seam: float in seams:
		rows.append_array([seam - .045, seam, seam + .045])
	rows.append_array([.875, .92, .97, 1.])
	var prev := PackedVector3Array()
	var shade := PackedFloat32Array()
	for u: float in rows:
		var end := smoothstep(.87, 1., maxf(u, 1. - u))
		var w := width * (1. - end * .095 - (.13 * smoothstep(.38, 1., u) if upright else 0.))
		var swell := lift * smoothstep(.025, .24, u) * (1. - smoothstep(.69, .965, u))
		var pinch := 1. if u in seams else 0.
		var lumbar := .018 * sin(u * TAU) if upright else .006 * cos(u * TAU)
		var points := PackedVector3Array()
		var tone := PackedFloat32Array()
		for i in range(1 - PAD.size(), PAD.size()):
			var j := absi(i)
			var p: Array = PAD[j]
			var seam := pinch if j <= 3 else 0.
			var z: float = depth + lumbar + .001 * (p[1] + p[2] * swell) - .009 * seam - end * .042
			points.append(Vector3(signi(i) * w * p[0], length * u, z))
			tone.append(p[3] * (1. - .35 * seam - .19 * end))
		points.append_array([Vector3(w * .97, length * u, .016), Vector3(w * .88, length * u, 0),
			Vector3(-w * .88, length * u, 0), Vector3(-w * .97, length * u, .016)])
		tone.append_array([.62, .52, .52, .62])
		points = t * points
		if not upright and not rear and t.origin.x < 0:  # shadow under the bag
			for i in points.size():
				var d := (to_bag * points[i]).abs()
				tone[i] *= lerpf(.48, 1., smoothstep(-.02, .055, maxf(d.x - .13, d.z - .075)))
		for i in points.size():
			var j := (i + 1) % points.size()
			if u == 0. or u == 1.:
				var centre := t * Vector3(0, length * u, depth * .32)
				_add(upholstery if nordic or sport else "#59616e", PackedVector3Array([centre, points[i], points[j]]), FABRIC)
			if prev.is_empty(): continue
			var band := absf(i + .5 - (PAD.size() - 1))
			var middle := band < 3. and u > .105 and u <= .875
			var cloth := Color(insert if middle else upholstery)
			if band == 8.5: cloth = Color(insert if nordic or sport else "#a5a9ae")
			var kind := HIDE if sport else FABRIC
			if middle and not (sport or nordic): kind = CHECK_BACK if upright else CHECK_BASE
			for corner: int in [0, 1, 3, 0, 3, 2]:
				var k := i if corner % 2 == 0 else j
				var v := points[k] if corner >= 2 else prev[k]
				var c := cloth * (tone[k] if corner >= 2 else shade[k]) * lerpf(.5, .85, smoothstep(.3, 1., v.y))
				c.a = kind
				solid[0].append(v)
				solid[1].append(c)
		prev = points
		shade = tone


func _seats() -> void:
	for rear: bool in [false, true]:
		var z := -1.32 if rear else -.36
		var h := .50 if rear else .56
		var w := .30 if rear else .235
		var bench := Transform3D(Basis(Vector3.RIGHT, -.3), Vector3(0, .5, z))
		for s: float in [-1., 1.]:
			var x := s * (.404 if rear else .38)
			var back := bench.translated(Vector3(x, 0, 0))
			var seat := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(x, .4, -.85 if rear else .22))
			_cushion(seat, w, .49 if rear else .575, .129 if rear else .146, false, rear)
			_cushion(back.translated_local(Vector3(0, 0, -.067)), w, h, .126, true, rear)
			for side: float in [-.058, .058]:
				_at(TRIM, MeshKit.cylinder(.014, .016, .012, 8), back.translated_local(Vector3(side, h, -.008)))
				_at(CHROME, MeshKit.cylinder(.006, .006, .078, 8), back.translated_local(Vector3(side, h + .035, -.008)))
			var head := back.translated_local(Vector3(0, h + .113, 0))
			if nordic:
				# Open, slatted headrest.
				for end: float in [-1., 1.]:
					_at(upholstery, _pad(.254, .049, .106, .024), head.translated_local(Vector3(0, end * .057, 0)), FABRIC)
					_at(upholstery, _pad(.045, .117, .103, .022), head.translated_local(Vector3(end * .104, 0, 0)), FABRIC)
				for y: float in [-.014, .014]:
					_at(dash_face, _pad(.171, .013, .054, .006), head.translated_local(Vector3(0, y, 0)))
			else:
				_at(upholstery, _pad(.236, .136, .111, .041), head, HIDE if sport else FABRIC)
				_at(insert if sport else "#8993a0", _pad(.239, .004, .114, .038), head.translated_local(Vector3(0, -.021, 0)), FABRIC)
			if rear: continue
			_at(TRIM, _pad(.34, .27, .025, .011), back.translated_local(Vector3(0, .235, -.071)))
			_at(TRIM, _pad(.392, .079, .44, .03), Transform3D(Basis(), Vector3(x, .378, -.08)))
			for dx: float in [-.162, .162]:
				_add(DARK, MeshKit.cbox(.032, .044, .55, Vector3(x + dx, .345, -.08)))
		if rear:
			_at(upholstery, _pad(1.42, .48, .1, .035), bench.translated_local(Vector3(0, .245, -.022)), FABRIC)
			_at(upholstery, _pad(.223, .49, .136, .04), bench.translated_local(Vector3(0, .25, -.008)), FABRIC)
			_at(upholstery, _pad(1.42, .112, .541, .044), Transform3D(Basis(), Vector3(0, .441, -1.135)), FABRIC)
			_at(upholstery, _pad(.219, .124, .47, .04), Transform3D(Basis(), Vector3(0, .46, -1.09)), FABRIC)


# A few flat marks in the existing cabin mesh. Keep their pattern the same on every trip.
func _wear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1989
	# Sand and dried mud in the driver's footwell, mostly under the heels and between the raised ribs.
	for k in 130:
		var x := rng.randfn(.39 if k % 3 else .51, .044)
		var z := rng.randfn(.51, .084)
		if x < .215 or x > .545 or z < .34 or z > .72: continue
		var rib := fposmod(z - .34, .06)
		var y := .3316 if rib < .015 else .3266
		var r := rng.randf_range(.002, .006)
		if k % 9 == 0 and rib > .018 and rib < .054: r *= 3
		_stain(["#82735c", "#655b50", "#a69576", "#504d48"][k % 4], Vector3(x, y, z), r, r * .8, rng)
	# The driver's elbow has rubbed the grain smooth. Short scratches run out from the door pull.
	for k in 14:
		var pos := Vector3(rng.randf_range(.705, .725), .6856, rng.randf_range(-.078, .066))
		var worn := ("#977f67" if k % 3 else "#816b57") if nordic else ("#616063" if k % 3 else "#565559")
		_stain(worn, pos, .009, rng.randf_range(.01, .04), rng)
	for k in 6:
		var p := Vector3(rng.randf_range(.704, .738), .6858 + k * .00004, .2 - rng.randf_range(.003, .026))
		_add("#87827e", MeshKit.bar(p, p + Vector3(.009, 0, rng.randf_range(-.022, -.008)), .0015, .0005))
	# Broken ring from a cup beside the map, and dust caught along the demister slots.
	var top := Transform3D(Basis(Vector3.RIGHT, -.1326), Vector3(-.237, .9447, .778))
	for arc: Vector2 in [Vector2(.1, 1.8), Vector2(2.4, 4.9), Vector2(5.3, 5.9)]:
		var line := PackedVector2Array()
		for j in 10: line.append(Vector2.from_angle(lerpf(arc.x, arc.y, j / 9.0)) * rng.randf_range(.036, .037))
		_at("#786855", Signs.ribbon(line, .002, 0, true), top * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	for k in 64:
		var z := rng.randf_range(.864, .888)
		var pos := Vector3(rng.randf_range(-.64, .64), .956 + (z - .86) * .094, z)
		_stain("#817d73" if k % 3 else "#686965", pos, rng.randf_range(.002, .01), .004, rng)


func _stain(col: String, p: Vector3, w: float, d: float, rng: RandomNumberGenerator) -> void:
	p.y += w * .015 + d * .009  # separate overlapping marks
	var edge := PackedVector3Array()
	for i in 7:
		var a := TAU * i / 7.0
		edge.append(p + Vector3(w * cos(a), 0, d * sin(a)) * rng.randf_range(.58, 1.0))
	var tris := PackedVector3Array()
	for i in edge.size(): tris.append_array([p, edge[i - 1], edge[i]])
	_add(col, tris)


static func _bag_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 1.24), Vector3(-.395, .531, -.068))


func _things() -> void:  # what one has with one on a day out with the camera
	# The bag sinks into the cushion a little. Turn the brass clasps towards the driver.
	var bag := _bag_pose()
	_at(LEATHER, _pad(.26, .15, .15, .024), bag.translated_local(Vector3(0, .075, 0)), HIDE)
	_at("#40291e", _pad(.265, .019, .155, .023), bag.translated_local(Vector3(0, .02, 0)), HIDE)
	_at("#79523a", _pad(.27, .066, .163, .022), bag.translated_local(Vector3(0, .129, 0)), HIDE)
	_at("#ab7951", _pad(.271, .003, .164, .022), bag.translated_local(Vector3(0, .112, 0)), HIDE)
	for x: float in [-.073, .073]:
		_at("#51301e", _pad(.025, .114, .013, .006), bag.translated_local(Vector3(x, .097, .082)), HIDE)
		_at("#51301e", _pad(.025, .012, .151, .011), bag.translated_local(Vector3(x, .161, .009)), HIDE)
		_at("#51301e", MeshKit.bar(Vector3(x, .149, .082), Vector3(x, .16, .073), .025, .012), bag, HIDE)
		_at("#b99254", MeshKit.cbox(.032, .025, .006, Vector3(x, .082, .09)), bag)
		_at("#472d1c", MeshKit.cbox(.023, .017, .004, Vector3(x, .082, .094)), bag)
		_at("#d6ac66", MeshKit.cbox(.004, .014, .004, Vector3(x, .085, .097)), bag)
		_at("#d6ac66", MeshKit.cbox(.013, .01, .012, Vector3(x, .169, 0)), bag)
		_at(LEATHER, MeshKit.bar(Vector3(x, .17, 0), Vector3(x * .75, .21, -.018), .017, .012), bag, HIDE)
	_at("#64402a", _pad(.123, .019, .023, .011), bag.translated_local(Vector3(0, .21, -.018)), HIDE)
	# the place's map, folded, on the dash in front of the empty seat
	var paper := Transform3D(Basis(Vector3.UP, -.2) * Basis(Vector3.RIGHT, .13), Vector3(-.42, .955, .765))
	_at("#e9e4d2", MeshKit.box(-.075, .075, 0, .008, -.06, .06), paper)
	_at("#c9d8b0", MeshKit.box(-.07, .015, .008, .0085, -.05, .02), paper)
	_at("#e2c878", MeshKit.box(-.03, .068, .0082, .0088, .015, .05), paper)
	_at("#6b9ec4", MeshKit.box(.028, .036, .0084, .009, -.055, .055), paper)
	_at("#b8503a", MeshKit.box(-.07, .068, .0086, .0092, -.004, .001), paper)
	for x: float in [-.025, .025]: _at("#c8c2ae", MeshKit.box(x - .001, x + .001, .0088, .0095, -.06, .06), paper)
	# a blanket on the back seat
	for k in 3:
		var fold := Transform3D(Basis(Vector3.UP, -.09 + k * .06), Vector3(.37, .538 + k * .025, -1.1))
		_at("#8a362f", _pad(.325, .031, .277, .026), fold, FABRIC)
		for band: float in [-.085, .085]:
			_at("#d8cfb8", _pad(.33, .035, .035, .012), fold.translated_local(Vector3(0, 0, band)), FABRIC)
			_at("#33435a", _pad(.334, .039, .013, .006), fold.translated_local(Vector3(0, 0, band)), FABRIC)


# Slip the top margin between the visor and its lining. Keep the whole frame, even for a vertical shot.
func refresh_print() -> void:
	if print_photo:
		print_photo.queue_free()
		print_photo = null
	var file := Visor.selected()
	if file == "": return
	var image := Image.load_from_file(file)
	if not image or image.is_empty(): return
	var pixels := Vector2(image.get_size())
	var scale_px := minf(1.0, 512.0 / maxf(pixels.x, pixels.y))
	if scale_px < 1.0: image.resize(maxi(1, roundi(pixels.x * scale_px)), maxi(1, roundi(pixels.y * scale_px)), Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	var paper := QuadMesh.new()
	paper.size = pixels * minf(.119 / pixels.x, .066 / pixels.y) + Vector2(.008, .019)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/visor.gdshader")
	ink.set_shader_parameter("photo", ImageTexture.create_from_image(image))
	ink.set_shader_parameter("size_m", paper.size)
	paper.material = ink
	print_photo = MeshInstance3D.new()
	print_photo.mesh = paper
	print_photo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tilt := _face(-.48) * Basis(Vector3.BACK, -.055)
	var top := _roof(.47, .257) - Vector3.UP * .005
	print_photo.transform = Transform3D(tilt, top - tilt.y * paper.size.y * .5)
	add_child(print_photo)


func hang(id: String) -> void:
	if charm:
		charm.queue_free()
		charm = null
	if not Charms.ART.has(id): return
	charm = Node3D.new()
	charm.position = hook
	add_child(charm)
	var t := Transform3D(Basis(Vector3.UP, -.5) * _face(0) * .001, Vector3(0, -.076, 0))
	for x: float in [-3, 3]: _at("#be9f70", MeshKit.bar(Vector3(0, 76, 0), Vector3(x, 4, 0), 1.6), t)
	var layers: Array = Charms.ART[id]
	for k in layers.size():
		var p := Charms.points(layers[k])
		var tris := PackedVector3Array()
		for i in Geometry2D.triangulate_polygon(p):
			tris.append(Vector3(p[i].x, p[i].y, 4 + k * .2))
		if k == 0:  # back and edges of the wood
			for i in tris.size(): tris.append(tris[i] - Vector3.BACK * 8)
			for i in p.size():
				var a := Vector3(p[i - 1].x, p[i - 1].y, 4)
				var b := Vector3(p[i].x, p[i].y, 4)
				tris.append_array([a, b, b - Vector3.BACK * 8, a, b - Vector3.BACK * 8, a - Vector3.BACK * 8])
		_at(layers[k][0], tris, t)
	_put(charm)
	swing_rate = Vector2.ZERO


# Acceleration pulls the weight back, a left turn pulls it right. Damped pendulum, angles in radians.
func swing(dt: float, forward: float, left: float) -> void:
	if not charm: return
	var target := (Vector2(forward, -left) * .045).limit_length(.25)
	var angle := Vector2(charm.rotation.x, charm.rotation.z)
	dt = minf(dt, .05)
	swing_rate += ((target - angle) * 110.0 - swing_rate * 5.0) * dt
	angle += swing_rate * dt
	charm.rotation = Vector3(angle.x, 0, angle.y)


func _mirrors() -> void:
	rear = SubViewport.new()
	rear.size = Vector2i(480, 160)
	rear.transparent_bg = true
	rear.positional_shadow_atlas_size = 0
	rear.render_target_update_mode = SubViewport.UPDATE_DISABLED
	back = Camera3D.new()
	back.fov = 38.0
	back.near = .1
	back.far = 150.0
	back.cull_mask = 0xfffff & ~22  # neither picture's own pass (main.gd, discoveries.gd), and the sun without shadows
	back.environment = Environment.new()
	back.environment.fog_enabled = true  # the picture's haze is in post.gdshader, which this one does not have
	back.environment.fog_mode = Environment.FOG_MODE_DEPTH
	back.environment.fog_depth_begin = 30.0
	back.environment.fog_depth_end = back.far - 5.0
	back.environment.fog_density = 1.0
	rear.add_child(back)
	add_child(rear)
	mirror.shader = load("res://shaders/mirror.gdshader")
	mirror.set_shader_parameter("rear", rear.get_texture())
	for m: Array in [[Vector3(.0, 1.318, .33), Vector2(.215, .06), Vector3(0, .0, -1), .0], [Vector3(.855, .995, .652), Vector2(.155, .09), Vector3(.1, -.01, -1), .5], [Vector3(-.855, .995, .652), Vector2(.155, .09), Vector3(-.12, -.01, -1), .5]]:
		var at: Vector3 = m[0]
		var face: Vector3 = (at.direction_to(EYE) + m[2].normalized()).normalized()  # half way between the eye and what it shall show
		var t := Transform3D(Basis.looking_at(-face, Vector3.UP), at)
		if m[3] == 0.0:  # the one inside: a frame, its lever, and the arm up to the roof
			hook = t * Vector3(.057, -.034, -.017)
			_at(TRIM, MeshKit.prism([m[1].x / 2 + .008, -.03, -.002, -m[1].y / 2 - .007], [m[1].x / 2 + .012, -.03, -.002, m[1].y / 2 + .007]), t)
			_at(TRIM, MeshKit.cbox(.02, .014, .012, Vector3(0, -m[1].y / 2 - .012, -.014)), t)
			_add(TRIM, MeshKit.bar(at + Vector3(0, .02, .02), Vector3(0, 1.385, .3), .014), 1.0, false)
		else: _at("#101114", MeshKit.cbox(m[1].x + .016, m[1].y + .016, .01, Vector3(0, 0, -.0055)), t)
		_put(self)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		for i in 8:
			for j in 4:
				for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var q: Vector2 = ((Vector2(i, j) + c) / Vector2(8, 4) - Vector2(.5, .5)) * m[1]
					v.append(t * Vector3(q.x, q.y, .001))
					n.append(t.basis * Vector3(q.x * m[3] * 2.0, q.y * m[3] * 2.0, 1).normalized())  # those outside bulge, and show more
		var mi := MeshInstance3D.new()
		mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, v, PackedColorArray(), PackedInt32Array(), {}, n)
		mi.material_override = mirror
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _panes() -> void:
	pane.shader = load("res://shaders/pane.gdshader")
	pane.render_priority = 1  # after the picture's own pass, which draws over all glass before it
	pane.set_shader_parameter("arm", ARMS)
	pane.set_shader_parameter("reach", REACH)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var add := func(c: Array, kind: Color) -> void:  # four corners: foot, foot, top, top
		var foot: Vector3 = (c[0] + c[1]) / 2.0
		var across: Vector3 = c[1].direction_to(c[0])
		var up: Vector3 = ((c[2] + c[3]) / 2.0 - foot).slide(across).normalized()
		for i: int in [0, 1, 2, 0, 2, 3]:
			v.append(c[i])
			n.append(across.cross(up))
			uv.append(Vector2((c[i] - foot).dot(across), (c[i] - foot).dot(up)))
			col.append(kind)
	var mirrored := func(p: Vector3) -> Vector3: return Vector3(-p.x, p.y, p.z)
	add.call([SCREEN[0], mirrored.call(SCREEN[0]), mirrored.call(SCREEN[1]), SCREEN[1]], Color(1, 0, 0))
	var hatch := [Vector3(.72, .95, -2.05), Vector3(.555, 1.34, -1.935)]
	add.call([hatch[0], mirrored.call(hatch[0]), mirrored.call(hatch[1]), hatch[1]], Color(0, 1, 0))
	for s: float in [-1.0, 1.0]:
		for z: Array in [[.93, -.47, -.45, .37], [-.47, -1.24, -1.18, -.45], [-1.24, -2.0, -1.92, -1.18]]:
			add.call([Vector3(s * .775, SILL, z[0]), Vector3(s * .775, SILL, z[1]), Vector3(s * .58, 1.39, z[2]), Vector3(s * .58, 1.39, z[3])], Color(0, 0, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, v, col, PackedInt32Array(), {}, n, uv)
	mi.material_override = pane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# the wipers lie on the glass outside
	var up := (Vector3(0, SCREEN[1].y, SCREEN[1].z) - Vector3(0, SCREEN[0].y, SCREEN[0].z)).normalized()
	var on := Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))
	for i in 2:
		var w := Node3D.new()
		w.position = Vector3(ARMS[i], SCREEN[0].y, SCREEN[0].z) + up * -COWL + on.z * .012
		w.set_meta("rest", on)
		w.basis = on
		var mid := Vector3(-(REACH[i] + .12) / 2.0, BESIDE[i], 0)  # where the arm holds the blade
		_at(TRIM, MeshKit.xf(MeshKit.cylinder(.014, .016, .024, 8), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)), Transform3D())
		_add(TRIM, MeshKit.bar(Vector3.ZERO, Vector3(-.09, .012, .014), .018, .01), 1.0, false)
		_add(TRIM, MeshKit.bar(Vector3(-.09, .012, .014), mid + Vector3(0, 0, .014), .009, .006), 1.0, false)
		_add(TRIM, MeshKit.cbox(.055, .015, .016, mid + Vector3(0, 0, .007)), 1.0, false)
		_add("#101114", MeshKit.bar(Vector3(-.12, BESIDE[i], 0), Vector3(-REACH[i], BESIDE[i], 0), .011, .008), 1.0, false)
		_put(w)
		add_child(w)
		wipers.append(w)


func _steering_pad() -> void:
	var horn := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -.015 if sport else -.011, 0))
	if sport:
		for angle: float in [0., PI, -PI / 2]:
			var spoke := Transform3D(Basis(Vector3.BACK, angle - PI / 2), Vector3.ZERO)
			_add(TRIM, MeshKit.xf(MeshKit.prism([.039, -.035, .012, .04], [.019, -.014, .009, .172]), spoke), HIDE, false)
			if angle < 0:
				_add(accent, MeshKit.xf(MeshKit.prism([.026, .011, .014, .078], [.011, .008, .011, .156]), spoke), 1., false)
			else:
				for k in 3:
					_add("#404044", MeshKit.xf(MeshKit.cbox(.041, .018, .007, Vector3(0, .093 + k * .021, .014)), spoke), 1., false)
					var button := spoke.translated_local(Vector3(0, .093 + k * .021, .018))
					if k == 1:
						for line: float in [-.004, 0., .004]:
							_add("#ddbba4", MeshKit.xf(MeshKit.cbox(.0015, .012, .002, Vector3(line, 0, 0)), button), 1., false)
						continue
					_add("#ddbba4", MeshKit.xf(MeshKit.cbox(.003, .011, .002), button), 1., false)
					if k == 0: _add("#ddbba4", MeshKit.xf(MeshKit.cbox(.011, .003, .002), button), 1., false)
		_add("#19191d", MeshKit.xf(MeshKit.cylinder(.079, .082, .048, 32), horn), 1., false)
		_add("#35353a", MeshKit.xf(MeshKit.cylinder(.067, .078, .019, 32), horn.translated(Vector3(0, 0, .032))), HIDE, false)
		_add("#414146", MeshKit.xf(MeshKit.cylinder(.061, .067, .004, 32), horn.translated(Vector3(0, 0, .043))), HIDE, false)
		# A small horn pictogram pressed into the leather.
		_add("#24242a", Signs.ribbon([Vector2(-.013, -.004), Vector2(-.004, -.004), Vector2(.008, .003), Vector2(.008, -.019), Vector2(-.004, -.012), Vector2(-.013, -.012), Vector2(-.013, -.004)], .0013, .046), 1., false)
		for y: float in [-.015, -.008, -.001]:
			_add("#24242a", MeshKit.bar(Vector3(.013, y, .046), Vector3(.019, y + (y + .008) * .5, .046), .002), 1., false)
	else:
		for s: float in [-1., 1.]:
			_add(dash_top, MeshKit.bar(Vector3(.061 * s, -.05, -.018), Vector3(.122 * s, -.136, 0), .039, .033), HIDE, false)
		_add(TRIM, MeshKit.xf(_pad(.36, .039, .067, .023), horn), HIDE, false)
		_add(dash_top, MeshKit.xf(_pad(.216, .058, .135, .036), horn), HIDE, false)
		_add("#383330", MeshKit.xf(_pad(.199, .022, .11, .027), horn.translated(Vector3(0, 0, .026))), HIDE, false)
		_add(accent, MeshKit.cbox(.148, .009, .004, Vector3(0, -.013, .038)), 1., false)
		for s: float in [-1., 1.]:
			for k in 4: _add("#726656", MeshKit.cbox(.003, .032, .003, Vector3((.119 + .007 * k) * s, -.011, .02)), 1., false)
	_add(TRIM, MeshKit.xf(MeshKit.cylinder(.03, .048, .2, 12), horn.translated(Vector3(0, 0, -.12))), 1., false)


func _wheel() -> void:  # in the wheel's own plane: x right, y up, z towards the driver
	const N := 48
	const M := 12
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * i / N
		var b := TAU * j / M
		var radius := .0195 + .005 * smoothstep(.91, 1., absf(cos(a)))  # thumb rests
		if sport: radius += .003
		var rim := .18 if sport else RIM
		return Vector3(cos(a), sin(a), 0) * (rim + radius * cos(b)) + Vector3(0, 0, radius * sin(b))
	# The dark finish wears thin on the raised grip under the palms, most on the left.
	var leather := func(i: int, j: int) -> Color:
		var pos := 32. * i / N
		var palm := maxf(0.0, maxf(.74 - absf(pos - 2.6) * .32, 1.0 - absf(pos - 13.1) * .34))
		var grip := Color("#4b3b31" if nordic else TRIM).lerp(Color("#68554a"), palm * maxf(0.0, sin(TAU * j / M)))
		var b := TAU * j / M
		var shade := .94 + .24 * sin(b) + .13 * cos(b) * sin(TAU * i / N)
		return Color(grip * shade, HIDE)
	for i in N:
		for j in M:
			for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.ZERO, Vector2i.ONE, Vector2i.DOWN]:
				var u := i + corner.x
				var v := j + corner.y
				solid[0].append(at.call(u, v))
				solid[1].append(leather.call(u, v))
	if sport or nordic:
		_steering_pad()
		return
	# Four padded spokes. The shoulders start behind the horn pad and flare into the grip.
	for s: float in [-1., 1.]:
		for angle: float in [.055, -.995]:
			var spoke := Transform3D(Basis(Vector3.BACK, angle * s) * Basis(Vector3.FORWARD, PI / 2 * s), Vector3(s * .013, -.014, 0))
			_add(TRIM, MeshKit.xf(MeshKit.prism([.036, -.031, .005, .044], [.018, -.012, .008, .164]), spoke), HIDE, false)
			_add("#343437", MeshKit.xf(MeshKit.prism([.027, .004, .011, .055], [.012, .007, .012, .164]), spoke), HIDE, false)
	var horn := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -.012, -.012))
	_add(TRIM, MeshKit.xf(_pad(.206, .048, .12, .035), horn), 1., false)
	_add("#424349", MeshKit.xf(_pad(.193, .036, .107, .031), horn.translated(Vector3(0, 0, .023))), HIDE, false)
	# Recessed ribs on the horn pad, with no maker's badge (D-019).
	for y: float in [-.017, -.011]:
		_add("#2e3035", MeshKit.cbox(.074, .0025, .002, Vector3(0, y, .029)), 1., false)
	_add(TRIM, MeshKit.xf(MeshKit.cylinder(.03, .048, .2, 12), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -.12))), 1.0, false)


func _gauge(at: Vector3, r: float, sweep: float, steps: int, every: int, red: Vector2, words := [], px := .0) -> void:  # its rim, marks and figures; every: how often a long mark; red: from where to where; words: [text, place 0..1]
	var t := Transform3D(_face(LEAN), at)
	var ring := PackedVector2Array()
	for i in 25: ring.append(Vector2.from_angle(TAU * i / 24.0) * (r + .005))
	_at("#0b0c0e", MeshKit.xf(MeshKit.cylinder(r + .005, r + .005, .001, 24), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)), t)
	_at(CHROME, Signs.ribbon(ring, .0012, .001), t)
	var spin := func(w: float) -> Basis: return Basis(Vector3.BACK, sweep / 2.0 - sweep * w)
	for i in steps + 1:
		var w := float(i) / steps
		var long := .17 if i % every == 0 else .1
		_mark(MeshKit.cbox(.0026 if i % every == 0 else .0016, r * long, .001, Vector3(0, r * (1.0 - long / 2.0), .0015)), t * Transform3D(spin.call(w), Vector3.ZERO), "#ff4a30" if w >= red.x and w <= red.y else dial_light)
	for w: Array in words:
		var p: Vector3 = spin.call(w[1]) * Vector3(0, r * .62, 0)
		_mark(Signs.text(w[0], p.y - 4.0 * px, px, .55, .0015, .3, 0.0, Vector2(p.x, 0)), t)


func _dials() -> void:
	var none := Vector2(2, 2)
	_gauge(speed_at, DIAL, SWEEP, 18, 5, none, [["50", 50 / TOP_KMH], ["100", 100 / TOP_KMH], ["150", 150 / TOP_KMH]], .0019)
	_gauge(revs_at, DIAL, SWEEP, 14, 2, Vector2(5900 / TOP_RPM, 1), [["1", 1 / 7.0], ["3", 3 / 7.0], ["5", 5 / 7.0]], .0022)
	_gauge(_on(DIALS, Vector2(-.027, .022)), SMALL, ARC, 4, 2, Vector2(0, .1))  # petrol
	_gauge(_on(DIALS, Vector2(.027, .022)), SMALL, ARC, 4, 2, Vector2(.9, 1))  # the engine's heat
	_gauge(extra, SMALL, TAU, 12, 3, none)  # the clock
	_gauge(extra + Vector3(.058, 0, 0), SMALL, ARC, 4, 2, Vector2(0, .1))  # oil
	_gauge(extra + Vector3(-.058, 0, 0), SMALL, ARC, 4, 2, Vector2(0, .1))  # volts
	var plane := Transform3D(_face(LEAN), DIALS)
	for line: Array in [[-.031, .006, -.031, .014, -.026, .014, -.026, .006, -.032, .006], [-.026, .012, -.0235, .011, -.0235, .007], [.027, .009, .027, .016], [.027, .0075]]:  # a petrol pump and a thermometer
		var p := PackedVector2Array()
		for i in range(0, line.size(), 2): p.append(Vector2(line[i], line[i + 1]))
		_mark(Signs.ribbon(p, .0007 if line.size() > 2 else .002, .0015), plane)
	for k: String in LAMPS: _at("#4a4d55", _lamp(k), plane)  # unlit
	for s: float in [-1.0, 1.0]:  # the stalks: indicators and lamps to the left, wipers to the right
		var root := HUB + Vector3(s * .04, -.047, .1)
		var tip := HUB + Vector3(s * .199, -.047, .075)
		_add(TRIM, MeshKit.bar(root, tip, .011, .014))
		_add(TRIM, MeshKit.xcyl(.012, .05, tip + Vector3(s * .021, 0, 0), 10))
		for dx: float in [.012, .035]:
			_add("#858785", MeshKit.xcyl(.0126, .002, tip + Vector3(s * dx, 0, 0), 10))
	_add(DARK, MeshKit.bar(HUB + Vector3(0, -.06, .07), HUB + Vector3(0, -.07, .24), .085, .05))  # the column's cover
	_add(CHROME, MeshKit.cbox(.006, .026, .022, HUB + Vector3(-.062, -.055, .115)))  # the key, and a tag on it
	_add("#2f6fae", MeshKit.cbox(.003, .045, .022, HUB + Vector3(-.066, -.1, .108)))


func _hand(at: Vector3, length: float, w: float) -> Node3D:
	var n := _facing(at, LEAN)
	_add(LIT, MeshKit.box(-w / 2, w / 2, -length * .2, length, .003, .004), PAINTED, false, marks)
	_at(TRIM, MeshKit.xf(MeshKit.cylinder(w * 1.4, w * 1.4, .003, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, .005))), Transform3D())
	_put(n)
	return n
