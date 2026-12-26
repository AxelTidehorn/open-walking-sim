# The inside of the player's own car as its driver sees it (Experiment, D-035), built here in code. The owner's model (CarModels) keeps its bonnet, doors and
# mirror housings; from the windows up it is swapped for slimmer posts and a lighter roof while one sits in it, for seen from inside its own were in the way.
# Drawn to fit the estate90's body: x to the car's left, y up, z towards the nose. Another type needs its own measures below. No make's interior is copied.
extends Node3D

const Visor := preload("res://visor.gd")
const Charms := preload("res://charms.gd")
const Signs := preload("res://world/signs.gd")
const EYE := Vector3(.36, 1.18, -.28)  # the driver's, from the middle of the car on the road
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


func _init(world_: WorldView) -> void:
	world = world_
	mats = [world.material(WorldGenerator.CABIN, false, false), world.material(WorldGenerator.NEON, false, false)]
	_house()
	_dash()
	_middle()
	_doors()
	_seats()
	_wear()
	_things()
	_print()
	_dials()
	_put(self)
	wheel = _facing(HUB, .45)
	_wheel()
	_put(wheel)
	speed = _hand(DIALS + Vector3(-.108, 0, 0), .04, .004)
	revs = _hand(DIALS + Vector3(.108, 0, 0), .04, .004)
	fuel = _hand(_on(DIALS, Vector2(-.027, .022)), .016, .0025)
	heat = _hand(_on(DIALS, Vector2(.027, .022)), .016, .0025)
	hours = _hand(EXTRA, .011, .003)
	minutes = _hand(EXTRA, .018, .002)
	oil = _hand(EXTRA + Vector3(.058, 0, 0), .016, .0025)
	volts = _hand(EXTRA + Vector3(-.058, 0, 0), .016, .0025)
	counter = _facing(DIALS + Vector3(-.108, 0, 0), LEAN)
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
	if frame % 2: return  # shortcut: the mirrors move at half the picture's rate; every frame if it shows on a real computer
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


func _at(col: String, tris: PackedVector3Array, t: Transform3D) -> void: _add(col, MeshKit.xf(tris, t))


func _mark(tris: PackedVector3Array, t: Transform3D, col := LIT) -> void: _add(col, MeshKit.xf(tris, t), PAINTED, false, marks)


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
		_add(TRIM, MeshKit.bar(Vector3(s * .16, .46, -.3), Vector3(s * .165, .56, -.27), .024))
		_add("#c43a22", MeshKit.cbox(.02, .008, .016, Vector3(s * .165, .563, -.27)))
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
	_add(CARPET, MeshKit.box(-.8, .8, .3, .32, -1.4, 1.0))
	_add(CARPET, MeshKit.box(-.74, .74, .6, .62, -2.05, -1.4))  # the boot's
	for x: float in [.38, -.4]:  # rubber mats with ribs
		_add(TRIM, MeshKit.box(x - .19, x + .19, .32, .326, .3, .78))
		for k in 7: _add(DARK, MeshKit.box(x - .17, x + .17, .326, .331, .34 + k * .06, .355 + k * .06))
	for p: Array in [[.24, .05, .07], [.34, .05, .055], [.45, .035, .11]]:  # clutch, brake, accelerator
		var tread := Transform3D(Basis(Vector3.RIGHT, .7), Vector3(p[0], .46, .74))
		_at(TRIM, MeshKit.cbox(p[1], p[2], .012), tread)
		for k in 3: _at(DARK, MeshKit.cbox(p[1] * .8, .006, .004, Vector3(0, (k - 1) * p[2] * .28, -.008)), tread)
		_add(CHROME, MeshKit.bar(Vector3(p[0], .47, .75), Vector3(p[0], .66, .84), .012))


func _dash() -> void:
	_add(DARK, _sweep([[1.02, .97], [.86, .955], [.71, .935], [.655, .918], [.63, .895], [.624, .872]], -.79, .79))  # its padded top, up to the windscreen
	_add(TRIM, _sweep([[.626, .874], [.636, .868]], -.79, .79))  # the joint under it
	_add(DASH, _sweep([[.636, .868], [.634, .8], [.65, .735], [.67, .7]], -.79, .79))
	_add(DARK, _sweep([[.67, .7], [.7, .6], [.76, .5], [.96, .36], [.99, .3]], -.79, .79))
	for k in 13: _add(TRIM, MeshKit.cbox(.075, .004, .016, Vector3(-.6 + k * .1, .961, .9)))  # where the warm air comes up against the glass
	for s: float in [-1.0, 1.0]:  # loudspeakers
		for k in 6: _add(TRIM, MeshKit.cbox(.1, .003, .006, Vector3(s * .68, .95 - k * .0016, .83 - k * .014)))
	# the glove box: its lid stands out a little, with a catch and a lock; a shelf over it
	_add(TRIM, MeshKit.cbox(.47, .115, .01, Vector3(-.47, .755, .648)))
	_at(DASH, MeshKit.cbox(.455, .1, .012), Transform3D(Basis(Vector3.RIGHT, .12), Vector3(-.47, .755, .641)))
	_add(TRIM, MeshKit.cbox(.09, .022, .012, Vector3(-.47, .782, .633)))
	_add(CHROME, _knob(Vector3(-.4, .782, .631), .007, .008))
	_add(STRIPE, _sweep([[.632, .824], [.629, .82], [.631, .816]], -.79, -.15))  # a thin line of colour along the dash
	# the hood over the dials
	_add(DARK, _sweep([[.78, .95], [.66, .982], [.6, .984], [.575, .977], [.575, .968], [.66, .97]], .185, .535))
	for x: float in [.185, .535]: _add(DARK, MeshKit.quads([Vector3(x, .977, .575), Vector3(x, .982, .66), Vector3(x, .945, .78), Vector3(x, .82, .645), Vector3(x, .83, .585)], [[0, 1, 2, 3], [0, 3, 4, 0]]))
	_add("#101114", _sweep([[.651, .975], [.61, .815]], .19, .53))
	_add(DARK, _sweep([[.61, .82], [.585, .825], [.585, .81], [.62, .805]], .185, .535))
	# the three small dials' own box, in the middle of the dash
	_at(DARK, MeshKit.prism([.1, -.05, .06, -.032], [.092, -.043, .02, .03]), Transform3D(Basis(Vector3.UP, PI), EXTRA + Vector3(0, 0, .052)))
	# air vents: one at each end, two in the middle; slats and a little wheel
	for x: float in [.09, -.05, .69, -.69]:
		_add(TRIM, MeshKit.cbox(.125, .056, .012, Vector3(x, .838, .632)))
		for k in 4: _at(DARK, MeshKit.cbox(.1, .003, .02), Transform3D(Basis(Vector3.RIGHT, .5), Vector3(x + .006, .82 + k * .0125, .626)))
		_add(DARK, MeshKit.cbox(.003, .046, .014, Vector3(x + .006, .838, .622)))
		_add(CHROME, MeshKit.cbox(.006, .022, .008, Vector3(x - .055, .838, .625)))
	for k in 3:  # switches by the driver's door: lamps, fog lamps, their level
		_add(TRIM, MeshKit.cbox(.028, .02, .012, Vector3(.62 - k * .034, .775, .636)))
		_mark(MeshKit.cbox(.01, .003, .001, Vector3(.62 - k * .034, .778, .629)), Transform3D(), "#8fd0a0" if k == 0 else "#77776f")
	_add(TRIM, _knob(Vector3(.665, .77, .632), .02, .02))


func _middle() -> void:  # radio, heater and the console between the seats
	var x := .02
	_add(DARK, _sweep([[.626, .806], [.605, .798], [.6, .6], [.52, .49], [.1, .455], [-.36, .45], [-.36, .3]], x - .125, x + .125))
	for s: float in [-.125, .125]: _add(DARK, MeshKit.quads([Vector3(x + s, .806, .7), Vector3(x + s, .798, .605), Vector3(x + s, .6, .6), Vector3(x + s, .49, .52), Vector3(x + s, .3, .52), Vector3(x + s, .3, .95), Vector3(x + s, .45, -.36), Vector3(x + s, .3, -.36)], [[0, 1, 2, 5], [2, 3, 4, 5], [3, 6, 7, 4]]))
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
	# the gear lever in its boot of folds, a frame round it, coins in a tray, the handbrake
	_add(TRIM, MeshKit.box(x - .075, x + .075, .465, .475, .2, .4))
	for k in 4: _at(DARK if k % 2 else TRIM, MeshKit.cylinder(.05 - k * .011, .058 - k * .011, .022, 8), Transform3D(Basis(), Vector3(x, .486 + k * .02, .3)))
	_add(CHROME, MeshKit.bar(Vector3(x, .55, .3), Vector3(x, .66, .28), .011))
	_at(TRIM, MeshKit.icosphere(), Transform3D(Basis.from_scale(Vector3(.023, .03, .025)), Vector3(x, .68, .275)))
	_at(CHROME, MeshKit.cylinder(.01, .012, .006, 10), Transform3D(Basis(), Vector3(x, .709, .275)))
	_add("#101114", MeshKit.box(x - .06, x + .06, .456, .462, .06, .17))
	for c: Array in [[-.02, .1, "#c79a4a"], [.012, .125, CHROME], [.03, .09, "#b8763a"]]: _at(c[2], MeshKit.cylinder(.012, .012, .004, 10), Transform3D(Basis(), Vector3(x + c[0], .465, c[1])))
	_add(TRIM, MeshKit.bar(Vector3(x - .035, .47, -.25), Vector3(x - .035, .53, .0), .03))
	_add(DARK, MeshKit.bar(Vector3(x - .035, .5, -.1), Vector3(x - .035, .535, .02), .036))
	_add(CHROME, MeshKit.bar(Vector3(x - .035, .535, .02), Vector3(x - .035, .538, .032), .014))


func _doors() -> void:
	for s: float in [-1.0, 1.0]:
		_add(DARK, _sweep([[.93, SILL], [-2.02, SILL]], s * .8, s * .745))  # the padded top of the doors, and its edge
		_add(DARK, MeshKit.quads([Vector3(s * .745, SILL, .93), Vector3(s * .745, SILL, -2.02), Vector3(s * .752, .885, -2.02), Vector3(s * .752, .885, .93)], [[0, 1, 2, 3]]))
		_add(DASH, _side(s, .768, .8, .3, .9, -2.02, .95))
		for z: float in [.62, -.52]:  # front and back door
			var back_ := z - (1.06 if z > 0.0 else .72)
			_add(CLOTH, _side(s, .757, .8, .69, .87, back_ + .05, z - .06))
			for k in 3: _add(STRIPE if k == 1 else INSERT, _side(s, .7555, .8, .775 + k * .012, .78 + k * .012, back_ + .05, z - .06))
			_add(TRIM, _side(s, .764, .8, .878, .884, back_ + .05, z - .06))
			_add(DARK, _side(s, .69, .8, .655, .685, back_ + .12, z - .22))  # the armrest, rounded under, with a grip
			_add(DARK, _side(s, .715, .8, .62, .655, back_ + .14, z - .26))
			_add(TRIM, _side(s, .7, .745, .684, .688, z - .42, z - .28))
			_add(TRIM, _side(s, .752, .8, .8, .85, z - .24, z - .1))  # the catch in its cup
			_add(CHROME, MeshKit.bar(Vector3(s * .748, .826, z - .22), Vector3(s * .748, .826, z - .125), .012, .02))
			var pin := Vector3(s * .762, SILL + .012, back_ + .1)
			_at(TRIM, MeshKit.cylinder(.006, .007, .03, 8), Transform3D(Basis(), pin))
			var hub := Vector3(s * .755, .57, z - .32)  # the window's handle
			_add(TRIM, MeshKit.xcyl(.024, .03, hub, 12))
			_add(CHROME, MeshKit.bar(hub + Vector3(-s * .014, 0, 0), hub + Vector3(-s * .02, .055, -.075), .014))
			_add(TRIM, MeshKit.xcyl(.013, .035, hub + Vector3(-s * .032, .055, -.075), 10))
			_add(TRIM, _side(s, .752, .8, .36, .47, z - .5, z - .08))  # a pocket, and the loudspeaker over it
			_add(DARK, _side(s, .742, .755, .36, .46, z - .5, z - .08))
			_add(TRIM, MeshKit.xcyl(.062, .012, Vector3(s * .764, .55, z - .14), 16))
			for k in 5: _add(DARK, _side(s, .756, .76, .512 + k * .018, .518 + k * .018, z - .185, z - .095))


func _seats() -> void:
	for x: float in [.38, -.38]:
		_at(CLOTH, MeshKit.prism([.25, -.35, .22, .4], [.235, -.35, .2, .53]), Transform3D(Basis(), Vector3(x, 0, 0)))
		_add(INSERT, MeshKit.box(x - .15, x + .15, .53, .545, -.3, .19))
		for k in 4: _add(STRIPE, MeshKit.box(x - .135 + k * .08, x - .125 + k * .08, .545, .547, -.3, .188))
		for s: float in [-1.0, 1.0]: _at(CLOTH, MeshKit.prism([.045, -.3, .2, 0], [.025, -.29, .16, .05]), Transform3D(Basis(), Vector3(x + s * .195, .525, 0)))
		var back_ := Transform3D(Basis(Vector3.RIGHT, -.3), Vector3(x, .5, -.36))
		_at(CLOTH, MeshKit.prism([.235, -.07, .045, 0], [.19, -.05, .035, .56]), back_)
		_at(INSERT, MeshKit.prism([.15, 0, .058, .06], [.13, 0, .048, .5]), back_)
		for k in 4: _at(STRIPE, MeshKit.prism([.005, 0, .06, .06], [.005, 0, .05, .5]), back_ * Transform3D(Basis(), Vector3(-.12 + k * .08, 0, 0)))
		for s: float in [-1.0, 1.0]:  # what holds one in the bends, and the headrest's stays
			_at(CLOTH, MeshKit.prism([.035, -.04, .1, .06], [.025, -.03, .07, .47]), back_ * Transform3D(Basis(), Vector3(s * .185, 0, 0)))
			_at(CHROME, MeshKit.cbox(.01, .08, .01, Vector3(s * .05, .585, -.005)), back_)
		_at(CLOTH, MeshKit.prism([.115, -.045, .025, .61], [.1, -.03, .02, .73]), back_)
		_at(TRIM, MeshKit.box(-.17, .17, .1, .38, -.078, -.066), back_)  # a net for maps on its back
	_at(CLOTH, MeshKit.prism([.72, -1.35, -.85, .4], [.7, -1.35, -.88, .52]), Transform3D())
	var bench := Transform3D(Basis(Vector3.RIGHT, -.3), Vector3(0, .5, -1.32))
	_at(CLOTH, MeshKit.prism([.72, -.07, .06, 0], [.66, -.05, .04, .5]), bench)
	for x: float in [-.38, .38]:
		_at(INSERT, MeshKit.prism([.2, 0, .072, .05], [.18, 0, .053, .46]), bench * Transform3D(Basis(), Vector3(x, 0, 0)))
		_add(INSERT, MeshKit.box(x - .2, x + .2, .52, .532, -1.3, -.9))
		_at(CLOTH, MeshKit.prism([.11, -.04, .03, .5], [.1, -.03, .02, .6]), bench * Transform3D(Basis(), Vector3(x, 0, 0)))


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
		_stain("#616063" if k % 3 else "#565559", pos, .009, rng.randf_range(.01, .04), rng)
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


func _things() -> void:  # what one has with one on a day out with the camera
	var bag := Transform3D(Basis(Vector3.UP, .25), Vector3(-.39, .55, -.08))
	_at(LEATHER, MeshKit.prism([.13, -.075, .075, 0], [.125, -.07, .07, .15]), bag)
	_at("#664632", MeshKit.prism([.134, -.079, .079, .1], [.128, -.073, .073, .162]), bag)
	for x: float in [-.07, .07]:
		_at("#5c3620", MeshKit.box(x - .011, x + .011, .04, .165, .072, .083), bag)
		_at("#c9a24e", MeshKit.box(x - .014, x + .014, .068, .088, .08, .087), bag)
	for e: Array in [[Vector3(-.128, .13, 0), Vector3(-.1, .2, -.09)], [Vector3(-.1, .2, -.09), Vector3(.06, .19, -.13)], [Vector3(.06, .19, -.13), Vector3(.128, .13, 0)]]: _at("#5c3620", MeshKit.bar(e[0], e[1], .02, .005), bag)
	# the place's map, folded, on the dash in front of the empty seat
	var paper := Transform3D(Basis(Vector3.UP, -.2) * Basis(Vector3.RIGHT, .13), Vector3(-.42, .955, .765))
	_at("#e9e4d2", MeshKit.box(-.075, .075, 0, .008, -.06, .06), paper)
	_at("#c9d8b0", MeshKit.box(-.07, .015, .008, .0085, -.05, .02), paper)
	_at("#e2c878", MeshKit.box(-.03, .068, .0082, .0088, .015, .05), paper)
	_at("#6b9ec4", MeshKit.box(.028, .036, .0084, .009, -.055, .055), paper)
	_at("#b8503a", MeshKit.box(-.07, .068, .0086, .0092, -.004, .001), paper)
	for x: float in [-.025, .025]: _at("#c8c2ae", MeshKit.box(x - .001, x + .001, .0088, .0095, -.06, .06), paper)
	# a blanket on the back seat
	for k in 5: _add(["#8a2f2a", "#d8cfb8", "#8a2f2a", "#33435a", "#8a2f2a"][k], MeshKit.box(.2, .52, .53, .6, -1.24 + k * .055, -1.186 + k * .055))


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


# A print taped beside the glove box: last light on the lake, in millimetres.
func _print() -> void:
	var t := Transform3D(_face(.05) * Basis(Vector3.BACK, -.08) * .001, Vector3(-.25, .824, .622))
	_at("#fff3d4", MeshKit.cbox(138, 91, 1), t)
	_at("#ffab69", MeshKit.box(-63, 63, -32, 40, .5, 1), t)
	_at("#fff5ac", Signs.ribbon([Vector2(26, 19)], 9, 1.2), t)
	_at("#647892", Signs._fan([Vector2(-63, 0), Vector2(-63, 16), Vector2(-36, 31), Vector2(9, 0)], 1.4), t)
	_at("#f6dbbf", Signs._fan([Vector2(-51, 23), Vector2(-36, 31), Vector2(-21, 21), Vector2(-34, 25)], 1.6), t)
	_at("#35445d", Signs._fan([Vector2(-63, 0), Vector2(63, 14), Vector2(63, 0)], 1.8), t)
	_at("#6998aa", MeshKit.box(-63, 63, -32, 0, 1, 2), t)
	for k in 3: _at("#ffd48e", MeshKit.cbox(23 - 5 * k, 3, .4, Vector3(26, -4 - 7 * k, 2.2)), t)
	_at("#25364a", Signs._fan([Vector2(-63, -7), Vector2(8, -32), Vector2(-63, -32)], 2.7), t)
	for p: Vector2 in [Vector2(-50, 20), Vector2(-37, 7), Vector2(-22, -4)]:
		_at("#25364a", Signs._fan([Vector2(p.x - 8, -25), p, Vector2(p.x + 8, -25)], 3), t)
	_at("#d6be8a", MeshKit.cbox(42, 13, 1, Vector3(3, 45, 1)), t)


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
	rear.size = Vector2i(720, 240)
	rear.transparent_bg = true
	rear.positional_shadow_atlas_size = 0
	rear.render_target_update_mode = SubViewport.UPDATE_DISABLED
	back = Camera3D.new()
	back.fov = 38.0
	back.near = .1
	back.far = 260.0
	back.cull_mask = 0xfffff & ~6  # neither picture's own pass (main.gd, discoveries.gd)
	back.environment = Environment.new()
	back.environment.fog_enabled = true  # the picture's haze is in post.gdshader, which this one does not have
	back.environment.fog_mode = Environment.FOG_MODE_DEPTH
	back.environment.fog_depth_begin = 30.0
	back.environment.fog_depth_end = 250.0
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


func _wheel() -> void:  # in the wheel's own plane: x right, y up, z towards the driver
	const N := 32
	const M := 7
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * i / N
		var b := TAU * j / M
		return Vector3(cos(a), sin(a), 0) * (RIM + .0135 * cos(b)) + Vector3(0, 0, .0135 * sin(b))
	# The dark finish wears thin on the raised grip under the palms, most on the left.
	var leather := func(i: int, j: int) -> Color:
		var palm := maxf(0.0, maxf(.74 - absf(i - 2.6) * .32, 1.0 - absf(i - 13.1) * .34))
		return Color(TRIM).lerp(Color("#68554a"), palm * maxf(0.0, sin(TAU * j / M)))
	for i in N:
		for j in M:
			for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.ZERO, Vector2i.ONE, Vector2i.DOWN]:
				var u := i + corner.x
				var v := j + corner.y
				solid[0].append(at.call(u, v))
				solid[1].append(leather.call(u, v))
	for a: float in [.12, PI - .12, -PI / 2 - .35, -PI / 2 + .35]:
		_add(TRIM, MeshKit.bar(Vector3(0, -.01, -.015), Vector3(cos(a), sin(a), 0) * RIM + Vector3(0, 0, -.004), .03, .014), 1.0, false)
	_add(TRIM, MeshKit.prism([.085, -.03, .004, -.062], [.1, -.03, .004, .05]), 1.0, false)
	_add(DARK, MeshKit.prism([.075, -.03, .014, -.052], [.088, -.03, .014, .04]), 1.0, false)
	_add(TRIM, MeshKit.cbox(.11, .002, .002, Vector3(0, -.012, .015)), 1.0, false)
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
		_mark(MeshKit.cbox(.0026 if i % every == 0 else .0016, r * long, .001, Vector3(0, r * (1.0 - long / 2.0), .0015)), t * Transform3D(spin.call(w), Vector3.ZERO), "#ff4a30" if w >= red.x and w <= red.y else LIT)
	for w: Array in words:
		var p: Vector3 = spin.call(w[1]) * Vector3(0, r * .62, 0)
		_mark(Signs.text(w[0], p.y - 4.0 * px, px, .55, .0015, .3, 0.0, Vector2(p.x, 0)), t)


func _dials() -> void:
	var none := Vector2(2, 2)
	_gauge(DIALS + Vector3(-.108, 0, 0), DIAL, SWEEP, 18, 5, none, [["50", 50 / TOP_KMH], ["100", 100 / TOP_KMH], ["150", 150 / TOP_KMH]], .0019)
	_gauge(DIALS + Vector3(.108, 0, 0), DIAL, SWEEP, 14, 2, Vector2(5900 / TOP_RPM, 1), [["1", 1 / 7.0], ["3", 3 / 7.0], ["5", 5 / 7.0]], .0022)
	_gauge(_on(DIALS, Vector2(-.027, .022)), SMALL, ARC, 4, 2, Vector2(0, .1))  # petrol
	_gauge(_on(DIALS, Vector2(.027, .022)), SMALL, ARC, 4, 2, Vector2(.9, 1))  # the engine's heat
	_gauge(EXTRA, SMALL, TAU, 12, 3, none)  # the clock
	_gauge(EXTRA + Vector3(.058, 0, 0), SMALL, ARC, 4, 2, Vector2(0, .1))  # oil
	_gauge(EXTRA + Vector3(-.058, 0, 0), SMALL, ARC, 4, 2, Vector2(0, .1))  # volts
	var plane := Transform3D(_face(LEAN), DIALS)
	for line: Array in [[-.031, .006, -.031, .014, -.026, .014, -.026, .006, -.032, .006], [-.026, .012, -.0235, .011, -.0235, .007], [.027, .009, .027, .016], [.027, .0075]]:  # a petrol pump and a thermometer
		var p := PackedVector2Array()
		for i in range(0, line.size(), 2): p.append(Vector2(line[i], line[i + 1]))
		_mark(Signs.ribbon(p, .0007 if line.size() > 2 else .002, .0015), plane)
	for k: String in LAMPS: _at("#4a4d55", _lamp(k), plane)  # unlit
	for s: float in [-1.0, 1.0]:  # the stalks: indicators and lamps to the left, wipers to the right
		var root := HUB + Vector3(s * .04, -.02, .1)
		var tip := HUB + Vector3(s * .165, .01, .075)
		_add(TRIM, MeshKit.bar(root, tip, .011, .014))
		_add(DARK, MeshKit.bar(tip, tip + (tip - root).normalized() * .03, .016, .018))
	_add(DARK, MeshKit.bar(HUB + Vector3(0, -.06, .07), HUB + Vector3(0, -.07, .24), .085, .05))  # the column's cover
	_add(CHROME, MeshKit.cbox(.006, .026, .022, HUB + Vector3(-.062, -.055, .115)))  # the key, and a tag on it
	_add("#2f6fae", MeshKit.cbox(.003, .045, .022, HUB + Vector3(-.066, -.1, .108)))


func _hand(at: Vector3, length: float, w: float) -> Node3D:
	var n := _facing(at, LEAN)
	_add(LIT, MeshKit.box(-w / 2, w / 2, -length * .2, length, .003, .004), PAINTED, false, marks)
	_at(TRIM, MeshKit.xf(MeshKit.cylinder(w * 1.4, w * 1.4, .003, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, .005))), Transform3D())
	_put(n)
	return n
