# Three evenings of the Swedish year (build 49, Experiment): fireworks on New Year's Eve, a bonfire at Walpurgis (30 April) and a maypole from
# Midsummer Eve. They come with the date and nothing announces them. The fire and the pole stand on the same open grass near the town (meadow).
# What you walk into here (and the town's Christmas spruce) is there only while the thing is.
extends RefCounted

const Shape := preload("res://world/town/shape.gd")
const BURSTS := 14  # fireworks in the air at once
const SPARKS := 90
const RISE := 1.2
const SOUND := 340.0  # m/s
const PILE := [113, 120]  # days the bonfire is stacked; lit the last evening
const FIRE_FROM := 20.0
const FIRE_TO := 25.5  # past midnight
const POLE := [172, 186]
const INKS := ["ff4a3a", "4fd06a", "5a8cff", "ffd65a", "ff7ad0", "b98cff", "ffffff", "ffa040"]

var world: WorldView
var meadow: Variant = null  # Vector2
var pile := Node3D.new()
var ash := Node3D.new()
var pole := Node3D.new()
var fire: MultiMeshInstance3D
var bursts := []  # {node, mat, age, life, far, heard}
var next := 0.0
var held := -9.0  # how long the shutter has been open, -9 shut
var bangs := []  # [s until it is heard, 0..1 how near]
var solid := {}  # name -> the obstacle, while it stands
var rng := RandomNumberGenerator.new()


func _init(view: WorldView) -> void:
	world = view
	rng.randomize()
	meadow = _meadow(view.gen)
	for n: Node3D in [pile, ash, pole]:
		n.visible = false
		view.root.add_child(n)
		if meadow != null: n.position = Vector3(meadow.x, view.height(meadow.x, meadow.y), meadow.y)
	_show(_pile(), pile)
	var a := Shape.new()
	a.drum("1e1b1a", Vector3(0, .02, 0), 2.7, .08, 2.4)
	for i in 14: a.bar("2a2523", Vector3(sin(i * 2.4), .08, cos(i * 2.4)) * Vector3(i * .16, 1, i * .16), Vector3(sin(i * 2.4 + 1.0), .1, cos(i * 2.4 + 1.0)) * Vector3(i * .16, 1, i * .16), .09)
	_show(a, ash)
	_show(_pole(), pole)
	fire = _cloud(load("res://shaders/bonfire.gdshader"), _quad(), 560, func(i: int) -> Color: return Color(_u(i, 1), _u(i, 2), 0.0 if i < 150 else 1.0 if i < 390 else 2.0 if i < 430 else 3.0 if i < 490 else 4.0, _u(i, 3)))
	fire.position = pile.position
	fire.visible = false
	var strip := _strip()
	for b in BURSTS:
		var node := _cloud(load("res://shaders/firework.gdshader"), strip, SPARKS, func(i: int) -> Color:
			var y := 1.0 - 2.0 * (i + .5) / SPARKS  # spread evenly over a ball
			var r := sqrt(1.0 - y * y)
			return Color(cos(i * 2.39996) * r, y, sin(i * 2.39996) * r, _u(i, 4)))
		node.visible = false
		bursts.append({node = node, mat = node.material_override, age = INF, life = 0.0, far = 0.0, heard = true, held = -9.0})


static func _u(i: int, k: int) -> float: return WorldGenerator._hash(i, k, 830)


static func fireworks(day: int, hour: float) -> float:  # rockets a second over the town: a few all evening, most at midnight
	if day == 365: return smoothstep(16.5, 18.0, hour) * .035 + smoothstep(23.6, 23.97, hour) * .5
	if day == 1: return 2.6 * (1.0 - smoothstep(.12, .5, hour)) + .12 * (1.0 - smoothstep(.8, 2.0, hour))
	return 0.0


static func burning(day: int, hour: float) -> float:  # 0..1, the bonfire
	var h := hour if day == PILE[1] else hour + 24.0 if day == PILE[1] + 1 else 0.0
	return smoothstep(FIRE_FROM, FIRE_FROM + .4, h) * (1.0 - smoothstep(23.0, FIRE_TO, h))


# shutter: a picture is being taken; returns the bangs heard this frame, [0..1 how near]
func tick(dt: float, eye: Vector3, day: int, hour: float, shutter: bool, wind: Vector2) -> Array:
	var burn := burning(day, hour) if meadow != null else 0.0
	pile.visible = meadow != null and day >= PILE[0] and day <= PILE[1] and hour + 24.0 * (day - PILE[1]) < 23.0
	ash.visible = meadow != null and not pile.visible and day >= PILE[1] and day < PILE[1] + 25
	pole.visible = meadow != null and day >= POLE[0] and day <= POLE[1]
	fire.visible = burn > .02
	fire.material_override.set_shader_parameter("burn", burn)
	fire.material_override.set_shader_parameter("wind", wind)
	world.fire = Vector4(fire.position.x, fire.position.y + 1.8, fire.position.z, 12.0 + .9 * burn) if fire.visible else Vector4(0, -1000, 0, 0)
	world.post.set_shader_parameter("fire", Vector4(fire.position.x, fire.position.y, fire.position.z, burn if fire.visible else 0.0))
	if meadow != null:
		_stand("pile", meadow, 2.3, pile.visible or fire.visible)
		_stand("pole", meadow, .25, pole.visible)
	if world.gen.town_tree != null: _stand("spruce", world.gen.town_tree, .9, Atmosphere.yule(day, hour, true).x > YuleTown.TOWN)
	if dt <= 0.0: return []
	held = maxf(held, 0.0) + dt if shutter else -9.0
	var rate := fireworks(day, hour)
	next -= dt * rate
	if rate > 0.0 and next <= 0.0:
		next = -log(1.0 - rng.randf() * .98)  # as they come, some close on each other
		launch(eye)
	for b in bursts:
		if b.age == INF: continue
		b.age += dt
		b.held = -9.0 if not shutter else b.age - dt if b.held < -8.0 else b.held
		b.mat.set_shader_parameter("age", b.age)
		b.mat.set_shader_parameter("held", b.held)
		if not b.heard and b.age >= b.far / SOUND: b.heard = true; bangs.append(clampf(1.0 - b.far / 500.0, 0.0, 1.0))
		if b.age > b.life and b.heard and not shutter:
			b.age = INF
			b.node.visible = false
	var out := bangs
	bangs = []
	return out


func launch(eye: Vector3, from: Variant = null) -> void:  # from a street some way off
	var b: Dictionary = bursts.reduce(func(p: Dictionary, q: Dictionary) -> Dictionary: return q if q.age > p.age else p)
	var at: Variant = from
	for i in 30:
		if at != null or world.heads.is_empty(): break
		var q: Vector3 = world.heads[rng.randi() % world.heads.size()]
		var d := Vector2(q.x - eye.x, q.z - eye.z).length()
		if d > 90.0 and d < 420.0: at = q
	if at == null: return
	var kind := rng.randf()
	var high := rng.randf_range(65.0, 115.0)
	var willow := kind > .8
	b.life = rng.randf_range(1.6, 2.2) * (1.7 if willow else 1.0)
	b.age = -RISE
	b.held = -9.0
	b.heard = false
	b.node.position = Vector3(at.x, world.height(at.x, at.z) + high, at.z)
	b.node.visible = true
	b.far = b.node.position.distance_to(eye)
	var ink := Color(INKS[rng.randi() % INKS.size()])
	var look := {age = b.age, held = -9.0, rise = RISE, high = high, power = rng.randf_range(24.0, 44.0), life = b.life, tail = 1.3 if willow else .3, ring = float(kind < .15),
		ink = Color("ffc860") if willow else ink, ink2 = Color("ffb040") if willow else ink if rng.randf() < .5 else Color(INKS[rng.randi() % INKS.size()])}
	for key in look: b.mat.set_shader_parameter(key, look[key] if not look[key] is Color else Vector3(look[key].r, look[key].g, look[key].b))


func _stand(key: String, at: Vector2, r: float, on: bool) -> void:  # what one walks into comes and goes with it
	if on == solid.has(key): return
	if on:
		solid[key] = {x = at.x, z = at.y, r = 0.0, hl = r, hw = r}
		world.block(solid[key])
	else:
		world.unblock(solid[key])
		solid.erase(key)


static func _meadow(g: WorldGenerator) -> Variant:  # level open grass near the thick of the town, away from houses, trees, roads and crops
	var shops := YuleTown.shops(g)
	var heart: Vector2 = YuleTown.heart(shops) if shops.size() else Vector2.ZERO
	var things := {}  # 16 m cells with a fence, a trunk or a post in them
	for w in g.out.walls: for c in g._cells(Rect2(w[0], Vector2.ZERO).expand(w[1])): things.get_or_add(c, []).append(w)
	var yards: Array = g.industrial.map(func(a: Array) -> PackedVector2Array: return a[0]) + g.park_polys + g.graveyards
	for r in range(60, 1000, 12):
		var n := int(TAU * r / 14.0)
		for i in n:
			var q := heart + Vector2.from_angle(TAU * i / n) * r
			if q.abs()[q.abs().max_axis_index()] > 900.0 or not _open(g, q) or yards.any(func(poly: PackedVector2Array) -> bool: return WorldGenerator.in_poly(q, poly)) or g._house_dist(q, 25.0) < 25.0 or YuleTown._crown(g, q, 6.0): continue
			if _rail(g, q) < 45.0 or g._cells(Rect2(q, Vector2.ZERO).grow(11.0)).any(func(c: Vector2i) -> bool: return things.get(c, []).any(func(w: Array) -> bool: return WorldGenerator.seg_dist(q, w[0], w[1]) < 11.0)): continue
			var lo := INF
			var hi := -INF
			var ok := true
			for j in 8:
				var p := q + Vector2.from_angle(TAU * j / 8) * 10.0
				if not _open(g, p): ok = false; break
				lo = minf(lo, g.height(p.x, p.y))
				hi = maxf(hi, g.height(p.x, p.y))
			if ok and hi - lo < 1.5: return q
	return null


static func _rail(g: WorldGenerator, q: Vector2) -> float:
	var best := INF
	for r in g.terrain.rails: for i in r.p.size() - 1: best = minf(best, WorldGenerator.seg_dist(q, r.p[i], r.p[i + 1]))
	return best


static func _open(g: WorldGenerator, q: Vector2) -> bool:
	var c := g.cover_at(q.x, q.y)
	return c != 3 and c < 100 and g.ground_kind(q.x, q.y) == "grass" and not g.in_street(q, 1.5) and not g._wet(q.x, q.y)


static func _pile() -> Shape:
	var s := Shape.new()
	for i in 130:
		var a := _u(i, 5) * TAU
		var y := pow(_u(i, 6), 1.3) * 2.4
		var r := 2.3 * (1.0 - y / 3.1)
		var foot := Vector3(cos(a) * r, y * .75, sin(a) * r)
		var lean := a + PI + (_u(i, 7) - .5) * 1.6
		s.bar(["5a4634", "4a3a2c", "6e5a44", "3f342a", "7a6a55"][i % 5], foot, foot + Vector3(cos(lean) * 1.7, .5 + _u(i, 8) * 1.0, sin(lean) * 1.7), .05 + .06 * _u(i, 9))
	for i in 160:  # twigs that stick out
		var a := _u(i, 12) * TAU
		var y := _u(i, 13) * 2.2
		var r := 2.0 * (1.0 - y / 3.0)
		s.bar(["4a3a2c", "33291f", "5e4a38"][i % 3], Vector3(cos(a) * r * .5, y, sin(a) * r * .5), Vector3(cos(a + .5) * (r + .5), y + .1 + .7 * _u(i, 14), sin(a + .5) * (r + .5)), .022)
	return s


static func _pole() -> Shape:  # majstång: a cross clad in leaves, with a wreath from each arm
	var s := Shape.new()
	var green := ["3f6a2c", "4d7a34", "355c28", "5a8a3c"]
	s.drum("6a5238", Vector3(0, 4.3, 0), .07, 8.6)
	for i in 74: s.oval(green[i % 4], Vector3(cos(i * 2.4) * .08, .5 + i * .108, sin(i * 2.4) * .08), Vector3(.15, .13, .15) * (.8 + .5 * _u(i, 10)), 0.0, true)
	for i in 30: s.oval(green[i % 4], Vector3(-1.6 + i * .11, 6.7 + sin(i * 2.4) * .06, cos(i * 2.4) * .06), Vector3(.13, .13, .13) * (.8 + .5 * _u(i, 11)), 0.0, true)
	for x: float in [-1.45, 1.45]:
		s.bar("6a5238", Vector3(x, 6.65, 0), Vector3(x, 6.2, 0), .03)
		for i in 26:
			var a := TAU * i / 26.0
			s.oval(green[i % 4], Vector3(x + cos(a) * .55, 5.65 + sin(a) * .55, 0), Vector3(.12, .12, .1), 0.0, true)
			if i % 3 == 0:
				for z: float in [-.1, .1]: s.oval(["f4f2ea", "f2c83a", "5a78d0", "e07a9a"][(i / 3) % 4], Vector3(x + cos(a) * .55, 5.65 + sin(a) * .55, z), Vector3.ONE * .06, 0.0, true)
	for i in 12: s.oval(["f4f2ea", "f2c83a", "5a78d0"][i % 3], Vector3(cos(i * 1.9) * .19, 1.2 + i * .6, sin(i * 1.9) * .19), Vector3.ONE * .065, 0.0, true)
	return s


func _show(s: Shape, on: Node3D) -> void:
	for key in s.parts:
		var mi := MeshInstance3D.new()
		mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, s.parts[key].v, s.parts[key].c)
		mi.material_override = world.material(WorldGenerator.SOLID, false, false)
		on.add_child(mi)


func _cloud(shader: Shader, mesh: Mesh, n: int, custom: Callable) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, custom.call(i))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = shader
	node.custom_aabb = AABB(Vector3.ONE * -140, Vector3.ONE * 280)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.root.add_child(node)
	return node


static func _quad() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	return q


static func _strip() -> ArrayMesh:  # 8 pieces along v, one wide along u
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(c.x, (i + c.y) / 8.0))
			st.add_vertex(Vector3(c.x - .5, (i + c.y) / 8.0, 0))
	return st.commit()
