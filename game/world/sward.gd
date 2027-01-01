# What grows round the walker (Experiment, 2026-12-21): the fields' crops as tufts on their rows, and what grows wild by the land cover
# (meadow, sedge, reed, clearing grass, blueberry and lingonberry), in CELL m squares built as you come near and dropped behind you. Only
# the place and the kind are fixed here; height, colour, flowers, berries and wind are the shader's (world.gdshader, class SWARD), so the
# season needs no rebuild. Further off a tuft is drawn with fewer, wider stalks (TIERS); past R the ground's own drawing carries on.
extends Node3D

const Crops := preload("res://world/crops.gd")
const CELL := 8.0
const SPACING := .36
const WILD_SPACING := .45
const R := 36.0  # world.gdshader SWARD_R
const TIERS := [[11.0, 9, .032], [20.0, 5, .055], [INF, 2, .13]]  # up to so many metres off: stalks in a tuft, half their width
const FAR := 88.0  # at the wheel, the way one is going: at R it shot up 1.4 s ahead of a car doing 90
const BATCH := 12  # squares to a turn of the thread: one at a time could not keep up with a car (it takes 50 a second)
const SPRIG_R := 23.0  # the shrubs are low: gone at .65 R (world.gdshader the same)

var world: WorldView
var mats := []  # one per tier, alike but for when they are drawn: the nearest first and all before the ground, so what they hide is not shaded
var grass := TIERS.map(func(t: Array) -> ArrayMesh: return tuft(t[1], t[2]))
var shrub := sprig()
var patch := FastNoiseLite.new()  # seed 0: the same patches every time
var cells := {}  # Vector2i -> [grass MultiMeshInstance3D or null, shrubs or null]
var task := -1  # some squares being worked out on another thread: 5-70 ms each, a stutter for every few steps on the walker's own
var made := []  # what it came to: [cell, what grows there (_build)]; the thread's until the task is done
var was := Vector2.ZERO  # the eye's place the frame before
var going := Vector2.ZERO  # m/s, evened out
var reach := R  # how far ahead it grows now


static func tuft(stalks: int, width: float) -> ArrayMesh:  # 1 m tall, the shader scales it to the plant. UV: x a number per stalk (+1 on an ear), y the height up it
	# (not COLOR: with per-instance data and no instance colour it reached the shader as zero in Compatibility)
	var v := PackedVector3Array()
	var c := PackedVector2Array()
	for i in stalks:
		var dir := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var side := Vector3(-dir.z, 0, dir.x)
		var foot := dir * (.03 + .22 * i / stalks)
		var top := foot + dir * (.05 + .03 * (i % 3)) + Vector3.UP * (1.0 - .06 * (i % 4))
		var id := (i + .5) / stalks
		var cut := .1 + .05 * (i % 3)  # one side of the foot starts higher: a stalk narrows into the ground instead of ending in a straight edge on it
		if i % 2: side = -side
		v.append_array([foot - side * width * .4, foot + side * width + Vector3.UP * cut, top])
		c.append_array([Vector2(id, 0), Vector2(id, cut), Vector2(id, top.y)])
		var low := top - Vector3.UP * .12
		var mid := top - Vector3.UP * .05
		var tip := top + Vector3.UP * .02
		var w := width * .7
		var ear := [low, mid - side * w, tip, low, tip, mid + side * w] if stalks > 5 else [low - side * w, low + side * w, tip]
		for p: Vector3 in ear:
			v.append(p)
			c.append(Vector2(id + 1.0, p.y))
	return _mesh(v, c)


static func sprig() -> ArrayMesh:  # a berry shrub 1 m tall (the shader shrinks it to .1-.3): stems, small leaves and berries (UV as tuft)
	var v := PackedVector3Array()
	var c := PackedVector2Array()
	var leaf := func(at: Vector3, a: Vector3, b: Vector3, id: float) -> void:  # a diamond at `at`, half as long as a, as wide as b
		v.append_array([at - a, at - b, at + a, at - a, at + a, at + b])
		for i in 6: c.append(Vector2(id, at.y))
	for i in 7:
		var dir := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var side := Vector3(-dir.z, 0, dir.x)
		var foot := dir * .03 * i
		var top := foot + dir * .09 + Vector3.UP * (1.0 - .09 * (i % 4))
		var id := (i + .5) / 7.0
		v.append_array([foot - side * .012, foot + side * .012, top])
		c.append_array([Vector2(id, 0), Vector2(id, 0), Vector2(id, top.y)])
		leaf.call(top, dir * .034, side * .024 + Vector3.UP * .055, id)
		leaf.call(foot.lerp(top, .7) + side * .04, side * .03, dir * .017 + Vector3.UP * .06, id)
		leaf.call(foot.lerp(top, .45) - side * .04, side * .027, dir * .014 + Vector3.UP * .055, id)
		leaf.call(foot.lerp(top, .82) + dir * .05, side * .016, Vector3.UP * .06, id + 1.0)  # a berry
	return _mesh(v, c)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var st := SurfaceTool.new()  # shared corners: each one's sway is worked out once
	st.create_from_arrays(a)
	st.index()
	return st.commit()


# What grows wild where the land cover is k (NMD): a Crops kind, or -1 for nothing. u picks the patch, 0..1.
static func wild(k: int, u: float) -> int:
	if k >= 4231 and k <= 4233: return Crops.MEADOW
	if k >= 200 and k < 300: return Crops.SEDGE
	if k == 118 or k == 128: return Crops.CLEARING
	if (k >= 111 and k <= 117) or (k >= 121 and k <= 127):
		var t := k % 10  # 1 pine: mostly lingon; 2 spruce: mostly blueberry; the rest both, thinner under broadleaves
		if u < (.45 if t <= 3 else .62): return -1
		return Crops.LINGON if u > (.62 if t == 1 else .88) else Crops.BLUEBERRY
	return -1


func update(w: WorldView, eye: Vector3) -> void:
	var first := w != world
	if first:  # another place
		_wait()
		made.clear()
		for m in cells.values(): for mi in m: if mi: mi.queue_free()
		cells.clear()
		world = w
		mats = TIERS.map(func(_t: Array) -> ShaderMaterial: return w.material(WorldGenerator.SWARD, true, false))
		for i in TIERS.size(): mats[i].render_priority = i - TIERS.size()
	var p := Vector2(eye.x, eye.z)
	var v := (p - was) / maxf(get_process_delta_time(), .001)
	was = p
	going = going.lerp(v, .1) if v.length() < 70.0 else Vector2.ZERO  # faster is a jump to another place
	reach = lerpf(R, FAR, smoothstep(6.0, 14.0, going.length()))
	for m: ShaderMaterial in mats: m.set_shader_parameter("sward_far", reach)
	if task >= 0 and WorkerThreadPool.is_task_completed(task): _wait()
	if first or w.sync: for k in _want(p, w): _place(k, _build(k, _tile(k, w)))  # before the place is shown; automation, so every run draws the same
	elif task < 0 and made.is_empty():
		var some := _want(p, w).slice(0, BATCH).map(func(k: Vector2i) -> Array: return [k, _tile(k, w)])  # here, not on the thread: tiles come and go
		if some: task = WorkerThreadPool.add_task(func() -> void: for q: Array in some: made.append([q[0], _build(q[0], q[1])]))
	elif task < 0:
		for q: Array in made.slice(0, 4): _place(q[0], q[1])  # a few a frame
		made = made.slice(4)
	for k: Vector2i in cells.keys():
		var m: Array = cells[k]
		if not _near(k, p, CELL * 2.5):
			for mi in m: if mi: mi.queue_free()
			cells.erase(k)
			continue
		var d := ((Vector2(k) + Vector2(.5, .5)) * CELL).distance_to(p)
		if m[0]:
			var i := TIERS.find_custom(func(t: Array) -> bool: return d < t[0])
			if m[0].multimesh.mesh != grass[i]: m[0].multimesh.mesh = grass[i]
			if m[0].material_override != mats[i]: m[0].material_override = mats[i]
		if m[1]: m[1].visible = d < SPRIG_R + CELL * .7


func _near(k: Vector2i, p: Vector2, more: float) -> bool:  # round you, and at the wheel further off the way you are going
	var d := (Vector2(k) + Vector2(.5, .5)) * CELL - p
	var l := d.length()
	return l < R + more or (l < reach + more and d.dot(going) > l * going.length() * .6 - more)


func _want(p: Vector2, w: WorldView) -> Array[Vector2i]:  # the squares still to be sown, the nearest first
	var n := ceili(reach / CELL)
	var here := Vector2i((p / CELL).floor())
	var out: Array[Vector2i] = []
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var k := here + Vector2i(i, j)
			if not cells.has(k) and _near(k, p, CELL) and not _tile(k, w).is_empty(): out.append(k)  # a tile not loaded yet: later
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - here).length_squared() < Vector2(b - here).length_squared())
	return out


func _wait() -> void:
	if task >= 0: WorkerThreadPool.wait_for_task_completion(task)
	task = -1


func _exit_tree() -> void: _wait()


# The places for tufts in the CELL square at o for a parcel's seed [x, z, crop, row angle]: on its rows, the same ones the ground draws
# (world.gdshader field()), with its tramlines left open; a ley closes over and gets an even grid to be shaken.
static func lattice(o: Vector2, seed: Vector4) -> PackedVector2Array:
	var k := int(seed.z)
	var ley := k == 0 or k == 7
	var wide := k == 5 or k == 6  # maize, potatoes
	var row := SPACING if ley else .75 if wide else .375  # every third drilled row of the ground's .125 m
	var step := SPACING if ley else .3
	var phase := .375 if wide else .0625
	var across := Vector2(-sin(seed.w), cos(seed.w))
	var along := Vector2(cos(seed.w), sin(seed.w))
	var c := Vector2(seed.x, seed.y)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for corner in [Vector2.ZERO, Vector2(CELL, 0), Vector2(0, CELL), Vector2(CELL, CELL)]:
		var d: Vector2 = o + corner - c
		var uv := Vector2(d.dot(across), d.dot(along))
		lo = lo.min(uv)
		hi = hi.max(uv)
	var out := PackedVector2Array()
	for i in range(floori((lo.x - phase) / row), ceili((hi.x - phase) / row) + 1):
		var u := i * row + phase
		if k >= 1 and k <= 4 and absf(absf(fposmod(u, 24.0) - 12.0) - .9) < .3: continue  # a tramline
		for j in range(floori(lo.y / step), ceili(hi.y / step) + 1):
			var p := c + across * u + along * (j * step)
			if p.x >= o.x and p.x < o.x + CELL and p.y >= o.y and p.y < o.y + CELL: out.append(p)
	return out


func _tile(k: Vector2i, w: WorldView) -> Dictionary:  # the loaded tile a cell lies in, {} for none
	var mid := (Vector2(k) + Vector2(.5, .5)) * CELL
	var tile := {}
	for t in w.tiles: if maxf(absf(mid.x - t.o.x), absf(mid.y - t.o.y)) <= t.half: tile = t
	return tile


func _build(k: Vector2i, tile: Dictionary) -> Array:  # what grows in a cell: [grass, shrubs] as _grown gives them. Only reads: it runs on a thread
	var o := Vector2(k) * CELL
	var g: WorldGenerator = tile.gen
	var xs: Array[Transform3D] = []
	var cs := PackedColorArray()
	var seeds: PackedVector4Array = g.out.get("fields", {}).get("seeds", PackedVector4Array())
	var local: Vector2 = o - tile.o
	var lm: Vector2 = local + Vector2(.5, .5) * CELL
	var near := INF
	for sd in seeds: near = minf(near, lm.distance_to(Vector2(sd.x, sd.y)))
	var here := range(seeds.size()).filter(func(i: int) -> bool: return lm.distance_to(Vector2(seeds[i].x, seeds[i].y)) <= near + CELL * 2.0)  # the others are nearest to no point of this square
	for pi: int in here:
		var sd := seeds[pi]
		var crop := int(sd.z)
		var ley := crop == 0 or crop == 7
		var across := Vector2(-sin(sd.w), cos(sd.w))
		var along := Vector2(cos(sd.w), sin(sd.w))
		for q in lattice(local, sd):
			if g.field_mask(q.x, q.y) < WorldGenerator.HEADLAND or here.any(func(i: int) -> bool: return i != pi and q.distance_squared_to(Vector2(seeds[i].x, seeds[i].y)) - q.distance_squared_to(Vector2(sd.x, sd.y)) < 2.0 * WorldGenerator.STRIP * Vector2(sd.x, sd.y).distance_to(Vector2(seeds[i].x, seeds[i].y))) or g.in_street(q, .3): continue
			var r := fposmod(sin((q.x + tile.o.x) * 127.1 + (q.y + tile.o.y) * 311.7) * 43758.5453, 1.0)
			if ley: q += Vector2(r - .5, fposmod(r * 57.0, 1.0) - .5) * SPACING
			else: q += along * (r - .5) * .15
			var s := .85 + .3 * fposmod(r * 131.0, 1.0)
			var basis := Basis(Vector3.UP, r * TAU).scaled(Vector3(s, 1, s))
			if not ley:  # a tuft flattened across its row, long along it
				var flip := s if r < .5 else -s
				basis = Basis(Vector3(across.x, 0, across.y) * flip * .3, Vector3.UP, Vector3(along.x, 0, along.y) * flip)
			xs.append(Transform3D(basis, Vector3(q.x + tile.o.x, g.height(q.x, q.y), q.y + tile.o.y)))
			cs.append(Color((crop + .5) / Crops.COLUMNS, s, r, 1))
	var wxs: Array[Transform3D] = []
	var wcs := PackedColorArray()
	if not Atmosphere.fjall: _wild(g, tile.o, o, xs, cs, wxs, wcs)  # the fjäll's ground has its own growth
	for a: Array[Transform3D] in [xs, wxs] if tile.y else []: for i in a.size(): a[i].origin.y += tile.y  # a piece of road at its own height
	return [_grown(xs, cs), _grown(wxs, wcs)]


func _wild(g: WorldGenerator, to: Vector2, o: Vector2, xs: Array[Transform3D], cs: PackedColorArray, wxs: Array[Transform3D], wcs: PackedColorArray) -> void:
	var side := int(CELL / WILD_SPACING)
	var first := Vector2i((o / CELL).round()) * side
	var mown := (g.graveyards + g.lawns()).filter(func(p: PackedVector2Array) -> bool:  # a churchyard is mown
		return Geometry2D.intersect_polygons(p, PackedVector2Array([o - to, o - to + Vector2(CELL, 0), o - to + Vector2(CELL, CELL), o - to + Vector2(0, CELL)])).size() > 0)
	for j in side:
		for i in side:
			var h := first + Vector2i(i, j)
			var r := fposmod(sin(h.x * 269.5 + h.y * 183.3) * 43758.5453, 1.0)
			var r2 := fposmod(r * 57.0, 1.0)
			var q: Vector2 = o + (Vector2(i, j) + Vector2(r, r2)) * (CELL / side) - to
			var fm := g.field_mask(q.x, q.y)
			if fm >= WorldGenerator.HEADLAND and not g.on_strip(q): continue  # the crop's
			var w := q + to
			var u := clampf(patch.get_noise_2d(w.x * 9.0, w.y * 9.0) + .5, 0.0, 1.0)
			var kind := -1
			var water := g.terrain.near_water(q)
			if water.size() > 0 and water[0] < .8:
				if water[0] > -1.5 and u > .5 and r < .6: kind = Crops.REED
			elif fm >= .5: kind = Crops.MEADOW  # the field's grass headland
			else:  # ragged borders between the covers
				kind = wild(g.cover_at(q.x + (r2 - .5) * 8.0, q.y + (fposmod(r * 131.0, 1.0) - .5) * 8.0), u)
			var bank := g.terrain.ditched.has(Vector2i(((q - Vector2.ONE * g.terrain.x0) / g.terrain.step).floor())) and (r2 < .55 or g.terrain.ditch(q) > .05)  # thinner by the road and over the ditch
			if fm < .5 and bank: kind = Crops.MEADOW  # nobody mows a ditch, right up to the road's gravel
			if kind < 0 or g.in_city(q) or mown.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(q, p)) or (g.in_street(q, .3, true, false) if bank else g.in_street(q, .5)) or g.near_building(q.x, q.y, 1.5): continue
			var s := .8 + .4 * fposmod(r * 131.0, 1.0)
			var at := Transform3D(Basis(Vector3.UP, r * TAU).scaled(Vector3(s, 1, s)), Vector3(w.x, g.height(q.x, q.y), w.y))
			var c := Color((kind + .5) / Crops.COLUMNS, s, fposmod(r * 917.0, 1.0), 1)
			if kind >= Crops.BLUEBERRY:
				wxs.append(at)
				wcs.append(c)
			else:
				xs.append(at)
				cs.append(c)


func _place(k: Vector2i, grown: Array) -> void:
	cells[k] = [_instances(grass[0], k, grown[0]), _instances(shrub, k, grown[1])]


func _grown(xs: Array[Transform3D], cs: PackedColorArray) -> Array:  # [MultiMesh buffer, lowest foot, highest]
	var b := PackedFloat32Array()
	b.resize(xs.size() * 16)
	var lo := INF
	var hi := -INF
	for i in xs.size():
		var x := xs[i].basis.x
		var y := xs[i].basis.y
		var z := xs[i].basis.z
		var o := xs[i].origin
		var j := i * 16
		b[j] = x.x; b[j + 1] = y.x; b[j + 2] = z.x; b[j + 3] = o.x
		b[j + 4] = x.y; b[j + 5] = y.y; b[j + 6] = z.y; b[j + 7] = o.y
		b[j + 8] = x.z; b[j + 9] = y.z; b[j + 10] = z.z; b[j + 11] = o.z
		b[j + 12] = cs[i].r; b[j + 13] = cs[i].g; b[j + 14] = cs[i].b; b[j + 15] = cs[i].a
		lo = minf(lo, o.y)
		hi = maxf(hi, o.y)
	return [b, lo, hi]


func _instances(mesh: Mesh, k: Vector2i, grown: Array) -> MultiMeshInstance3D:
	if grown[0].is_empty(): return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = grown[0].size() / 16
	mm.buffer = grown[0]
	mm.custom_aabb = AABB(Vector3(k.x * CELL - .5, grown[1], k.y * CELL - .5), Vector3(CELL + 1, grown[2] - grown[1] + 3.5, CELL + 1))  # the mesh is 1 m, the shader stands it up to 3
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mats[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
