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
var snowy := true  # show_snow()
var festive := true  # show_yule()
var finches := false  # show_finches()
var tiles := []  # {k, gen, o: Vector2 its centre, half, sides, map, grids, node, water, mats}: the place's loaded squares, each built in its own metres (Areas tiles); the first is the place's own and stays
var into: Node3D  # the layer the tile being added draws into: moved to the tile's centre
var spawn := Vector3.ZERO
var built_dir := ""  # where built tiles are kept between runs (kept.gd); "": nowhere, every tile is built
var keep_build := false  # true: the generators keep their mesh arrays after build() (tests that inspect them)
var solids := {}  # 4 m cell -> [PackedVector2Array, Rect2] of the houses that reach into it, grown by the walker's radius (the first tile's; each tile has its own, t.grids)
var obstacles: Array = []  # boxes {x, z, r, hl, hw}: parked cars, benches and the like (traffic.gd reads them too)
var fire := Vector4(0, -1000, 0, 0)  # a big fire (festivals.gd): its place, and 12 + how high it burns
var obstacle_cells := {}  # 4 m cell -> the obstacles that reach into it
var walls := {}  # 4 m cell -> [a, b, r] from the generator's walls that reach into it, grown by the walker's radius
const WALL_CELL := 4.0  # blocked() looks only in the walker's own cell
var lamps_near := []  # near_lamps(): the set last found, where, and how far the camera may move before it can change
var lamps_at := Vector3.INF
var lamps_slack := -1.0
var lamps_sent := []
var beams_sent := []
var lit_cells := {}  # LIT_CELL cell -> lit windows in it (Vector4, as lit_windows)
const LIT_CELL := 32.0
const FLOW_REACH := 20.0  # the rivers' flow slows to still this far beyond their width (_flow_image)
const FLOW_MAX := 1.5
const SHARED := 20000  # corners: a mesh up to this size (every model that is instanced) has its corners shared between triangles, so the graphics card moves each once and not up to six times. The picture is the same: world.gdshader takes the normal from the pixel, not the corner
const SHORE_M := 5.0  # the shore map's reach (_shore_image; world.gdshader reads it the same)  # m/s the flow grid holds at most; world.gdshader scales by the same
const TILE := 128.0  # instances are cut into tiles this size, static meshes into tiles twice it: the camera and the sun's shadow draw only those they see
# (tests/bench.sh, 2026-12-12: 256 m for the ground and houses drew 20 % fewer draw calls than 128 m for 10 % more triangles)
const LOD_NEAR := 250.0  # trees with a lod (generator inst) are drawn coarse beyond this, measured to the middle of their 128 m tile
const BODY := .3  # the walker's radius
var shader_lamps := false  # Mobile/Compatibility: lamps lit in world.gdshader (8 spot lights per object is too few)
var lamp_lights: Array[SpotLight3D] = []
var tail_lights: Array[OmniLight3D] = []
var heads: Array[Vector3] = []
var tails: Array[Vector3] = []
var chimneys: Array[Vector3] = []  # the houses' chimney tops (smoke.gd)
var posts: Array[Vector3] = []  # the tops of the picket fences' posts
var signs := []  # what lit signs and filling stations throw [place, height over the ground, colour, reach, a station's lamps, under its roof] (Signs)
var shop_windows: Array[Vector4] = []  # centre and outward angle, kept separate from residential windows
var shop_key := false
var glows := []  # Christmas lights that shine on the snow round them [place, the house's own number, 10 warm or 11 cold] (Yule)
var yule_key := Vector2.ZERO  # Atmosphere.yule as last applied
var windows := []  # ground-floor windows [centre, outward angle, lit value]; lit ones throw light on the ground
var dyn_tails: Array[Vector3] = []  # the lit tail lamps of moving cars and trucks (traffic.gd): with the parked ones, the nearest NT take TL
var tails_lit := false
var tails_sent: Array[Vector3] = []
var dyn_boards: Array = []  # lit LED boards facing the camera (traffic.gd): [middle of the text, half its length], post.gdshader's BD and BW
var boards_sent := []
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


var glb_mat: ShaderMaterial
var glb_meshes := {}  # glTF mesh -> its copy with sRGB vertex colours, shared by every instance


func glb(path: String) -> Node3D:  # a glTF model (trains, buses) in the world's own solid shader, light and palette: its vertex colours are the paint
	if not glb_mat: glb_mat = material(WorldGenerator.SOLID, false, false)
	var node: Node3D = load(path).instantiate()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = glb_mat
		if not glb_meshes.has(mi.mesh):  # linear in glTF, sRGB in the world shader
			var am := ArrayMesh.new()
			for si in mi.mesh.get_surface_count():
				var a: Array = mi.mesh.surface_get_arrays(si)
				var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
				for i in c.size(): c[i] = c[i].linear_to_srgb()
				a[Mesh.ARRAY_COLOR] = c
				am.add_surface_from_arrays(mi.mesh.surface_get_primitive_type(si), a)
			glb_meshes[mi.mesh] = am
		mi.mesh = glb_meshes[mi.mesh]
	return node


func material(cls: int, instanced: bool, line: bool, holed := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world.gdshader")
	if holed or cls == WorldGenerator.MESH:  # only the cutout fence and the hedges may discard: discard anywhere costs Apple GPUs their hidden-surface removal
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
	lamps_sent = []  # a new material gets the lamps, tail lamps and headlights next frame
	tails_sent = []
	beams_sent = []
	return m


# Tiles while walking (D-007 step 2, Experiment, 2026-12-18): the place's own tile is built at the start, with every other tile within
# LOAD_AT of where you start. Walking, the nearest tile within LOAD_AT is built on a thread (the generator is plain data work; one
# thread does not slow the frames, measured 2026-12-18) and then added to the scene a few ms a frame (ADD_MS), and the far ring's piece
# over its square is hidden once it is all there. At the wheel one looks further (DRIVE_AT), but beyond LOAD_AT only ahead. A tile past DROP_AT is dropped. The place's own tile stays: it carries the far rings.
# Sides toward a tile of the place are never lifted to the ring (_meet_far), so a tile looks the same whichever neighbours are loaded;
# toward one not loaded yet it meets the ring's piece unlifted, which is at least LOAD_AT away.
const LOAD_AT := 800.0
const DROP_AT := 1400.0  # the gap to LOAD_AT keeps a walk along a seam from building and dropping the same tile
const ADD_MS := 3.0
const DRIVE_AT := 1600.0  # LOAD_AT at the wheel: a town takes some 40 s to build the first time, 900 m at 80 km/h
var stream := true  # false: every tile of the place at the start (tests that check the seams)
var sync := false  # true: a tile you near is built at once, in that frame (automation: the same frames every run)
var place := ""
var fjall_place := false
var avail := {}  # Vector2i -> {name, half, o, y}: the place's tiles, or the pieces of the road it lies on (Areas.pieces)
var chunks := {}  # Vector2i -> the far ring's meshes over that square
var _job: Thread
var _was := Vector2.INF  # where update_stream last had one, and the way one has gone since
var _heading := Vector2.ZERO
var _adding := false  # a built tile is going into the scene
var _paced := false
var _due := 0
var closed := false
signal tile_added(t: Dictionary)


func build(area := "moheda", at := Vector2.INF) -> void:  # world data from the generator -> nodes; the generator itself knows nothing about rendering
	var A: Dictionary = Areas.ALL[area]
	place = area
	fjall_place = A.fjall
	avail = Areas.pieces(area)
	var jobs := [_make(Vector2i.ZERO)]  # first: it carries the far rings the others meet
	spawn = jobs[0].W.spawn + Vector3(jobs[0].t.o.x, 0, jobs[0].t.o.y)
	if not at.is_finite(): at = Vector2(spawn.x, spawn.y)
	for k: Vector2i in avail:
		if k != Vector2i.ZERO and ((not stream or _dist(k, at) < LOAD_AT) if fjall_place else _dist(k, at) == 0.0): jobs.append(_make(k))  # along a road only the piece one stands on; the next comes on the thread
	for job in jobs: _finish(job)
	gen = tiles[0].gen
	solids = tiles[0].grids.solids
	walls = tiles[0].grids.walls
	obstacle_cells = tiles[0].grids.obst
	_apply_water(_water_image(_water_now()))
	post.set_shader_parameter("water_mirror", gen.water_mirror)


func _dist(k: Vector2i, p: Vector2) -> float:  # from p to tile k's square (0 on it)
	var c: Vector2 = avail[k].o
	return maxf(maxf(absf(p.x - c.x), absf(p.y - c.y)) - avail[k].half, 0.0)


func _make(k: Vector2i, water := []) -> Dictionary:  # water: _water_now() of the tiles already in, when streamed  # one tile's data, built and fitted to the ring: plain work, also on a thread
	var t0 := Time.get_ticks_msec()
	var P: Dictionary = avail[k]
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % P.name))
	if not fjall_place:
		Edits.lay(D, Edits.read(P.name))
		D.beside = Areas.beside(avail, k)
	var g: WorldGenerator = FjallGenerator.new() if fjall_place else WorldGenerator.new()
	var key := "" if built_dir == "" else Kept.key(D, place, avail.keys()) if fjall_place else Kept.key(D, P.name, [])
	var path := "%s/%s.tile" % [built_dir, P.name]
	var had := {} if key == "" else Kept.read(path, key, g, D)
	var W: Dictionary = g.build(D) if had.is_empty() else g.out
	var t := {k = k, gen = g, o = P.o, y = P.y, half = float(D.height.get("half", -float(D.height.x0))), sides = [], water = PackedVector3Array(), mats = [],
		grids = {solids = {}, walls = {}, obst = {}}, map = {r = D.r, b = D.b, poi = D.poi, rail = D.rail, refs = D.get("refs", []), main = D.get("main", {}), base = float(D.height.get("base_masl", 0.0))}}  # map: what the paper map draws (map.gd)
	if k == Vector2i.ZERO and fjall_place and not (g as FjallGenerator).rings.is_empty(): far = g
	if had: t.merge(had, true)
	else: _fit(W, t, g)
	if key and not had: Kept.save(path, key, g, t)
	t.foot = _foot_image(W, t.half)
	for i in t.water.size(): t.water[i] += Vector3(t.o.x, t.y, t.o.y)  # after the file: the same one serves whichever place the road is driven from
	for f in t.flow:
		f[0] += t.o
		f[1] += t.o
	var out := {t = t, W = W, ms = 0}
	if not water.is_empty():  # streamed: the mirror's height grid with this tile's water too, done here rather than in a frame
		water[0].append_array(t.water)
		water[1].append_array(t.flow)
		out.water = _water_image(water)
	out.ms = Time.get_ticks_msec() - t0
	return out


func _trim(W: Dictionary, g_: WorldGenerator, side: Array, half: float) -> void:  # a road's piece draws nothing over the next one, on that side (Areas.beside): a town's roads, wires and trees reach up to a kilometre past its square
	var s: Vector2 = side[0]
	var u := Vector2(absf(s.y), absf(s.x))
	var walls := [[s, half], [u, side[1]], [-u, -side[2]]]  # over the next one is past all three
	var over := func(q: Vector3) -> bool: return q.x * s.x + q.z * s.y > half and q.x * u.x + q.z * u.y > side[1] and q.x * u.x + q.z * u.y < side[2]
	for m in W.meshes + W.lines:
		var n := 2 if m in W.lines else 3
		var v: PackedVector3Array = m.verts
		var c: PackedColorArray = m.get("cols", PackedColorArray())
		var ov := PackedVector3Array()
		var oc := PackedColorArray()
		var from := 0
		for i in range(0, v.size(), n):
			var d := maxf(maxf(v[i].x * s.x + v[i].z * s.y, v[i + 1].x * s.x + v[i + 1].z * s.y), v[i + n - 1].x * s.x + v[i + n - 1].z * s.y)
			if d <= half or g_._house_dist(Vector2(v[i].x, v[i].z), 2.0) < 2.0: continue  # a house on the line stays whole
			var p := PackedVector3Array([v[i], v[i + 1], v[i + n - 1]])
			var pc := PackedColorArray([c[i], c[i + 1], c[i + n - 1]]) if c else PackedColorArray()
			var kept := []  # what of it lies this side of each wall in turn
			for w: Array in walls:
				var past := _halves(p, pc, w[0], w[1])
				if past[0].size() > 2: kept.append([past[0], past[1]])
				p = past[2]
				pc = past[3]
				if p.size() < 3: break
			if p.size() < 3: continue  # nothing of it is over there
			ov.append_array(v.slice(from, i))
			oc.append_array(c.slice(from, i))
			from = i + n
			if n == 2: continue
			for q: Array in kept:
				for j in range(1, q[0].size() - 1):
					ov.append_array([q[0][0], q[0][j], q[0][j + 1]])
					if c: oc.append_array([q[1][0], q[1][j], q[1][j + 1]])
		if from == 0: continue
		ov.append_array(v.slice(from))
		m.verts = ov
		if m.has("cols"):
			oc.append_array(c.slice(from))
			m.cols = oc
	for g in W.inst:
		var on := range(g.xforms.size()).filter(func(i: int) -> bool: return not over.call(g.xforms[i].origin))
		if on.size() == g.xforms.size(): continue
		var xs: Array[Transform3D] = []
		var cs := PackedColorArray()
		for i: int in on:
			xs.append(g.xforms[i])
			cs.append(g.cols[i])
		g.xforms = xs
		g.cols = cs
	W.inst = W.inst.filter(func(g: Dictionary) -> bool: return not g.xforms.is_empty())
	var v := PackedVector3Array()  # a low curtain along the side: the two grounds meet within centimetres, and the sky showed through
	var c := PackedColorArray()
	var a := Vector3.INF
	for i in range(int(maxf(side[1], -half)), int(minf(side[2], half)) + 1):
		var q := s * half + u * i
		var b := Vector3(q.x, g_.height(q.x - s.x * .01, q.y - s.y * .01), q.y)
		var rd := g_.terrain.near_road(q)
		var col := Color("#5e5c58") if rd and rd[0] <= 0.0 else Color("#4a5530")
		if a.is_finite():
			for p: Vector3 in [a, b, b + Vector3.DOWN, a, b + Vector3.DOWN, a + Vector3.DOWN]:
				v.append(p)
				c.append(col)
		a = b
	W.meshes.append({cls = WorldGenerator.GRAVEL, verts = v, cols = c})
	for l in ["lamps", "tails"]: W[l] = W[l].filter(func(q: Vector3) -> bool: return not over.call(q))


static func _halves(p: PackedVector3Array, c: PackedColorArray, n: Vector2, d: float) -> Array:  # a polygon cut by a wall: [this side of it, its colours, past it, its colours]
	var out := [PackedVector3Array(), PackedColorArray(), PackedVector3Array(), PackedColorArray()]
	for j in p.size():
		var k := (j + 1) % p.size()
		var a := p[j].x * n.x + p[j].z * n.y - d
		var b := p[k].x * n.x + p[k].z * n.y - d
		var side := 0 if a <= 0.0 else 2
		out[side].append(p[j])
		if c: out[side + 1].append(c[j])
		if (a <= 0.0) == (b <= 0.0): continue
		var f := a / (a - b)
		for i in [0, 2]:
			out[i].append(p[j].lerp(p[k], f))
			if c: out[i + 1].append(c[j].lerp(c[k], f))
	return out


func _fit(W: Dictionary, t: Dictionary, g: WorldGenerator) -> void:  # a built tile fitted to the ring and cut for drawing
	if not fjall_place:
		for side: Array in Areas.beside(avail, t.k): _trim(W, g, side, t.half)
	if far:
		for s in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: if not avail.has(t.k + s): t.sides.append(Vector2(s))
		_meet_far(W, t)
	for m in W.meshes:
		if m.cls == WorldGenerator.WATER:
			t.water.append_array(m.verts)
		if m.get("ground", false): m.pieces = _patches(m, g.terrain, t.half)
		elif m.get("near", 0.0) == 0.0: m.pieces = _cut(Mesh.PRIMITIVE_TRIANGLES, m.verts, m.cols, m.get("normals", PackedVector3Array()), m.get("uvs", PackedVector2Array()))  # cut here, not in a frame (a ground of a million triangles takes ~0.1 s)
	t.flow = g.terrain.flow_segs(Vector2.ZERO)
	for m in W.lines:
		var c := PackedColorArray()
		c.resize(m.verts.size())
		c.fill(Color("#26282c"))
		m.pieces = _cut(Mesh.PRIMITIVE_LINES, m.verts, c)
	t.ao = _ao_image(W, g)


func _water_now() -> Array:  # [the water's vertices, the rivers' and streams' stretches (terrain.flow_segs)] of the tiles in
	var v := PackedVector3Array()
	var f := []
	for t in tiles:
		v.append_array(t.water)
		f.append_array(t.flow)
	return [v, f]


func _finish(job: Dictionary) -> void:  # a built tile into the scene; streamed, ADD_MS a frame
	var t: Dictionary = job.t
	into = Node3D.new()
	into.position = Vector3(t.o.x, t.y, t.o.y)
	root.add_child(into)
	t.node = into
	tiles.append(t)
	var m0 := world_mats.size()
	await _add(job.W, t)
	if closed: return
	t.mats = world_mats.slice(m0)
	if t.ao[0]:
		var tex := ImageTexture.create_from_image(t.ao[0])
		var r: Vector4 = t.ao[1] + Vector4(t.o.x, t.o.y, 0, 0)
		for m in t.mats:
			m.set_shader_parameter("ao_map", tex)
			m.set_shader_parameter("ao_rect", r)
		t.ao[0] = null
	if t.foot[0]:
		var tex := ImageTexture.create_from_image(t.foot[0])
		for m in t.mats:
			m.set_shader_parameter("foot_map", tex)
			m.set_shader_parameter("foot_rect", t.foot[1] + Vector4(t.o.x, t.o.y, 0, 0))
	t.erase("foot")
	var F: Dictionary = job.W.get("fields", {})
	if not F.is_empty():  # its fields' mask and parcels (generator.gd _fields), in world metres
		var tex := ImageTexture.create_from_image(F.img)
		var seeds := PackedVector4Array()
		for q in F.seeds: seeds.append(q + Vector4(t.o.x, t.o.y, 0, 0))
		seeds.resize(WorldGenerator.MAX_PARCELS)
		for m in t.mats:
			m.set_shader_parameter("field_map", tex)
			m.set_shader_parameter("field_rect", F.rect + Vector4(t.o.x, t.o.y, 0, 0))
			m.set_shader_parameter("FP", seeds)
			m.set_shader_parameter("FPN", F.seeds.size())
	for mi in chunks.get(t.k, []): mi.visible = false  # the ring's piece under it, now that the tile is all there
	if job.has("water"): _apply_water(job.water)
	lamps_at = Vector3.INF  # its lamps and lit windows are found with the rest
	win_key = -2.0
	_lifts.clear()  # the build's corners are done; the walk computes its own
	if not keep_build: t.gen.release_build_buffers()  # the walk asks the generators about ground, water and walls, never about these
	tile_added.emit(t)


func _pace() -> void:  # streamed: past this frame's share, wait for the next frame
	if not _paced or Time.get_ticks_usec() < _due: return
	await root.get_tree().process_frame
	_due = Time.get_ticks_usec() + int(ADD_MS * 1000)


func update_stream(me: Vector2, ahead := LOAD_AT) -> void:  # every so often while walking or driving: finish, drop or start a tile
	if not stream or avail.size() < 2 or _adding or closed: return
	if not _was.is_finite(): _was = me
	if me.distance_to(_was) > 1.0:
		_heading = me - _was
		_was = me
	if _job:
		if _job.is_alive(): return
		var job: Dictionary = _job.wait_to_finish()
		_job = null
		_adding = true
		_paced = true
		_due = Time.get_ticks_usec() + int(ADD_MS * 1000)
		var f0 := Engine.get_process_frames()
		var t0 := Time.get_ticks_msec()
		await _finish(job)
		print("tile %s: built in %d ms on a thread, added in %d ms over %d frames" % [job.t.k, job.ms, Time.get_ticks_msec() - t0, Engine.get_process_frames() - f0])
		_paced = false
		_adding = false
		return
	for t in tiles.duplicate():
		if t.k != Vector2i.ZERO and _dist(t.k, me) > ahead + DROP_AT - LOAD_AT: _drop(t)
	var best := Vector2i.ZERO
	var bd := ahead
	for k: Vector2i in avail:
		if tiles.any(func(t: Dictionary) -> bool: return t.k == k): continue
		var d := _dist(k, me)
		if d > LOAD_AT and _heading.dot(avail[k].o - me) <= 0.0: continue  # this far off only what lies ahead: one piece takes half a minute, and it is built before the next
		if d < bd:
			bd = d
			best = k
	if best == Vector2i.ZERO: return
	if sync:
		var job := _make(best)
		_finish(job)
		_apply_water(_water_image(_water_now()))
		return
	_job = Thread.new()
	_job.start(_make.bind(best, _water_now()))


func needs_tile(p: Vector2) -> bool:  # p is on a tile of the place that is not loaded
	return not inside(p.x, p.y) and avail.keys().any(func(k: Vector2i) -> bool: return _dist(k, p) == 0.0)


func load_at(p: Vector2) -> void:  # the tiles within LOAD_AT of p, at once (a jump there: returning to a photo)
	while _adding: await root.get_tree().process_frame  # one already going in finishes first
	if _job:
		var job := _wait()
		_job = null
		_finish(job)
	for k: Vector2i in avail:
		if not tiles.any(func(t: Dictionary) -> bool: return t.k == k) and _dist(k, p) < (LOAD_AT if fjall_place else .01): _finish(_make(k))
	_apply_water(_water_image(_water_now()))


func _drop(t: Dictionary) -> void:  # a tile left behind: its nodes, collision and lights go; it stays on the paper map
	for mi in chunks.get(t.k, []): mi.visible = true
	tiles.erase(t)
	var node: Node3D = t.node
	var mine := func(q: Vector3) -> bool: return maxf(absf(q.x - t.o.x), absf(q.z - t.o.y)) <= float(t.half)
	heads.assign(heads.filter(func(q: Vector3) -> bool: return not mine.call(q)))
	tails.assign(tails.filter(func(q: Vector3) -> bool: return not mine.call(q)))
	chimneys.assign(chimneys.filter(func(q: Vector3) -> bool: return not mine.call(q)))
	posts.assign(posts.filter(func(q: Vector3) -> bool: return not mine.call(q)))
	signs = signs.filter(func(q: Array) -> bool: return not mine.call(q[0]))
	glows = glows.filter(func(q: Array) -> bool: return not mine.call(q[0]))
	shop_windows = shop_windows.filter(func(w: Vector4) -> bool: return not mine.call(Vector3(w.x, w.y, w.z)))
	windows = windows.filter(func(w: Array) -> bool: return not mine.call(w[0]))
	obstacles = obstacles.filter(func(b: Dictionary) -> bool: return not mine.call(Vector3(float(b.x), 0, float(b.z))))
	lamp_lights.assign(lamp_lights.filter(func(l: SpotLight3D) -> bool: return not node.is_ancestor_of(l)))
	tail_lights.assign(tail_lights.filter(func(l: OmniLight3D) -> bool: return not node.is_ancestor_of(l)))
	for m in t.mats: world_mats.erase(m)
	lamps_at = Vector3.INF  # the nearest lamps and lit windows are found afresh
	win_key = -2.0
	node.queue_free()
	# shortcut: the mirror's height grid keeps the dropped tile's water (harmless: nothing is drawn there at that height); it is redone when the next tile comes


func close() -> void:  # before the world is thrown away: a tile still building is waited for
	closed = true
	if _job: _wait()
	_job = null


func _wait() -> Dictionary:  # for the tile being built. It asks the renderer for its signs' letters, which the main thread answers: just waiting would lock both
	while _job.is_alive():
		RenderingServer.force_sync()
		OS.delay_msec(1)
	return _job.wait_to_finish()


func _add(W: Dictionary, t: Dictionary) -> void:  # one tile's data, centred at t.o
	var o: Vector2 = t.o
	var o3 := Vector3(o.x, t.y, o.y)
	var mats := {}
	for m in W.meshes:
		if m.verts.is_empty(): continue
		await _pace()
		if closed: return
		if not mats.has(m.cls): mats[m.cls] = material(m.cls, false, false)  # one per class, shared by its tiles
		if m.get("near", 0.0) > 0.0: add_mesh(_mesh(Mesh.PRIMITIVE_TRIANGLES, m.verts, m.cols), mats[m.cls], m.near)  # already a small tile (generator near_geo), drawn only near
		else:
			for piece in m.pieces:
				var mi := add_mesh(_mesh(Mesh.PRIMITIVE_TRIANGLES, piece[0], piece[1], piece[2] if piece.size() > 2 else PackedInt32Array(), piece[3] if piece.size() > 2 else {}, piece[4] if piece.size() > 4 else PackedVector3Array(), piece[5] if piece.size() > 4 else PackedVector2Array()), mats[m.cls])
				if m.has("chunk"):  # the far ring over a tile of the place: shown while that tile is not loaded
					if not chunks.has(m.chunk): chunks[m.chunk] = []
					chunks[m.chunk].append(mi)
					mi.visible = not tiles.any(func(x: Dictionary) -> bool: return x.k == m.chunk)
				await _pace()
				if closed: return
	for m in W.lines:
		if m.verts.is_empty(): continue
		await _pace()
		if closed: return
		var mat := material(m.cls, false, true)
		for piece in m.pieces: add_mesh(_mesh(Mesh.PRIMITIVE_LINES, piece[0], piece[1]), mat)
	var shared := {}  # tile -> the kinds with far_fit there, drawn as one group beyond their near range: {near: their nodes, xforms, cols}
	var shared_mesh: ArrayMesh = null
	var shared_mat: ShaderMaterial = null
	for g in W.inst:  # one MultiMesh per tile and kind; a kind with a lod is drawn twice per tile, full near and coarse from LOD_NEAR out
		var mesh := _mesh(Mesh.PRIMITIVE_TRIANGLES, g.verts + g.get("stem", PackedVector3Array()), g.get("vertex_colors", PackedColorArray()), PackedInt32Array(), {}, g.get("normals", PackedVector3Array()))
		var coarse: ArrayMesh = _mesh(Mesh.PRIMITIVE_TRIANGLES, g.lod + g.get("stem_lod", PackedVector3Array()), g.get("lod_colors", PackedColorArray())) if g.has("lod") and (g.far == 0 or g.far > LOD_NEAR) else null
		var near: float = g.get("lod_near", LOD_NEAR)
		var shares: bool = coarse != null and g.has("far_fit")
		if shares:
			shared_mesh = coarse  # the same for all of them (generator _draw_trees)
			coarse = null
		var mat := material(g.cls, true, false, g.get("holed", false))  # shared by every tile: world_mats gets L and WN each frame
		if shares: shared_mat = mat
		var tiles := {}
		var ts: float = g.get("tile", TILE)  # short-range kinds (the fjäll's ground plants, flowers) in smaller tiles: the range is measured to a tile's middle, 90 m from a 128 m tile's corner
		await _pace()
		if closed: return
		for i in g.xforms.size():
			var io: Vector3 = g.xforms[i].origin
			var k := Vector2i(floori(io.x / ts), floori(io.z / ts))
			if not tiles.has(k): tiles[k] = []
			tiles[k].append(i)
		for k in tiles:
			await _pace()
			if closed: return
			var idx: Array = tiles[k]
			var mm := _multimesh(mesh, g, idx)
			var mi := _tile(mm, mat, 0.0, near, 0.0) if coarse or shares else _tile(mm, mat, 0.0, g.far, 20.0)
			if shares:
				if not shared.has(k): shared[k] = {near = [], from = near, vertex_colors = true, xforms = [] as Array[Transform3D], cols = PackedColorArray()}
				shared[k].near.append(mi)
				for i: int in idx:
					shared[k].xforms.append(g.xforms[i].scaled_local(g.far_fit))
					shared[k].cols.append(g.cols[i])
			if g.cls == WorldGenerator.YULE:
				mi.add_to_group("yule")
				mi.visible = festive
			if g.has("flat"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if g.cls == WorldGenerator.BIRD:
				# Shader movement can carry the bill outside the rest mesh, especially when swimming.
				mi.extra_cull_margin = 2.5 if g.cols[0].a > 0 else .15
				if g.get("species", "") == "domherre":
					mi.add_to_group("domherrar")
					mi.visible = finches
			if coarse: _tile(_multimesh(coarse, g, idx), mat, near, g.far, 20.0).custom_aabb = mi.custom_aabb  # the same box, so both measure the same distance and swap at once
	for k in shared:
		await _pace()
		if closed: return
		var s: Dictionary = shared[k]
		var mi := _tile(_multimesh(shared_mesh, s, range(s.xforms.size())), shared_mat, s.from, 0.0, 0.0)
		for n: MultiMeshInstance3D in s.near: mi.custom_aabb = mi.custom_aabb.merge(n.custom_aabb)
		for n: MultiMeshInstance3D in s.near: n.custom_aabb = mi.custom_aabb  # one box for all, so they measure the same distance and swap at once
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
	for p in W.chimneys: chimneys.append(p + o3)
	for p in W.get("posts", []): posts.append(p + o3)
	for q in W.get("glows", []): glows.append([q[0] + o3, q[1], q[2]])
	for q in W.get("signs", []): signs.append([q[0] + o3, q[1], q[2], q[3], q[4].map(func(l: Vector3) -> Vector3: return l + o3), q[5] + o3])
	for w in W.get("shop_windows", []):
		var centre: Vector3 = w[0] + o3
		shop_windows.append(Vector4(centre.x, centre.y, centre.z, w[1]))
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
		await _pace()
		if closed: return
		var pv := PackedVector2Array()
		for q in pv0: pv.append(q + o)
		var r := Rect2(pv[0], Vector2.ZERO)
		for q in pv: r = r.expand(q)
		_bin(t.grids.solids, r.grow(.5), WALL_CELL, [pv, r.grow(.5)])
	for b0 in W.obstacles:  # a box turned any way stays inside the circle round its grown corners
		var b: Dictionary = b0.duplicate()
		b.x = float(b.x) + o.x
		b.z = float(b.z) + o.y
		obstacles.append(b)
		_bin(t.grids.obst, _reach(b), WALL_CELL, b)
	for wi in W.walls.size():
		if wi % 100 == 0:
			await _pace()
			if closed: return
		var w0: Array = W.walls[wi]
		var w: Array = [w0[0] + o, w0[1] + o, w0[2]] + w0.slice(3)  # a railing keeps its foot y
		_bin(t.grids.walls, Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2] + BODY), WALL_CELL, w)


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


func on_gravel(q: Vector2) -> bool:
	var t := _at(q.x, q.y)
	return t.gen.on_gravel(q - t.o)


func walk_height(x: float, z: float, from := INF) -> float:  # from: the feet's height a moment ago, which picks over or under a deck
	var t := _at(x, z)
	var r := _ring(t, x, z)
	if not is_nan(r): return r
	var lift := _lift(t, Vector2(x, z), t.sides.size())
	return t.gen.walk_height(x - t.o.x, z - t.o.y, from - lift - t.y) + lift + t.y


func height(x: float, z: float) -> float:
	var t := _at(x, z)
	var r := _ring(t, x, z)
	if not is_nan(r): return r
	return t.y + t.gen.height(x - t.o.x, z - t.o.y) + _lift(t, Vector2(x, z), t.sides.size())


# A tile's open sides (no loaded tile beyond) meet the far ring there: the ring is a coarser grid of the same model, 30 m or 100 m a point,
# so along the side the two differ by up to metres, a step or a gap to the sky. Within EDGE_BAND of such a side the tile is lifted by the
# difference, fading inward; each side is measured on the ground the sides before it have already lifted, so corners meet too
const EDGE_BAND := 30.0
var far: FjallGenerator  # the tile that carries the place's far rings, or null
var _lifts := {}  # (point on a side, side, tile) -> lift there, while a tile is fitted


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


func house_near(x: float, z: float) -> float:  # 0..1 for the ear: within a few metres of a house. shortcut: by its chimney, so a house without one is silent
	var best := 30.0
	for c in chimneys: best = minf(best, Vector2(c.x - x, c.z - z).length())
	return 1.0 - smoothstep(6.0, 18.0, best)


func near_water(q: Vector2) -> Array:  # [distance to the water's edge (< 0 in it), its surface height], or [] if none near
	var t := _at(q.x, q.y)
	var w: Array = t.gen.terrain.near_water(q - t.o)
	return w if w.is_empty() else [w[0], w[1] + t.y]


func water_sound(q: Vector2) -> float:  # how loud running water is here, 0..1, the loudest of any tile's (Terrain.water_sound)
	var best := 0.0
	for t in tiles: best = maxf(best, t.gen.terrain.water_sound(q - t.o))
	return best


func fountain(q: Vector2) -> Vector3:  # the nearest fountain's foot, INF if there is none
	var best := Vector3.INF
	for t in tiles:
		for f: Vector3 in t.gen.fountains:
			var p := f + Vector3(t.o.x, t.y, t.o.y)
			if not best.is_finite() or q.distance_to(Vector2(p.x, p.z)) < q.distance_to(Vector2(best.x, best.z)): best = p
	return best


func _apply_water(r: Array) -> void:  # [Image or null, rect, flow Image or null, its rect] from _water_image
	RenderingServer.global_shader_parameter_set("g_flow_rect", r[3])
	RenderingServer.global_shader_parameter_set("g_shore_rect", r[1] if r[0] else Vector4.ZERO)
	if r[0]:
		RenderingServer.global_shader_parameter_set("g_shore", ImageTexture.create_from_image(r[4][0]))
		RenderingServer.global_shader_parameter_set("g_level", ImageTexture.create_from_image(r[4][1]))
	if r[2]: RenderingServer.global_shader_parameter_set("g_flow", ImageTexture.create_from_image(r[2]))
	if r[0] == null:
		post.set_shader_parameter("water_rect", Vector4.ZERO)
		return
	post.set_shader_parameter("water", ImageTexture.create_from_image(r[0]))
	post.set_shader_parameter("water_rect", r[1])


static func _water_image(now: Array) -> Array:  # the water surface's height on a grid, so the post pass knows which pixels mirror the scene (post.gdshader),
	# and the flow grid (_flow_image); plain work, also on a thread
	var v: PackedVector3Array = now[0]
	if v.is_empty(): return [null, Vector4.ZERO, null, Vector4.ZERO]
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
	return [img, Vector4(lo.x, lo.y, 1.0 / (w * cell), 1.0 / (h * cell))] + _flow_image(now[1]) + [_shore_image(img, cell)]


const AO_CELL := 1.0  # metres per texel of the sky-light map


# How much sky the ground sees by the houses and under the trees, for world.gdshader's ambient light (Experiment, 2026-12-19). Per texel (RG8), R: the
# height above the ground of what stands there (a house to its wall top, a tree's crown), /25.5 m; G: a house's base level mod 51.2 m, 1 for a crown. The shader
# averages R over growing squares from the mipmaps: the ground by a wall, between houses and under a crown sees less sky. Plain work, on the thread
static func _ao_image(W: Dictionary, g: WorldGenerator) -> Array:  # [Image or null, rect x0, z0, 1/width, 1/depth in metres (the tile's own)]
	if W.solid_h.is_empty(): return [null, Vector4.ZERO]
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i: int in W.solid_h:
		for q: Vector2 in W.solids[i]:
			lo = lo.min(q)
			hi = hi.max(q)
	lo -= Vector2.ONE * 32.0
	hi += Vector2.ONE * 32.0
	var w := ceili((hi.x - lo.x) / AO_CELL)
	var h := ceili((hi.y - lo.y) / AO_CELL)
	var img := Image.create(w, h, false, Image.FORMAT_RG8)  # half floats took 47 MB of video memory in Moheda (stored as four channels)
	var area := Rect2(lo, hi - lo)
	for grp: Dictionary in W.inst:  # tree crowns first: a house drawn over one wins
		if (grp.cls != WorldGenerator.LEAF and grp.cls != WorldGenerator.VEG) or grp.xforms.is_empty(): continue
		var box := AABB(grp.verts[0], Vector3.ZERO)
		for v: Vector3 in grp.verts: box = box.expand(v)
		for x: Transform3D in grp.xforms:
			if not area.has_point(Vector2(x.origin.x, x.origin.z)): continue
			var b := x * box
			var gy := g.height(x.origin.x, x.origin.z)
			if b.position.y - gy < 1.0: break  # bushes, hedges and ground plants: the group is not a tree's crown
			var c := Vector2(b.get_center().x, b.get_center().z)
			var r := (b.size.x + b.size.z) * .25 * .7  # the clumps fill a little of their box
			img.fill_rect(Rect2i(Vector2i(((c - lo) / AO_CELL - Vector2(r, r)).round()), Vector2i(ceili(2 * r), ceili(2 * r))), Color((b.end.y - gy) / 25.5, 1.0, 0))
	for i: int in W.solid_h:  # each footprint filled row by row
		var p: PackedVector2Array = W.solids[i]
		var col := Color((W.solid_h[i][1] - W.solid_h[i][0]) / 25.5, fposmod(W.solid_h[i][0], 51.2) / 51.2 * .99, 0)
		var z0 := INF
		var z1 := -INF
		for q in p:
			z0 = minf(z0, q.y)
			z1 = maxf(z1, q.y)
		for row in range(floori((z0 - lo.y) / AO_CELL), ceili((z1 - lo.y) / AO_CELL)):
			var y := lo.y + (row + .5) * AO_CELL
			var xs := []
			for k in p.size():
				var a := p[k]
				var e := p[(k + 1) % p.size()]
				if (a.y <= y) != (e.y <= y): xs.append(a.x + (y - a.y) / (e.y - a.y) * (e.x - a.x))
			xs.sort()
			for k in range(0, xs.size() - 1, 2):
				var c0 := roundi((xs[k] - lo.x) / AO_CELL)
				var c1 := roundi((xs[k + 1] - lo.x) / AO_CELL)
				if c1 > c0: img.fill_rect(Rect2i(c0, row, c1 - c0, 1), col)
	img.generate_mipmaps()
	return [img, Vector4(lo.x, lo.y, 1.0 / (w * AO_CELL), 1.0 / (h * AO_CELL))]


const FOOT_CELL := 4.0
const FEET := 3


# Where the ground is darker close round what stands on it (world.gdshader foot()): the fjäll's loose stones and cairns, elsewhere all that one walks into and
# that is round: trunks, posts, lamps, signs, bushes (generator.gd block). For each cell the FEET biggest that reach it, the biggest in the first of as many
# maps laid under each other. rg: its middle, from 1.5 cells before the cell's corner to 2.5 after; b: its radius /8 m
# shortcut: a fourth within 4 m goes without; finer cells if that is seen. In the fjäll only its stones: add the walls that no stone made if more is wanted there
static func _foot_image(W: Dictionary, half: float) -> Array:  # [Image or null, corner x, z, width and depth in cells (the tile's own)]
	var n := ceili(half * 2.0 / FOOT_CELL)
	var feet := PackedVector3Array()  # x, z, radius
	for g: Dictionary in W.inst:
		if g.cls != WorldGenerator.SOLID or g.cols.is_empty() or g.cols[0].a < FjallGenerator.ROCK: continue
		var box := AABB(g.verts[0], Vector3.ZERO)
		for v: Vector3 in g.verts: box = box.expand(v)
		for x: Transform3D in g.xforms: feet.append(Vector3(x.origin.x, x.origin.z, (box.size.x * x.basis.x.length() + box.size.z * x.basis.z.length()) * .25))
	if feet.is_empty(): for w: Array in W.walls: if w.size() == 3 and w[0] == w[1]: feet.append(Vector3(w[0].x, w[0].y, w[2] * 1.8 + .08))  # roots, and the earth round a post
	if feet.is_empty(): return [null, Vector4.ZERO]
	var px := PackedByteArray()
	px.resize(n * n * 3 * FEET)
	for f in feet:
		var o := (Vector2(f.x, f.y) + Vector2(half, half)) / FOOT_CELL
		var reach := maxf(f.z * 2.2 / FOOT_CELL - .5, 0.0)  # the shader looks half a cell to each side by itself
		var b := clampi(ceili(f.z / 8.0 * 255.0), 1, 255)
		for cz in range(floori(o.y - reach), floori(o.y + reach) + 1):
			for cx in range(floori(o.x - reach), floori(o.x + reach) + 1):
				if cx < 0 or cz < 0 or cx >= n or cz >= n: continue
				var at := [clampi(roundi((o.x - cx + 1.5) / 4.0 * 255.0), 0, 255), clampi(roundi((o.y - cz + 1.5) / 4.0 * 255.0), 0, 255), b]
				for k in FEET:
					var i := ((k * n + cz) * n + cx) * 3
					if px[i + 2] >= at[2]: continue
					var was := [px[i], px[i + 1], px[i + 2]]  # a smaller one moves down
					for e in 3: px[i + e] = at[e]
					at = was
	return [Image.create_from_data(n, n * FEET, false, Image.FORMAT_RGB8, px), Vector4(-half, -half, n, n)]


# how far the ground is from the water, 0 in it to 1 at SHORE_M and beyond, on the water image's grid: world.gdshader draws wet earth and
# sand along the waterline from it. And the height of the water nearest to it, so that the strip stays low on a steep bank. Only the pixels within SHORE_M of the water's edge pixels are measured, so it stays cheap
static func _shore_image(water: Image, cell: float) -> Array:
	var w := water.get_width()
	var h := water.get_height()
	var hs := water.get_data().to_float32_array()  # FORMAT_RF
	var level := hs.duplicate()
	var wet := PackedByteArray()
	wet.resize(w * h)
	for i in w * h: wet[i] = 1 if hs[i] > -999.0 else 0
	var d := PackedFloat32Array()
	d.resize(w * h)
	d.fill(SHORE_M)
	var rc := ceili(SHORE_M / cell)
	for z in h:
		for x in w:
			var i := z * w + x
			if not wet[i]: continue
			d[i] = 0.0
			if (x > 0 and wet[i - 1]) and (x < w - 1 and wet[i + 1]) and (z > 0 and wet[i - w]) and (z < h - 1 and wet[i + w]): continue  # not at the edge
			for dz in range(maxi(-rc, -z), mini(rc, h - 1 - z) + 1):
				for dx in range(maxi(-rc, -x), mini(rc, w - 1 - x) + 1):
					var j := i + dz * w + dx
					if wet[j]: continue
					var m := sqrt(float(dx * dx + dz * dz)) * cell
					if m < d[j]:
						d[j] = m
						level[j] = hs[i]
	var px := PackedByteArray()
	px.resize(w * h)
	for i in w * h: px[i] = roundi(d[i] / SHORE_M * 255.0)
	return [Image.create_from_data(w, h, false, Image.FORMAT_R8, px), Image.create_from_data(w, h, false, Image.FORMAT_RF, level.to_byte_array())]


# which way and how fast the rivers and streams run, on a grid, so world.gdshader drifts the water's patterns downstream: each pixel takes its
# nearest stretch, at full speed across the stream's width and slowing to still FLOW_REACH beyond it (into a lake, across a wide river area)
static func _flow_image(segs: Array) -> Array:
	if segs.is_empty(): return [null, Vector4.ZERO]
	var lo := Vector2(INF, INF)
	var hi := -lo
	for s in segs:
		lo = lo.min(s[0].min(s[1]))
		hi = hi.max(s[0].max(s[1]))
	lo -= Vector2.ONE * (FLOW_REACH + Terrain.RIVER_HW)
	hi += Vector2.ONE * (FLOW_REACH + Terrain.RIVER_HW)
	var cell := maxf(2.0, maxf(hi.x - lo.x, hi.y - lo.y) / 1024.0)
	var w := ceili((hi.x - lo.x) / cell)
	var h := ceili((hi.y - lo.y) / cell)
	var img := Image.create(w, h, false, Image.FORMAT_RG8)  # the flow / FLOW_MAX, .5 = still; 8 bits step ~1 cm/s
	img.fill(Color(.5, .5, 0))
	var near := PackedFloat32Array()
	near.resize(w * h)
	near.fill(INF)
	for s in segs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var reach: float = s[2] + FLOW_REACH
		var dir: Vector2 = (b - a).normalized() * s[3] / FLOW_MAX * .5
		var r := Rect2(a, Vector2.ZERO).expand(b).grow(reach)
		for pz in range(maxi(0, floori((r.position.y - lo.y) / cell)), mini(h, ceili((r.end.y - lo.y) / cell))):
			for px in range(maxi(0, floori((r.position.x - lo.x) / cell)), mini(w, ceili((r.end.x - lo.x) / cell))):
				var p := lo + Vector2(px + .5, pz + .5) * cell
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
				if d >= reach or d >= near[pz * w + px]: continue
				near[pz * w + px] = d
				var f := dir * (1.0 - smoothstep(s[2], reach, d))
				img.set_pixel(px, pz, Color(.5 + f.x, .5 + f.y, 0))
	return [img, Vector4(lo.x, lo.y, 1.0 / (w * cell), 1.0 / (h * cell))]


func _multimesh(mesh: ArrayMesh, g: Dictionary, idx: Array) -> MultiMesh:  # the instances idx of group g
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var tinted: bool = g.has("vertex_colors") or g.cls in [WorldGenerator.LEAF, WorldGenerator.VEG]  # plants: world.gdshader reads which part a corner is from its colour
	mm.use_colors = tinted  # Compatibility multiplies vertex colours by the instance tint, which is 0 when left out: hedges and long grass were drawn black, as trunks
	mm.use_custom_data = true  # instance colour travels as custom data (see world.gdshader)
	mm.mesh = mesh
	mm.instance_count = idx.size()
	for j in idx.size():
		mm.set_instance_transform(j, g.xforms[idx[j]])
		if tinted: mm.set_instance_color(j, Color.WHITE)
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
	for t in tiles:
		if _blocked_in(t.grids, q, c, foot - t.y): return true
	return false


static func _reach(b: Dictionary) -> Rect2:
	var rad := Vector2(float(b.hw) + BODY, float(b.hl) + BODY).length()
	return Rect2(float(b.x) - rad, float(b.z) - rad, 2 * rad, 2 * rad)


func block(b: Dictionary) -> void: _bin(tiles[0].grids.obst, _reach(b), WALL_CELL, b)  # an obstacle that comes and goes, on the place's first tile


func unblock(b: Dictionary) -> void:
	for c in tiles[0].grids.obst.values(): c.erase(b)


func _blocked_in(g: Dictionary, q: Vector2, c: Vector2i, foot: float) -> bool:  # one tile's houses, walls and obstacles; a body at a seam can touch the next tile's
	var x := q.x
	var z := q.y
	for s in g.solids.get(c, []):
		if not (s[1] as Rect2).has_point(q): continue
		var pv: PackedVector2Array = s[0]
		if WorldGenerator.in_poly(q, pv): return true
		for i in pv.size():
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, pv[i], pv[(i + 1) % pv.size()])) < BODY: return true
	for w in g.walls.get(c, []):
		if w.size() > 3 and foot < w[3] - WorldGenerator.UNDER_ROOM: continue  # under a bridge railing
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, w[0], w[1])) < w[2] + BODY: return true
	for o in g.obst.get(c, []):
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


func _mesh(prim: int, v: PackedVector3Array, c: PackedColorArray, idx := PackedInt32Array(), lods := {}, normals := PackedVector3Array(), uvs := PackedVector2Array()) -> ArrayMesh:  # normals: only the cars have them (world.gdshader)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if c.size(): a[Mesh.ARRAY_COLOR] = c
	if normals.size(): a[Mesh.ARRAY_NORMAL] = normals
	if uvs.size(): a[Mesh.ARRAY_TEX_UV] = uvs
	if idx.size(): a[Mesh.ARRAY_INDEX] = idx
	elif prim == Mesh.PRIMITIVE_TRIANGLES and v.size() < SHARED:
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		a = st.commit_to_arrays()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(prim, a, [], lods)
	return am


const PATCH := 40  # the fjäll's measured ground is drawn in patches this many cells a side (240 m at 6 m), like _cut's 256 m tiles
const PATCH_LODS := [2, 4]  # each patch's coarser copies: blocks this many cells a side drawn as one quad where none of their cells is shaped

# The fjäll's measured ground (generator ground, as _meet_far left it) in patches, each one indexed mesh whose surface carries coarser
# index lists: Godot's mesh LOD picks, per patch and frame, the coarsest copy whose height error stays under the viewport's
# mesh_lod_threshold (1 px) at that distance, focal length and resolution, so a long lens keeps the detail it can resolve. One mesh per
# patch: the sun's shadow uses the same one. Shaped cells (water, paths, bridges) and every patch's edge keep all their points in every
# copy, so neighbours at different levels meet without a crack (tests/test_fjall_lod.gd). Plain work, also on a thread.
static func _patches(m: Dictionary, T: Terrain, half: float) -> Array:  # [verts, cols, index, lods] per patch
	var v: PackedVector3Array = m.verts
	var c: PackedColorArray = m.cols
	var st := T.step
	var n := T.n
	var c0 := roundi((-half - T.x0) / st)  # the tile's first cell: the grid reaches past the tile
	var nc := roundi((half - T.x0) / st) - c0
	var np := ceili(float(nc) / PATCH)
	var gp := PackedVector3Array()  # the grid's points as the plain cells draw them, and their colours
	var gc := PackedColorArray()
	gp.resize(n * n)
	gc.resize(n * n)
	for k in n * n: gp[k] = Vector3(T.x0 + (k % n) * st, T.h[k], T.x0 + (k / n) * st)  # a point no plain cell draws is not drawn either
	var plain := PackedByteArray()
	plain.resize(n * n)
	var shaped := []  # per patch: shaped cell -> the first vertex of each of its triangles
	for p in np * np: shaped.append({})
	for i in range(0, v.size(), 3):
		var q := (v[i] + v[i + 1] + v[i + 2]) / 3
		var cell := Vector2i(floori((q.x - T.x0) / st), floori((q.z - T.x0) / st))
		if T.fine.has(cell):
			var d: Dictionary = shaped[((cell.y - c0) / PATCH) * np + (cell.x - c0) / PATCH]
			if not d.has(cell): d[cell] = []
			d[cell].append(i)
			continue
		plain[cell.y * n + cell.x] = 1
		for j in 3:
			var k := roundi((v[i + j].z - T.x0) / st) * n + roundi((v[i + j].x - T.x0) / st)
			gp[k] = v[i + j]
			gc[k] = c[i + j]
	var out := []
	for pj in np:
		for pi in np:
			var a0 := c0 + pi * PATCH
			var b0 := c0 + pj * PATCH
			var w := mini(PATCH, c0 + nc - a0)
			var h := mini(PATCH, c0 + nc - b0)
			var R := w + 1  # the patch's own grid points come first, row by row; its shaped cells' triangles after them
			var pv := PackedVector3Array()
			var pc := PackedColorArray()
			for b in h + 1:
				for a in w + 1:
					pv.append(gp[(b0 + b) * n + a0 + a])
					pc.append(gc[(b0 + b) * n + a0 + a])
			var runs := {}  # local shaped cell -> Vector2i(first vertex, count)
			var d: Dictionary = shaped[pj * np + pi]
			for cell: Vector2i in d:
				var from := pv.size()
				for i: int in d[cell]:
					pv.append_array(v.slice(i, i + 3))
					pc.append_array(c.slice(i, i + 3))
				runs[cell - Vector2i(a0, b0)] = Vector2i(from, pv.size() - from)
			var cell_idx := func(a: int, b: int, into: PackedInt32Array) -> void:  # a cell as built: two triangles, or its shaped ones
				if plain[(b0 + b) * n + a0 + a]:
					var q := b * R + a
					into.append_array([q, q + 1, q + R + 1, q, q + R + 1, q + R])
				elif runs.has(Vector2i(a, b)):
					var r: Vector2i = runs[Vector2i(a, b)]
					for k in r.y: into.append(r.x + k)
			var idx := PackedInt32Array()
			for b in h:
				for a in w: cell_idx.call(a, b, idx)
			var lods := {}
			var key := 0.0
			for B: int in PATCH_LODS:
				var bw := w / B
				var bh := h / B
				var coarse := PackedByteArray()
				coarse.resize(bw * bh)
				var any := false
				for bj in bh:
					for bi in bw:
						var ok := 1
						for b in range(bj * B, bj * B + B):
							for a in range(bi * B, bi * B + B): ok &= plain[(b0 + b) * n + a0 + a]
						coarse[bj * bw + bi] = ok
						any = any or ok == 1
				if not any: break
				var li := PackedInt32Array()
				var err := 0.0
				for b in h:
					for a in w:
						var bi := a / B
						var bj := b / B
						if bi >= bw or bj >= bh or not coarse[bj * bw + bi]:
							cell_idx.call(a, b, li)
							continue
						if a % B or b % B: continue  # the block is drawn from its first cell
						var q00 := b * R + a
						var y := [pv[q00].y, pv[q00 + B].y, pv[q00 + B * R].y, pv[q00 + B * R + B].y]  # the error against the block's two triangles: a fan
						# round its middle (below) goes through more of the ground's own points and is usually nearer
						for s in B + 1:
							for r in B + 1: err = maxf(err, absf(pv[q00 + s * R + r].y - Terrain._tri(y[0], y[1], y[2], y[3], float(r) / B, float(s) / B)))
						# a side keeps every point where the neighbour is not this coarse block size or is another patch
						var sides := [bj == 0 or not coarse[(bj - 1) * bw + bi], bi + 1 >= bw or not coarse[bj * bw + bi + 1],
							bj + 1 >= bh or not coarse[(bj + 1) * bw + bi], bi == 0 or not coarse[bj * bw + bi - 1]]
						if not sides.has(true):
							li.append_array([q00, q00 + B, q00 + B * R + B, q00, q00 + B * R + B, q00 + B * R])
							continue
						var ring := PackedInt32Array()  # round the block, the way the cells' triangles turn, from its first corner
						for s in (B if sides[0] else 1): ring.append(q00 + s)
						for s in (B if sides[1] else 1): ring.append(q00 + B + s * R)
						for s in (B if sides[2] else 1): ring.append(q00 + B * R + B - s)
						for s in (B if sides[3] else 1): ring.append(q00 + (B - s) * R)
						var mid := q00 + B / 2 * R + B / 2
						for k in ring.size(): li.append_array([mid, ring[k], ring[(k + 1) % ring.size()]])
				key = maxf(err, key + .001)  # the engine's lod key: the copy's largest height error in metres, rising level to level
				lods[key] = li
			out.append([pv, pc, idx, lods])
	return out


func _tiles(prim: int, v: PackedVector3Array, c: PackedColorArray) -> Array[ArrayMesh]:  # the mesh cut into tiles, each primitive by its first vertex
	var out: Array[ArrayMesh] = []
	for piece in _cut(prim, v, c): out.append(_mesh(prim, piece[0], piece[1]))
	return out


static func _cut(prim: int, v: PackedVector3Array, c: PackedColorArray, nr := PackedVector3Array(), uv := PackedVector2Array()) -> Array:  # [verts, colours] per tile (and [no index, no lods, normals, water] where a ditch gave it some): plain work, also on a thread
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
	var out := []
	for t in runs:
		var tv := PackedVector3Array()
		var tc := PackedColorArray()
		var tn := PackedVector3Array()
		var tu := PackedVector2Array()
		for r: Vector2i in runs[t]:
			tv.append_array(v.slice(r.x, r.y))
			if c.size(): tc.append_array(c.slice(r.x, r.y))
			if nr.size():
				tn.append_array(nr.slice(r.x, r.y))
				tu.append_array(uv.slice(r.x, r.y))
		out.append([tv, tc])
		if not tn.is_empty() and tn.count(Vector3.ZERO) < tn.size():
			for i in tn.size(): if tn[i] == Vector3.ZERO: tn[i] = Vector3.DOWN  # no direction to store; the ground never faces down (world.gdshader)
			out[-1].append_array([PackedInt32Array(), {}, tn, tu])
	return out


func add_mesh(am: ArrayMesh, mat: ShaderMaterial, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	if mat.get_shader_parameter("cls") == WorldGenerator.WIN: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the sun shines in
	if far > 0.0:  # furniture and inner walls: only near
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if mat.get_shader_parameter("cls") == WorldGenerator.SNOWBANK:
		mi.add_to_group("snowbanks")
		mi.visible = snowy
	into.add_child(mi)
	return mi


func show_finches(on: bool, me: Vector3, all: bool) -> void:  # the bullfinches come and go with season and hour (Discoveries.finches_out), where you cannot see it; all: at once, after a rest
	finches = on
	for mi: MultiMeshInstance3D in root.get_tree().get_nodes_in_group("domherrar"):
		if mi.visible != on and (all or (mi.global_transform * mi.custom_aabb).grow(90.0).has_point(root.global_transform * me) == false): mi.visible = on


func finch_spots() -> Array:  # where each one that is out sits
	var out := []
	for mi: MultiMeshInstance3D in root.get_tree().get_nodes_in_group("domherrar") if finches else []:
		if mi.visible: for j in mi.multimesh.instance_count: out.append(root.global_transform.affine_inverse() * mi.global_transform * mi.multimesh.get_instance_transform(j))
	return out


func show_snow(on: bool) -> void:  # the banks lie under the ground without snow (world.gdshader sinks them below g_snow .1): not drawn then
	if on == snowy: return
	snowy = on
	root.get_tree().call_group("snowbanks", "set_visible", on)


func show_yule(on: bool) -> void:  # the Christmas lights (Yule): not drawn at all outside their season
	if on == festive: return
	festive = on
	root.get_tree().call_group("yule", "set_visible", on)


func apply_lighting(atm: Atmosphere, fx: bool) -> bool:  # lamps, tail lights and lit windows follow the look; true when the lit windows were refiltered
	for s in lamp_lights:
		s.visible = atm.lit and fx
		s.light_energy = atm.lamp_i
	tails_lit = atm.lit
	tails_sent = []  # sent afresh by the next update_near
	var refiltered := false
	var wk: float = roundf(atm.win * 50) / 50 if atm.lit else -1.0
	var yk := atm.yule_now if atm.lit else Vector2.ZERO
	var shops := atm.lit and atm.shops_lit()
	if wk != win_key or yk != yule_key or shops != shop_key:
		shop_key = shops
		win_key = wk
		yule_key = yk
		lit_windows.clear()
		if shops: lit_windows.append_array(shop_windows)
		lit_cells.clear()
		for w in windows: if w[2] < atm.win and atm.lit: lit_windows.append(Vector4(w[0].x, w[0].y, w[0].z, w[1]))
		for q in glows: if q[1] < yk.x and fposmod(q[1] * 7.13 + .31, 1.0) < yk.y: lit_windows.append(Vector4(q[0].x, q[0].y, q[0].z, q[2]))  # the same rule as world.gdshader's bulbs
		for w in lit_windows: _bin(lit_cells, Rect2(w.x, w.z, 0, 0), LIT_CELL, w)
		refiltered = true
	for o in tail_lights: o.visible = atm.lit and fx
	return refiltered


func _near_signs(me: Vector3) -> void:  # shortcut: sorts all of a place's signs, some hundred, six times a second; bin them like the windows when a place has thousands
	var near := signs.filter(func(q: Array) -> bool: return q[0].distance_squared_to(me) < 14400.0)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(me) / a[3] < b[0].distance_squared_to(me) / b[3])
	var at: Array[Vector4] = []
	var how: Array[Vector4] = []
	for i in 12:  # world.gdshader SG
		var q: Array = near[i] if i < near.size() else [Vector3.ZERO, 0.0, Color.BLACK, 0.0]
		at.append(Vector4(q[0].x, q[0].y, q[0].z, q[1]))
		how.append(Vector4(q[2].r, q[2].g, q[2].b, q[3]))
	for m in world_mats:
		m.set_shader_parameter("SN", mini(near.size(), 12))
		m.set_shader_parameter("SG", at)
		m.set_shader_parameter("SH", how)
	var station := signs.filter(func(q: Array) -> bool: return not q[4].is_empty() and q[0].distance_squared_to(me) < 90000.0)
	station.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(me) < b[0].distance_squared_to(me))
	post.set_shader_parameter("pump", Vector4(station[0][5].x, station[0][5].y, station[0][5].z, 1.0) if station else Vector4.ZERO)
	if station:
		post.set_shader_parameter("pump_col", Vector3(station[0][2].r, station[0][2].g, station[0][2].b) / 3.2)
		post.set_shader_parameter("PL", PackedVector3Array(station[0][4]))


func update_near(me: Vector3, frame_n: int) -> void:  # the nearest lamps and lit windows go to the shaders
	var nl := near_lamps(me)
	if not is_same(nl, lamps_sent):  # the same lamps as last frame: the shaders have them
		lamps_sent = nl
		var near: Array[Vector3] = []
		for i in NL: near.append(nl[i] if i < nl.size() else Vector3(0, -1, 0))
		post.set_shader_parameter("L", near)
		for m in world_mats: m.set_shader_parameter("L", near)
	var tl: Array[Vector3] = []  # the nearest lit tail lamps, parked or moving: a red glow on the ground behind, a halo, a streak on a wet road
	if tails_lit:
		var all: Array[Vector3] = dyn_tails.duplicate()
		all.append_array(tails)
		if all.size() > NT: all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(me) < b.distance_squared_to(me))
		tl = all.slice(0, NT)
	while tl.size() < NT: tl.append(Vector3(0, -1, 0))
	if tl != tails_sent:  # parked only: the same every frame
		tails_sent = tl
		post.set_shader_parameter("TL", tl)
		for m in world_mats: m.set_shader_parameter("TL", tl)
	if dyn_boards != boards_sent:
		boards_sent = dyn_boards
		var bd: Array[Vector3] = []
		var bw: Array[Vector3] = []
		for i in 8:  # post.gdshader NB
			bd.append(dyn_boards[i][0] if i < dyn_boards.size() else Vector3(0, -1e4, 0))
			bw.append(dyn_boards[i][1] if i < dyn_boards.size() else Vector3.ZERO)
		post.set_shader_parameter("BD", bd)
		post.set_shader_parameter("BW", bw)
	var hp: Array[Vector3] = []  # the two nearest cars, a cone from each headlamp
	var hd: Array[Vector3] = []
	for i in 4:
		var lamp = dyn_beams[i / 2][i % 2] if i / 2 < dyn_beams.size() else null
		hp.append(lamp[0] if lamp else Vector3(0, -1, 0))
		hd.append(lamp[1] if lamp else Vector3(0, 0, 1))
	if [hp, hd] != beams_sent:  # none by day: nothing to send to every material each frame
		beams_sent = [hp, hd]
		for m in world_mats:
			m.set_shader_parameter("HP", hp)
			m.set_shader_parameter("HD", hd)
	if frame_n % 10 == 0:  # the nearest lit windows; thousands of them, so pre-filtered and not every frame
		_near_signs(me)
		var cand := near_windows(me)
		cand.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x - me.x, a.z - me.z).length_squared() < Vector2(b.x - me.x, b.z - me.z).length_squared())
		var wn: Array[Vector4] = []
		if fire.y > -999.0: cand.push_front(fire)
		for i in NW: wn.append(cand[i] if i < cand.size() else Vector4(0, -1000, 0, 0))
		for m in world_mats: m.set_shader_parameter("WN", wn)
