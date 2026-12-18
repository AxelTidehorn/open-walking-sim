# The world as nodes: turns the generator's plain data into meshes, MultiMesh tiles, lamps and window light under `parent`,
# and keeps the lamp and window state the shaders need (the nearest lamps, the lit windows).
# The generator itself knows nothing about rendering; this is the layer between it and the scene.
class_name WorldView
extends RefCounted

const NL := 24
const NT := 4
const NW := 32  # lit windows lighting the ground near the camera (world.gdshader WN)

var parent: Node
var root: Node3D  # everything this world adds: freeing it removes the world (choosing another place)
var post: ShaderMaterial
var gen: WorldGenerator  # the first tile's generator (Moheda's only one; traffic and leaves read it)
var tiles := []  # {gen, o: Vector2 its centre, half}: the place's loaded squares, each built in its own metres (Areas tiles); the first is the place's own
var into: Node3D  # the layer the tile being added draws into: moved to the tile's centre
var spawn := Vector3.ZERO
var keep_build := false  # true: the generators keep their mesh arrays after build() (tests that inspect them)
var solids := {}  # 4 m cell -> [PackedVector2Array, Rect2] of the houses that reach into it, grown by the walker's radius
var obstacles: Array = []  # boxes {x, z, r, hl, hw}: parked cars, benches and the like (traffic.gd reads them too)
var obstacle_cells := {}  # 4 m cell -> the obstacles that reach into it
var walls := {}  # 4 m cell -> [a, b, r] from the generator's walls that reach into it, grown by the walker's radius
const WALL_CELL := 4.0  # blocked() looks only in the walker's own cell
var lamps_near := []  # near_lamps(): the set last found, where, and how far the camera may move before it can change
var lamps_at := Vector3.INF
var lamps_slack := -1.0
var lamps_sent := []
var lit_cells := {}  # LIT_CELL cell -> lit windows in it (Vector4, as lit_windows)
const LIT_CELL := 32.0
const TILE := 128.0  # instances are cut into tiles this size, static meshes into tiles twice it: the camera and the sun's shadow draw only those they see
# (tests/bench.sh, 2026-12-12: 256 m for the ground and houses drew 20 % fewer draw calls than 128 m for 10 % more triangles)
const LOD_NEAR := 250.0  # trees with a lod (generator inst) are drawn coarse beyond this, measured to the middle of their 128 m tile
const BODY := .3  # the walker's radius
var shader_lamps := false  # Mobile/Compatibility: lamps lit in world.gdshader (8 spot lights per object is too few)
var lamp_lights: Array[SpotLight3D] = []
var tail_lights: Array[OmniLight3D] = []
var heads: Array[Vector3] = []
var tails: Array[Vector3] = []
var windows := []  # ground-floor windows [centre, outward angle, lit value]; lit ones throw light on the ground
var dyn_beams: Array = []  # their headlight cones, per car [[place, direction], [place, direction]]: the nearest two cars take HP and HD (world.gdshader)
var lit_windows: Array[Vector4] = []  # x, y, z, angle of those lit in the current preset
var win_key := -1.0  # the lit-window share last applied: recomputing the lit windows is not free
var world_mats: Array[ShaderMaterial] = []
var cutout: Shader
var glass: Shader


func _init(parent_: Node, post_: ShaderMaterial) -> void:
	parent = parent_
	root = Node3D.new()
	parent.add_child(root)
	post = post_
	shader_lamps = RenderingServer.get_current_rendering_method() != "forward_plus"
	RenderingServer.global_shader_parameter_set("g_shader_lamps", 1.0 if shader_lamps else 0.0)


func material(cls: int, instanced: bool, line: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world.gdshader")
	if cls == WorldGenerator.MESH:  # only the cutout fence may discard: discard anywhere costs Apple GPUs their hidden-surface removal
		if not cutout:
			cutout = Shader.new()
			cutout.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define CUTOUT")
		m.shader = cutout
	elif cls == WorldGenerator.WIN:  # window glass you see into the rooms through: like the fence, only its own variant discards
		if not glass:
			glass = Shader.new()
			glass.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define GLASS")
		m.shader = glass
	m.set_shader_parameter("cls", cls)
	m.set_shader_parameter("instanced", instanced)
	m.set_shader_parameter("is_line", line)
	world_mats.append(m)
	lamps_sent = []  # a new material gets the lamps next frame
	return m


func build(area := "moheda") -> void:  # world data from the generator -> nodes; the generator itself knows nothing about rendering
	var A: Dictionary = Areas.ALL[area]
	var loaded := {}
	for t in A.get("tiles", [[0, 0]]): loaded[Vector2i(t[0], t[1])] = true
	var water := PackedVector3Array()
	var built := []
	for k: Vector2i in loaded:  # shortcut: every tile is built at the start, one after the other; loading them while walking is the next step (D-007)
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % (area if k == Vector2i.ZERO else "%s_%d_%d" % [area, k.x, k.y])))
		var g: WorldGenerator = FjallGenerator.new() if A.fjall else WorldGenerator.new()
		built.append(g.build(D))
		var oa: Array = D.area.get("origin", [0, 0])
		tiles.append({gen = g, o = Vector2(oa[0], oa[1]), half = float(D.height.get("half", -float(D.height.x0))), sides = [],
			map = {r = D.r, b = D.b, poi = D.poi, rail = D.rail, base = float(D.height.get("base_masl", 0.0))}})  # what the paper map draws (map.gd)
		if A.fjall and not (g as FjallGenerator).rings.is_empty(): far = g
	for n in tiles.size():
		var t: Dictionary = tiles[n]
		var W: Dictionary = built[n]
		var o: Vector2 = t.o
		if far:
			for s in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not loaded.has(Vector2i(roundi(o.x / (2 * t.half)), roundi(o.y / (2 * t.half))) + s): t.sides.append(Vector2(s))
			_meet_far(W, t)
		into = Node3D.new()
		into.position = Vector3(o.x, 0, o.y)
		root.add_child(into)
		_add(W, o, loaded)
		for m in W.meshes:
			if m.cls == WorldGenerator.WATER:
				for q in m.verts: water.append(q + into.position)
	gen = tiles[0].gen
	spawn = built[0].spawn + Vector3(tiles[0].o.x, 0, tiles[0].o.y)
	_water_map(water)
	post.set_shader_parameter("water_mirror", gen.water_mirror)
	_lifts.clear()  # the build's corners are done; the walk computes its own
	if not keep_build:
		for t in tiles: t.gen.release_build_buffers()  # the walk asks the generators about ground, water and walls, never about these


func _add(W: Dictionary, o: Vector2, loaded: Dictionary) -> void:  # one tile's data, centred at o
	var o3 := Vector3(o.x, 0, o.y)
	var mats := {}
	for m in W.meshes:
		if m.verts.is_empty() or loaded.has(m.get("chunk", Vector2i(1 << 20, 0))): continue  # a piece of the far ring under a loaded tile
		if not mats.has(m.cls): mats[m.cls] = material(m.cls, false, false)  # one per class, shared by its tiles
		if m.get("near", 0.0) > 0.0: add_mesh(_mesh(Mesh.PRIMITIVE_TRIANGLES, m.verts, m.cols), mats[m.cls], m.near)  # already a small tile (generator near_geo), drawn only near
		else:
			for am in _tiles(Mesh.PRIMITIVE_TRIANGLES, m.verts, m.cols): add_mesh(am, mats[m.cls])
	for m in W.lines:
		if m.verts.is_empty(): continue
		var c := PackedColorArray()
		c.resize(m.verts.size())
		c.fill(Color("#26282c"))
		var mat := material(m.cls, false, true)
		for am in _tiles(Mesh.PRIMITIVE_LINES, m.verts, c): add_mesh(am, mat)
	for g in W.inst:  # one MultiMesh per tile and kind; a kind with a lod is drawn twice per tile, full near and coarse from LOD_NEAR out
		var mesh := _mesh(Mesh.PRIMITIVE_TRIANGLES, g.verts, PackedColorArray())
		var coarse: ArrayMesh = _mesh(Mesh.PRIMITIVE_TRIANGLES, g.lod, PackedColorArray()) if g.has("lod") and (g.far == 0 or g.far > LOD_NEAR) else null
		var mat := material(g.cls, true, false)  # shared by every tile: world_mats gets L and WN each frame
		var tiles := {}
		var ts: float = g.get("tile", TILE)  # short-range kinds (the fjäll's ground plants, flowers) in smaller tiles: the range is measured to a tile's middle, 90 m from a 128 m tile's corner
		for i in g.xforms.size():
			var io: Vector3 = g.xforms[i].origin
			var k := Vector2i(floori(io.x / ts), floori(io.z / ts))
			if not tiles.has(k): tiles[k] = []
			tiles[k].append(i)
		for k in tiles:
			var idx: Array = tiles[k]
			var mm := _multimesh(mesh, g, idx)
			var mi := _tile(mm, mat, 0.0, LOD_NEAR, 0.0) if coarse else _tile(mm, mat, 0.0, g.far, 20.0)
			if coarse: _tile(_multimesh(coarse, g, idx), mat, LOD_NEAR, g.far, 20.0).custom_aabb = mi.custom_aabb  # the same box, so both measure the same distance and swap at once
	for p in W.lamps:
		heads.append(p + o3)
		if shader_lamps: continue
		var s := SpotLight3D.new()  # Forward+ only: engine lamp light, no limit on how many light surfaces
		s.position = p
		s.rotation = Vector3(-PI / 2, 0, 0)
		s.light_color = Atmosphere.LAMP_COL.linear_to_srgb()  # Godot linearises light colours; this hands the shader 04's numbers
		s.spot_range = 22
		s.spot_angle = 36
		s.spot_angle_attenuation = .6
		s.spot_attenuation = .4
		s.distance_fade_enabled = true
		s.distance_fade_begin = 140
		s.distance_fade_length = 30
		into.add_child(s)
		lamp_lights.append(s)
	for w in W.windows: windows.append([w[0] + o3] + w.slice(1))
	for p in W.tails:
		tails.append(p + o3)
		if shader_lamps: continue
		var ol := OmniLight3D.new()
		ol.position = p
		ol.light_color = Color(1, .2, .14).linear_to_srgb()
		ol.omni_range = 2.5
		ol.omni_attenuation = 1.6
		into.add_child(ol)
		tail_lights.append(ol)
	for pv0 in W.solids:
		var pv := PackedVector2Array()
		for q in pv0: pv.append(q + o)
		var r := Rect2(pv[0], Vector2.ZERO)
		for q in pv: r = r.expand(q)
		_bin(solids, r.grow(.5), WALL_CELL, [pv, r.grow(.5)])
	for b0 in W.obstacles:  # a box turned any way stays inside the circle round its grown corners
		var b: Dictionary = b0.duplicate()
		b.x = float(b.x) + o.x
		b.z = float(b.z) + o.y
		obstacles.append(b)
		var rad := Vector2(float(b.hw) + BODY, float(b.hl) + BODY).length()
		_bin(obstacle_cells, Rect2(float(b.x) - rad, float(b.z) - rad, 2 * rad, 2 * rad), WALL_CELL, b)
	for w0 in W.walls:
		var w: Array = [w0[0] + o, w0[1] + o, w0[2]] + w0.slice(3)  # a railing keeps its foot y
		_bin(walls, Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2] + BODY), WALL_CELL, w)


# the tile a place is on, or the nearest: its generator answers in its own metres
func _at(x: float, z: float) -> Dictionary:
	var best: Dictionary = tiles[0]
	var bd := INF
	for t in tiles:
		var d := maxf(absf(x - t.o.x), absf(z - t.o.y)) - float(t.half)
		if d <= 0: return t
		if d < bd:
			bd = d
			best = t
	return best


func _ring(t: Dictionary, x: float, z: float) -> float:  # past every tile the far rings carry the ground as drawn; NAN on a tile
	if far == null or maxf(absf(x - t.o.x), absf(z - t.o.y)) <= float(t.half): return NAN
	return far.far_height(Vector2(x, z))


func walk_height(x: float, z: float, from := INF) -> float:  # from: the feet's height a moment ago, which picks over or under a deck
	var t := _at(x, z)
	var r := _ring(t, x, z)
	if not is_nan(r): return r
	var lift := _lift(t, Vector2(x, z), t.sides.size())
	return t.gen.walk_height(x - t.o.x, z - t.o.y, from - lift) + lift


func height(x: float, z: float) -> float:
	var t := _at(x, z)
	var r := _ring(t, x, z)
	if not is_nan(r): return r
	return t.gen.height(x - t.o.x, z - t.o.y) + _lift(t, Vector2(x, z), t.sides.size())


# A tile's open sides (no loaded tile beyond) meet the far ring there: the ring is a coarser grid of the same model, 30 m or 100 m a point,
# so along the side the two differ by up to metres, a step or a gap to the sky. Within EDGE_BAND of such a side the tile is lifted by the
# difference, fading inward; each side is measured on the ground the sides before it have already lifted, so corners meet too
const EDGE_BAND := 30.0
var far: FjallGenerator  # the tile that carries the place's far rings, or null
var _lifts := {}  # (point on a side, side, tile) -> lift there


func _lift(t: Dictionary, p: Vector2, upto: int, memo := false) -> float:  # memo: the build's many shared corners; a walk asks ever new points, so it computes (#61)
	var off := 0.0
	for i in upto:
		var s: Vector2 = t.sides[i]
		var d := maxf(float(t.half) - (p - t.o).dot(s), 0.0)
		if d >= EDGE_BAND: continue
		var e := p + s * d  # the nearest point on the side
		var key := Vector4(e.x, e.y, i, t.o.x * 7.0 + t.o.y)  # the tile by its centre
		var lift: float
		if memo and _lifts.has(key): lift = _lifts[key]
		else:
			lift = far.far_height(e, s) - t.gen.height(e.x - t.o.x, e.y - t.o.y) - _lift(t, e, i, memo)
			if memo: _lifts[key] = lift
		off += lift * (1.0 - smoothstep(0.0, EDGE_BAND, d))
	return off


func _meet_far(W: Dictionary, t: Dictionary) -> void:  # everything the tile draws near an open side follows the lifted ground
	if t.sides.is_empty(): return
	var o: Vector2 = t.o
	var inner := float(t.half) - EDGE_BAND
	var near_side := func(q: Vector3) -> bool: return maxf(absf(q.x), absf(q.z)) > inner
	for m in W.meshes + W.lines:
		if m.get("ring", false): continue
		var v: PackedVector3Array = m.verts
		for i in v.size():
			if not near_side.call(v[i]): continue
			var q := Vector2(v[i].x, v[i].z) + o
			v[i].y += _lift(t, q, t.sides.size(), true)
			if m.get("ground", false):  # a shaped cell's corner can stand off height() there; on the side itself it takes the ring's
				for s: Vector2 in t.sides: if absf((q - o).dot(s) - float(t.half)) < .01: v[i].y = far.far_height(q, s)
		m.verts = v
	for g in W.inst:
		for i in g.xforms.size():
			var x: Transform3D = g.xforms[i]
			if near_side.call(x.origin):
				x.origin.y += _lift(t, Vector2(x.origin.x, x.origin.z) + o, t.sides.size(), true)
				g.xforms[i] = x


func ground_kind(x: float, z: float) -> String:
	var t := _at(x, z)
	return t.gen.ground_kind(x - t.o.x, z - t.o.y)


func near_water(q: Vector2) -> Array:  # [distance to the water's edge (< 0 in it), its surface height], or [] if none near
	var t := _at(q.x, q.y)
	return t.gen.terrain.near_water(q - t.o)


func water_sound(q: Vector2) -> float:  # how loud running water is here, 0..1, the loudest of any tile's (Terrain.water_sound)
	var best := 0.0
	for t in tiles: best = maxf(best, t.gen.terrain.water_sound(q - t.o))
	return best


func _water_map(v: PackedVector3Array) -> void:  # the water surface's height on a grid, so the post pass knows which pixels mirror the scene (post.gdshader)
	if v.is_empty():
		post.set_shader_parameter("water_rect", Vector4.ZERO)
		return
	var lo := Vector2(INF, INF)
	var hi := -lo
	for q in v:
		lo = lo.min(Vector2(q.x, q.z))
		hi = hi.max(Vector2(q.x, q.z))
	var cell := maxf(1.25, maxf(hi.x - lo.x, hi.y - lo.y) / 2048.0)
	var w := ceili((hi.x - lo.x) / cell) + 2
	var h := ceili((hi.y - lo.y) / cell) + 2
	lo -= Vector2(cell, cell)
	var img := Image.create(w, h, false, Image.FORMAT_RF)  # half floats step 3-6 cm at fjäll heights: too coarse for the mirror test
	img.fill(Color(-1000, 0, 0))
	var tol := cell * .75  # a pixel counts if the triangle comes within this of its centre, so narrow streams stay whole
	for i in range(0, v.size(), 3):
		var a := Vector2(v[i].x, v[i].z)
		var b := Vector2(v[i + 1].x, v[i + 1].z)
		var c := Vector2(v[i + 2].x, v[i + 2].z)
		var area := (b - a).cross(c - a)
		if area == 0: continue
		var sg := signf(area)
		var x0 := maxi(0, floori((minf(a.x, minf(b.x, c.x)) - tol - lo.x) / cell))
		var x1 := mini(w - 1, floori((maxf(a.x, maxf(b.x, c.x)) + tol - lo.x) / cell))
		var z0 := maxi(0, floori((minf(a.y, minf(b.y, c.y)) - tol - lo.y) / cell))
		var z1 := mini(h - 1, floori((maxf(a.y, maxf(b.y, c.y)) + tol - lo.y) / cell))
		var dab := b - a  # the edges once per triangle, not per pixel
		var dbc := c - b
		var dca := a - c
		var lab := dab.length()
		var lbc := dbc.length()
		var lca := dca.length()
		for pz in range(z0, z1 + 1):
			for px in range(x0, x1 + 1):
				var p := lo + Vector2(px + .5, pz + .5) * cell
				if sg * dab.cross(p - a) / lab < -tol or sg * dbc.cross(p - b) / lbc < -tol or sg * dca.cross(p - c) / lca < -tol: continue
				# the triangle's height at the pixel centre, or outside it at its nearest point (a tilted plane extrapolated sideways misses)
				var wb := (p - a).cross(c - a) / area
				var wc := (b - a).cross(p - a) / area
				if wb < 0 or wc < 0 or wb + wc > 1:
					var best := INF
					for e in [[0, 1], [1, 2], [2, 0]]:
						var ea := Vector2(v[i + e[0]].x, v[i + e[0]].z)
						var eb := Vector2(v[i + e[1]].x, v[i + e[1]].z)
						var q := Geometry2D.get_closest_point_to_segment(p, ea, eb)
						if q.distance_to(p) < best:
							best = q.distance_to(p)
							wb = (q - a).cross(c - a) / area
							wc = (b - a).cross(q - a) / area
					if best > tol: continue  # the edge test alone lets a sliver's tip reach far out (its offset edges meet far away)
				img.set_pixel(px, pz, Color(v[i].y + (v[i + 1].y - v[i].y) * wb + (v[i + 2].y - v[i].y) * wc, 0, 0))
	post.set_shader_parameter("water", ImageTexture.create_from_image(img))
	post.set_shader_parameter("water_rect", Vector4(lo.x, lo.y, 1.0 / (w * cell), 1.0 / (h * cell)))


func _multimesh(mesh: ArrayMesh, g: Dictionary, idx: Array) -> MultiMesh:  # the instances idx of group g
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true  # instance colour travels as custom data (see world.gdshader)
	mm.mesh = mesh
	mm.instance_count = idx.size()
	for j in idx.size():
		mm.set_instance_transform(j, g.xforms[idx[j]])
		mm.set_instance_custom_data(j, g.cols[idx[j]])
	return mm


# drawn from begin to end metres away (0: no limit). A swap between full and coarse has no margin: with one, both or neither would show in it
func _tile(mm: MultiMesh, mat: ShaderMaterial, begin: float, end: float, end_margin: float) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = mm.get_aabb()
	mi.visibility_range_begin = begin
	mi.visibility_range_end = end
	mi.visibility_range_end_margin = end_margin
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if mat.get_shader_parameter("cls") == WorldGenerator.CARGLASS: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the sun shines through a car
	into.add_child(mi)
	return mi


static func _bin(grid: Dictionary, r: Rect2, cell: float, item: Variant) -> void:  # item into every cell r touches
	for cx in range(floori(r.position.x / cell), floori(r.end.x / cell) + 1):
		for cz in range(floori(r.position.y / cell), floori(r.end.y / cell) + 1):
			var c := Vector2i(cx, cz)
			if not grid.has(c): grid[c] = []
			grid[c].append(item)


func inside(x: float, z: float) -> bool:  # on one of the place's loaded tiles
	for t in tiles: if maxf(absf(x - t.o.x), absf(z - t.o.y)) <= float(t.half): return true
	return false


func blocked(x: float, z: float, foot := INF) -> bool:  # would the walker's body at x, z (feet at foot) touch a house, a wall, fence or hedge, or an obstacle
	var q := Vector2(x, z)
	var c := Vector2i(floori(x / WALL_CELL), floori(z / WALL_CELL))
	for s in solids.get(c, []):
		if not (s[1] as Rect2).has_point(q): continue
		var pv: PackedVector2Array = s[0]
		if Geometry2D.is_point_in_polygon(q, pv): return true
		for i in pv.size():
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, pv[i], pv[(i + 1) % pv.size()])) < BODY: return true
	for w in walls.get(c, []):
		if w.size() > 3 and foot < w[3] - WorldGenerator.UNDER_ROOM: continue  # under a bridge railing
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, w[0], w[1])) < w[2] + BODY: return true
	for o in obstacle_cells.get(c, []):
		var dx := x - float(o.x)
		var dz := z - float(o.z)
		var co := cos(float(o.r))
		var si := sin(float(o.r))
		if absf(dx * co - dz * si) < float(o.hw) + BODY and absf(dx * si + dz * co) < float(o.hl) + BODY: return true
	return false


# the NL nearest lamp heads, in no particular order (the shaders sum over them). Lamps are sparse, the 24th ~200 m off in town, so a
# grid would still search hundreds of metres; instead the set is kept while the camera stays within half the gap between the NL-th and
# the next lamp's distance (no distance changes by more than the camera moved, so none can overtake), and is otherwise sorted afresh
func near_lamps(me: Vector3) -> Array:
	if me.distance_to(lamps_at) < lamps_slack: return lamps_near
	var keyed: Array[Vector2] = []  # (distance², index), so the sort is the engine's own and not a GDScript comparison per pair
	for i in heads.size(): keyed.append(Vector2(heads[i].distance_squared_to(me), i))
	keyed.sort()
	lamps_near = keyed.slice(0, NL).map(func(k: Vector2) -> Vector3: return heads[int(k.y)])
	lamps_slack = (sqrt(keyed[NL].x) - sqrt(keyed[NL - 1].x)) / 2.0 - .01 if keyed.size() > NL else INF  # .01: the 32-bit distances round
	lamps_at = me
	return lamps_near


func near_windows(me: Vector3) -> Array:  # the lit windows within 60 m of me on either axis
	var out := []
	for cx in range(floori((me.x - 60) / LIT_CELL), floori((me.x + 60) / LIT_CELL) + 1):
		for cz in range(floori((me.z - 60) / LIT_CELL), floori((me.z + 60) / LIT_CELL) + 1):
			for w: Vector4 in lit_cells.get(Vector2i(cx, cz), []): if absf(w.x - me.x) < 60 and absf(w.z - me.z) < 60: out.append(w)
	return out


func _mesh(prim: int, v: PackedVector3Array, c: PackedColorArray) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if c.size(): a[Mesh.ARRAY_COLOR] = c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(prim, a)
	return am


func _tiles(prim: int, v: PackedVector3Array, c: PackedColorArray) -> Array[ArrayMesh]:  # the mesh cut into tiles, each primitive by its first vertex
	var n := 3 if prim == Mesh.PRIMITIVE_TRIANGLES else 2
	var runs := {}  # tile -> [Vector2i(from, to)]: the generator writes ground and houses in place order, so runs are long and slicing is cheap
	var key := Vector3i(0, 1 << 30, 0)
	var from := 0
	for i in range(0, v.size() + n, n):  # one step past the end closes the last run
		var k := Vector3i(0, 1 << 30, 1)
		if i < v.size():
			var t := TILE * 2.0  # grown to at least ~16 primitives across: else the fjäll's far rings (30-200 m cells, out to 18 km) are thousands of tiles
			var e := maxf(absf(v[i + 1].x - v[i].x), absf(v[i + 1].z - v[i].z))
			while t < e * 16.0: t *= 2.0
			k = Vector3i(int(t), floori(v[i].x / t), floori(v[i].z / t))
		if k == key: continue
		if i > 0:
			if not runs.has(key): runs[key] = []
			runs[key].append(Vector2i(from, i))
		key = k
		from = i
	var out: Array[ArrayMesh] = []
	for t in runs:
		var tv := PackedVector3Array()
		var tc := PackedColorArray()
		for r: Vector2i in runs[t]:
			tv.append_array(v.slice(r.x, r.y))
			if c.size(): tc.append_array(c.slice(r.x, r.y))
		out.append(_mesh(prim, tv, tc))
	return out


func add_mesh(am: ArrayMesh, mat: ShaderMaterial, far := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	if mat.get_shader_parameter("cls") == WorldGenerator.WIN: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the sun shines in
	if far > 0.0:  # furniture and inner walls: only near
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	into.add_child(mi)


func apply_lighting(atm: Atmosphere, fx: bool) -> bool:  # lamps, tail lights and lit windows follow the look; true when the lit windows were refiltered
	for s in lamp_lights:
		s.visible = atm.lit and fx
		s.light_energy = atm.lamp_i
	var tl: Array[Vector3] = []
	for i in NT: tl.append(tails[i] if i < tails.size() and atm.lit else Vector3(0, -1, 0))
	post.set_shader_parameter("TL", tl)
	var refiltered := false
	var wk: float = roundf(atm.win * 50) / 50 if atm.lit else -1.0
	if wk != win_key:  # windows light up as it gets dark: refilter only when the share has moved
		win_key = wk
		lit_windows.clear()
		lit_cells.clear()
		for w in windows: if w[2] < atm.win and atm.lit: lit_windows.append(Vector4(w[0].x, w[0].y, w[0].z, w[1]))
		for w in lit_windows: _bin(lit_cells, Rect2(w.x, w.z, 0, 0), LIT_CELL, w)
		refiltered = true
	for m in world_mats: m.set_shader_parameter("TL", tl)
	for o in tail_lights: o.visible = atm.lit and fx
	return refiltered


func update_near(me: Vector3, frame_n: int) -> void:  # the nearest lamps and lit windows go to the shaders
	var nl := near_lamps(me)
	if not is_same(nl, lamps_sent):  # the same lamps as last frame: the shaders have them
		lamps_sent = nl
		var near: Array[Vector3] = []
		for i in NL: near.append(nl[i] if i < nl.size() else Vector3(0, -1, 0))
		post.set_shader_parameter("L", near)
		for m in world_mats: m.set_shader_parameter("L", near)
	var hp: Array[Vector3] = []  # the two nearest cars, a cone from each headlamp
	var hd: Array[Vector3] = []
	for i in 4:
		var lamp = dyn_beams[i / 2][i % 2] if i / 2 < dyn_beams.size() else null
		hp.append(lamp[0] if lamp else Vector3(0, -1, 0))
		hd.append(lamp[1] if lamp else Vector3(0, 0, 1))
	for m in world_mats:
		m.set_shader_parameter("HP", hp)
		m.set_shader_parameter("HD", hd)
	if frame_n % 10 == 0:  # the nearest lit windows; thousands of them, so pre-filtered and not every frame
		var cand := near_windows(me)
		cand.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x - me.x, a.z - me.z).length_squared() < Vector2(b.x - me.x, b.z - me.z).length_squared())
		var wn: Array[Vector4] = []
		for i in NW: wn.append(cand[i] if i < cand.size() else Vector4(0, -1000, 0, 0))
		for m in world_mats: m.set_shader_parameter("WN", wn)
