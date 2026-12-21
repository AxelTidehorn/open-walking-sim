# The standing crop round the walker (Experiment, 2026-12-21): tufts of blades and ears in CELL m squares, built as you come near and dropped behind
# you. Only the place and the parcel's crop are fixed here; height, colour and wind are the shader's (world.gdshader, class SWARD), so the season needs
# no rebuild. Past R the ground's own drawing of the field (world.gdshader field()) carries on, and the crop's sides stand again.
extends Node3D

const CELL := 8.0
const SPACING := .36
const R := 36.0  # world.gdshader SWARD_R
const PER_FRAME := 2  # cells built a frame; the first frame in a place builds them all

var world: WorldView
var mat: ShaderMaterial
var mesh := tuft()
var cells := {}  # Vector2i -> MultiMeshInstance3D, or null: nothing grows there


static func tuft() -> ArrayMesh:  # 1 m tall, the shader scales it to the crop. UV: x a number per stalk (+1 on an ear), y the height up it
	# (not COLOR: with per-instance data and no instance colour it reached the shader as zero in Compatibility)
	var v := PackedVector3Array()
	var c := PackedVector2Array()
	for i in 9:
		var dir := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var side := Vector3(-dir.z, 0, dir.x)
		var foot := dir * (.03 + .024 * i)
		var top := foot + dir * (.05 + .03 * (i % 3)) + Vector3.UP * (1.0 - .06 * (i % 4))
		var id := (i + .5) / 9.0
		v.append_array([foot - side * .032, foot + side * .032, top])
		c.append_array([Vector2(id, 0), Vector2(id, 0), Vector2(id, top.y)])
		var low := top - Vector3.UP * .16
		var mid := top - Vector3.UP * .07
		v.append_array([low, mid - side * .022, top + Vector3.UP * .02, low, top + Vector3.UP * .02, mid + side * .022])
		for h in [low.y, mid.y, top.y, low.y, top.y, mid.y]: c.append(Vector2(id + 1.0, h))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return am


func update(w: WorldView, eye: Vector3) -> void:
	var first := w != world
	if first:  # another place
		for m in cells.values(): if m: m.queue_free()
		cells.clear()
		world = w
		mat = w.material(WorldGenerator.SWARD, true, false)
	var p := Vector2(eye.x, eye.z)
	var n := ceili(R / CELL)
	var here := Vector2i((p / CELL).floor())
	var want: Array[Vector2i] = []
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var k := here + Vector2i(i, j)
			if not cells.has(k) and ((Vector2(k) + Vector2(.5, .5)) * CELL).distance_to(p) < R + CELL: want.append(k)
	want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a - here).length_squared() < Vector2(b - here).length_squared())
	for i in want.size() if first else mini(want.size(), PER_FRAME): _build(want[i])
	for k: Vector2i in cells.keys():
		if absi(k.x - here.x) > n + 1 or absi(k.y - here.y) > n + 1:
			if cells[k]: cells[k].queue_free()
			cells.erase(k)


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


func _build(k: Vector2i) -> void:
	var o := Vector2(k) * CELL
	var mid := o + Vector2(.5, .5) * CELL
	var tile := {}
	for t in world.tiles: if maxf(absf(mid.x - t.o.x), absf(mid.y - t.o.y)) <= t.half: tile = t
	if tile.is_empty(): return  # not loaded yet: try again
	var g: WorldGenerator = tile.gen
	var xs: Array[Transform3D] = []
	var cs := PackedColorArray()
	var seeds: PackedVector4Array = g.out.get("fields", {}).get("seeds", PackedVector4Array())
	var local: Vector2 = o - tile.o
	var lm: Vector2 = local + Vector2(.5, .5) * CELL
	var near := INF
	for sd in seeds: near = minf(near, lm.distance_to(Vector2(sd.x, sd.y)))
	for pi in seeds.size():
		var sd := seeds[pi]
		if lm.distance_to(Vector2(sd.x, sd.y)) > near + CELL * 1.5: continue  # no point of this square is nearest to it
		var crop := int(sd.z)
		var ley := crop == 0 or crop == 7
		var across := Vector2(-sin(sd.w), cos(sd.w))
		var along := Vector2(cos(sd.w), sin(sd.w))
		for q in lattice(local, sd):
			if g.field_mask(q.x, q.y) < WorldGenerator.HEADLAND or g.parcel_at(q) != pi: continue
			var r := fposmod(sin((q.x + tile.o.x) * 127.1 + (q.y + tile.o.y) * 311.7) * 43758.5453, 1.0)
			if ley: q += Vector2(r - .5, fposmod(r * 57.0, 1.0) - .5) * SPACING
			else: q += along * (r - .5) * .15
			var s := .85 + .3 * fposmod(r * 131.0, 1.0)
			var basis := Basis(Vector3.UP, r * TAU).scaled(Vector3(s, 1, s))
			if not ley:  # a tuft flattened across its row, long along it
				var flip := s if r < .5 else -s
				basis = Basis(Vector3(across.x, 0, across.y) * flip * .3, Vector3.UP, Vector3(along.x, 0, along.y) * flip)
			xs.append(Transform3D(basis, Vector3(q.x + tile.o.x, g.height(q.x, q.y), q.y + tile.o.y)))
			cs.append(Color((crop + .5) / 8.0, s, 0, 1))
	if xs.is_empty():
		cells[k] = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xs.size()
	var lo := xs[0].origin.y
	var hi := lo
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		mm.set_instance_custom_data(i, cs[i])
		lo = minf(lo, xs[i].origin.y)
		hi = maxf(hi, xs[i].origin.y)
	mm.custom_aabb = AABB(Vector3(o.x - .5, lo, o.y - .5), Vector3(CELL + 1, hi - lo + 3.5, CELL + 1))  # the mesh is 1 m, the shader stands it up to 3
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	cells[k] = mi
