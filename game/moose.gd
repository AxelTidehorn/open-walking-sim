# A moose at the edge of the wood in the morning mist (build 46, Experiment): stand still for a while near a field on a misty morning and one
# may walk out of the trees. Come closer or run, and it looks up, turns and goes back in. At most once a day, on one day in three, and
# nothing tells you (D-029). Its mesh is built here; it is meant to be seen at 30 m and more.
extends RefCounted

const Wildlife := preload("res://world/town/wildlife.gd")
const STILL := 40.0  # s you have to stand
const SHY := 28.0  # m, nearer than this it leaves
const COAT := "4a392d"
const PALE := "a3978a"
const DARK := "33271f"
const ANTLER := "c8b48c"
enum { AWAY, COMING, THERE, LEAVING }

var world: WorldView
var node := Node3D.new()
var parts := {}
var state := AWAY
var last_day := -1  # the day it was last out
var still := 0.0
var inside := Vector2.ZERO  # where it comes from, among the trees
var out := Vector2.ZERO  # where it stands
var at := Vector2.ZERO
var stride := 0.0  # radians of its step
var head := Vector2.ZERO  # pitch, yaw
var t := 0.0
var rng := RandomNumberGenerator.new()


func _init(view: WorldView) -> void:
	world = view
	rng.randomize()
	node.visible = false
	view.root.add_child(node)
	var m := _build()
	var mat := world.material(WorldGenerator.SOLID, false, false)
	for key: String in m.parts:
		var mi := MeshInstance3D.new()
		mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, m.parts[key].v, m.parts[key].c)
		mi.material_override = mat
		parts[key] = mi
		var on := "leg" + key.right(1) if key.begins_with("shin") else "head" if key == "antlers" else ""
		mi.position = m.parts[key].pivot - (m.parts[on].pivot if on else Vector3.ZERO)
		(parts[on] if on else node).add_child(mi)


static func _build() -> Wildlife:
	var a := Wildlife.new()
	a.loft([[-1.12, 1.32, 1.5, .1], [-1.0, 1.14, 1.65, .26], [-.6, 1.03, 1.72, .33], [-.1, .97, 1.8, .36],
		[.32, .93, 2.04, .34], [.62, .98, 2.03, .29], [.9, 1.18, 1.86, .2]], [COAT, DARK], ["11000000", "10000000", "10000000", "10000000", "11000000", "11000000"])
	a.oval(COAT, Vector3(0, 1.48, -1.13), Vector3(.035, .09, .04))
	for i in 4:
		var x := .17 if i % 2 == 0 else -.17
		var z := .5 if i < 2 else -.8
		a.part("leg%d" % i, Vector3(x, 1.2, z))
		if i < 2: a.loft([[.6, .43, .53, .045], [.9, .39, .58, .075], [1.3, .33, .68, .12]], [COAT, PALE], ["11111111", "00000000"], true, x)
		else: a.loft([[.64, -1.02, -.9, .045], [.92, -1.02, -.7, .095], [1.4, -1.06, -.48, .15]], [COAT, PALE], ["11111111", "00000000"], true, x)
		var k := .48 if i < 2 else -.96
		a.part("shin%d" % i, Vector3(x, .62, k))
		a.loft([[0, k - .06, k + .1, .055], [.07, k - .05, k + .07, .048], [.13, k - .035, k + .035, .032], [.56, k - .04, k + .04, .036], [.67, k - .055, k + .055, .048]], [PALE, DARK], ["11111111"], true, x)
	a.part("head", Vector3(0, 1.62, .8))
	a.loft([[.68, 1.2, 1.93, .22], [.98, 1.42, 1.95, .165], [1.22, 1.56, 2.0, .13], [1.42, 1.5, 1.99, .13], [1.7, 1.37, 1.82, .1], [1.94, 1.2, 1.67, .1], [2.12, 1.1, 1.52, .118], [2.22, 1.17, 1.36, .08]],
		[COAT, DARK, "6b5a4b"], ["10000000", "10000000", "00000000", "00000000", "00000000", "22200000", "22222222"])
	a.oval(COAT, Vector3(0, 1.42, 1.32), Vector3(.035, .2, .06))  # the bell under its throat
	a.ears(.085, 1.95, 1.24, .12, .2, .06, COAT, "8a7866", DARK, .05)
	a.part("antlers", Vector3(0, 1.98, 1.3))
	for s in [-1, 1]:
		a.bar(ANTLER, Vector3(.07 * s, 1.97, 1.3), Vector3(.32 * s, 2.04, 1.26), .045)
		var rim := [Vector2(.28, 1.99), Vector2(.45, 1.98), Vector2(.64, 2.08), Vector2(.78, 2.28), Vector2(.65, 2.22), Vector2(.66, 2.43), Vector2(.55, 2.27), Vector2(.5, 2.46), Vector2(.43, 2.26), Vector2(.35, 2.36), Vector2(.3, 2.12)]
		for j in rim.size():  # the palm, both sides
			var p := Vector3(.47 * s, 2.12, 1.08)
			var e: Vector2 = rim[j]
			var f: Vector2 = rim[(j + 1) % rim.size()]
			var q := Vector3(e.x * s, e.y, 1.26 - .5 * (e.x - .28) - .5 * (e.y - 2.0))  # leaning back, so it shows from the side too
			var r := Vector3(f.x * s, f.y, 1.26 - .5 * (f.x - .28) - .5 * (f.y - 2.0))
			a.add(ANTLER, [p, q, r, p + Vector3.BACK * .02, r + Vector3.BACK * .02, q + Vector3.BACK * .02])
	return a


# misty 0..1: Atmosphere.dawn_mist(); speed: the walker's, m/s
func tick(dt: float, eye: Vector3, yaw: float, day: int, misty: float, speed: float) -> void:
	if dt <= 0.0: return
	t += dt
	still = still + dt if speed < .15 else 0.0
	if state == AWAY:
		if misty > .75 and still > STILL and day != last_day and WorldGenerator._hash(day, 1.5, 760) < .33 and _find(eye, yaw):
			last_day = day
			_go(COMING)
			at = inside
			node.visible = true
			parts.antlers.visible = day >= 180 and day <= 350 and WorldGenerator._hash(day, 1.5, 761) < .5  # a bull, some days, while they carry them
		else: return
	var me := Vector2(eye.x, eye.z)
	var gap := me.distance_to(at)
	if state != LEAVING and (gap < SHY or (speed > 2.6 and gap < 80.0) or misty < .15 or (state == THERE and t > 100.0)): _go(LEAVING)
	var goal := out if state == COMING else inside
	var facing := Vector2(sin(node.rotation.y), cos(node.rotation.y))
	var pace := 0.0
	if state == COMING or (state == LEAVING and t > (1.2 if gap < 80.0 else 0.0)):  # it looks at you a moment before it goes
		var way := (goal - at).normalized()
		if t < .1 and state == COMING: node.rotation.y = atan2(way.x, way.y)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(way.x, way.y), 1.0 - exp(-dt * 1.6))
		pace = (1.0 if state == COMING else 2.6) * clampf(facing.dot(way) + .25, .2, 1.0)
		at += facing.lerp(way, .5) * pace * dt
		if at.distance_to(goal) < .6:
			if state == COMING: _go(THERE)
			else:
				state = AWAY
				node.visible = false
	stride += pace * dt * 2.6
	_pose(dt, pace, me)


func _go(s: int) -> void:
	state = s
	t = 0.0


func _pose(dt: float, pace: float, me: Vector2) -> void:
	var fwd := Vector2(sin(node.rotation.y), cos(node.rotation.y)) * .7
	var y0 := world.height(at.x - fwd.x, at.y - fwd.y)
	var y1 := world.height(at.x + fwd.x, at.y + fwd.y)
	node.position = Vector3(at.x, (y0 + y1) / 2 - .02, at.y)
	node.rotation.x = -atan2(y1 - y0, 1.4)
	var k := minf(pace, 1.0)
	for i in 4:
		var ph: float = stride + [0.0, PI, PI * 1.5, PI * .5][i]
		parts["leg%d" % i].rotation.x = .36 * k * sin(ph)
		parts["shin%d" % i].rotation.x = (.75 if i < 2 else -.45) * k * maxf(-cos(ph), 0.0)
	var to := me - at
	var look := clampf(angle_difference(node.rotation.y, atan2(to.x, to.y)), -1.1, 1.1)
	var want := Vector2(.05 * sin(stride), 0.0)
	if state == THERE and sin(t * .22) > -.3: want = Vector2(.62 + .05 * sin(t * 2.1), .12 * sin(t * .5))  # browsing
	elif pace < .1: want = Vector2(-.1, look)
	head = head.lerp(want, 1.0 - exp(-dt * 2.2))
	parts.head.rotation = Vector3(head.x, head.y, 0)


func _find(eye: Vector3, yaw: float) -> bool:  # an open spot in view 38-55 m off with trees behind it; three tries a frame until there is one
	var me := Vector2(eye.x, eye.z)
	for i in 3:
		var a := yaw + rng.randf_range(-.6, .6)
		var dir := Vector2(-sin(a), -cos(a))
		var p := me + dir * rng.randf_range(38.0, 55.0)
		if _wood(p) or not _open(p): continue
		for j in 4:
			var q := p + dir.rotated(rng.randf_range(-1.2, 1.2)) * 24.0
			if not (_wood(q) and _wood(q.lerp(p, .3)) and _wood(q.lerp(p, .5))): continue
			if not range(1, 12).all(func(n: int) -> bool: return _open(p.lerp(q, n / 12.0))): continue
			var y := world.height(p.x, p.y) + 1.4
			var seen := range(1, int(me.distance_to(p) / 3.0)).all(func(n: int) -> bool:
				var f := n * 3.0 / me.distance_to(p)
				var s := me.lerp(p, f)
				return not _wood(s) and not world.blocked(s.x, s.y) and world.height(s.x, s.y) + .3 < lerpf(eye.y, y, f))
			if not seen: continue
			out = p
			inside = q
			return true
	return false


func _wood(p: Vector2) -> bool:
	var tile: Dictionary = world._at(p.x, p.y)
	return WorldGenerator.CONIFER.has(tile.gen.cover_at(p.x - tile.o.x, p.y - tile.o.y))


func _open(p: Vector2) -> bool:  # room for it to walk: no house, fence, tree or road, and dry
	return not world.blocked(p.x, p.y) and world.ground_kind(p.x, p.y) == "grass" and (world.near_water(p).is_empty() or world.near_water(p)[0] > 1.0)
