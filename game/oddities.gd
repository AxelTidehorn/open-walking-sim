# Three small things nobody tells you about (build 45, Experiment): a cat that looks out of a window and follows you with its eyes, a lost
# mitten put up on a fence post, and a garden gnome that is never where you left it. Nothing counts them, names them or notes them down.
# Each picks its spot by hash of place and date, one per CELL at most, so it is still there if you walk back.
extends RefCounted

const Wildlife := preload("res://world/town/wildlife.gd")
const Shape := preload("res://world/town/shape.gd")
const CELL := 200.0
const KEEP := 60.0  # nearer than this a thing stays where it is
const WOOL := ["b8322c", "3a5a8c", "c89a3c", "4a7050"]

var world: WorldView
var cat := Node3D.new()
var cat_head: Node3D
var cat_eyes: Node3D  # what is left of it in a dark window
var cat_lit := 0.0  # its window's lit share
var cat_coats := {}  # part -> its mesh in a dark room and in a lit one
var wool: Material
var gnome := Node3D.new()
var home := Vector3.INF  # the window the gnome's garden belongs to
var gnome_step := 0
var unseen := 0.0  # s since the gnome was last in view
var seen := false  # since it last moved
var mitten := Node3D.new()
var keys := {}  # what each was last picked for
var t := 0.0
var wait := 0.0
var turn := 0


func _init(view: WorldView) -> void:
	world = view
	for n: Node3D in [cat, gnome, mitten]:
		n.visible = false
		view.root.add_child(n)
	var g := Shape.new()
	g.box("3a3330", Vector3(-.05, .03, .02), Vector3(.075, .06, .13))
	g.box("3a3330", Vector3(.05, .03, .02), Vector3(.075, .06, .13))
	g.drum("5c6a78", Vector3(0, .15, 0), .115, .2, .08)
	g.oval("d8a888", Vector3(0, .275, .02), Vector3(.07, .06, .065))
	g.oval("ece8dc", Vector3(0, .215, .065), Vector3(.072, .09, .045))  # the beard
	g.oval("d08a70", Vector3(0, .275, .088), Vector3.ONE * .02)
	g.drum("b03028", Vector3(0, .4, 0), .085, .2, .005)
	wool = world.material(WorldGenerator.SOLID, false, false)
	_show(g.parts, gnome, wool)
	var a := Wildlife.new()
	a.mammal("katt")
	_show(a.parts, cat, world.material(WorldGenerator.INTERIOR, false, false))
	for key in a.parts:
		var lamp := PackedColorArray(Array(a.parts[key].c).map(func(c: Color) -> Color: return WorldGenerator._lamp(c, 0.0)))
		cat_coats[key] = [cat.get_node(key).mesh, world._mesh(Mesh.PRIMITIVE_TRIANGLES, a.parts[key].v, lamp)]
	cat_head = cat.get_node("head")
	cat_eyes = Node3D.new()
	cat_head.add_child(cat_eyes)
	var e := Shape.new()
	for i in [-1, 1]: e.oval("d8e07a", Vector3(.041 * i, .051, .098), Vector3.ONE * .011, 0.0, true)
	_show(e.parts, cat_eyes, world.material(17, false, false))


static func pick(points: Array, salt: int, share: float, eye: Vector3) -> Array:  # in the cells round eye, at most one of the points in each cell, and none in most cells: [Vector3 or a window]
	var best := {}
	var near := Rect2(Vector2(floorf(eye.x / CELL) - 1.0, floorf(eye.z / CELL) - 1.0) * CELL, Vector2.ONE * 3.0 * CELL)
	for p in points:
		var at: Vector3 = p[0] if p is Array else p
		if not near.has_point(Vector2(at.x, at.z)): continue
		var c := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		var h := WorldGenerator._hash(at.x, at.z, salt)
		if not best.has(c) or h < best[c][0]: best[c] = [h, p]
	var out := []
	for c: Vector2i in best:
		if WorldGenerator._hash(c.x + .5, c.y + .5, salt + 1) < share: out.append(best[c][1])
	return out


func tick(dt: float, cam: Camera3D, day: int, hour: float, win: float, lit: bool) -> void:
	t += dt
	wait -= dt
	var eye := cam.position
	if wait <= 0.0:
		wait = .2
		turn = (turn + 1) % 3
		var here := [Vector2i(floori(eye.x / CELL), floori(eye.z / CELL)), world.windows.size()]
		var all := keys.is_empty()  # a new place: all at once, behind its loading; after that one a time, so no frame carries it all
		if all or turn == 0: _cat(eye, here + [day, int(hour / 6.0)])
		if all or turn == 1: _mitten(eye, here + [day])
		if all or turn == 2: _gnome(eye, here)
	if cat.visible:
		var l := cat.to_local(cam.global_position)
		var near := l.length() < 25.0
		var yaw := clampf(atan2(l.x, l.z), -1.25, 1.25) if near else .6 * sin(t * .3)
		cat_head.rotation.y = lerp_angle(cat_head.rotation.y, yaw, minf(dt * 2.5, 1.0))
		cat_eyes.visible = lit and cat_lit >= win
		for key in cat_coats: cat.get_node(key).mesh = cat_coats[key][int(lit and cat_lit < win)]
	if gnome.visible:  # it moves when you have looked away for a while, and only then
		if cam.is_position_in_frustum(gnome.global_position + Vector3.UP * .3):
			unseen = 0.0
			seen = seen or eye.distance_to(gnome.position) < 30.0
		else:
			unseen += dt
			if seen and unseen > 20.0: _move_gnome(eye, cam)


func _near(spots: Array, eye: Vector3, first: bool) -> Variant:  # the nearest one far enough off not to appear before your eyes
	var best: Variant = null
	var d := 1.5 * CELL
	for p in spots:
		var at: Vector3 = p[0] if p is Array else p
		var e := at.distance_to(eye)
		if e < d and (first or e > KEEP):
			d = e
			best = p
	return best


func _due(id: String, node: Node3D, eye: Vector3, key: Array) -> bool:  # time to pick a new spot
	if keys.get(id) == key or (node.visible and node.position.distance_to(eye) < KEEP): return false
	return true


func _cat(eye: Vector3, key: Array) -> void:
	if not _due("cat", cat, eye, key): return
	var w: Variant = _near(pick(world.windows.filter(func(q: Array) -> bool: return q.size() > 3 and q[3]), 700 + key[2] * 4 + key[3], .5, eye), eye, not keys.has("cat"))
	keys.cat = key
	cat.visible = w != null
	if w == null: return
	var out := Vector3(cos(w[1]), 0, sin(w[1]))
	var side := .17 if WorldGenerator._hash(w[0].x, w[0].z, 703) < .5 else -.17  # beside the glazing bar
	cat.position = w[0] - out * .27 + out.cross(Vector3.UP) * side - Vector3.UP * .6
	cat.rotation.y = atan2(out.x, out.z)
	cat_lit = w[2]


func _mitten(eye: Vector3, key: Array) -> void:
	if not _due("mitten", mitten, eye, key): return
	var day: int = key[2]
	var on := day >= 305 or day <= 110
	var p: Variant = _near(pick(world.posts, 720 + day, .4, eye), eye, not keys.has("mitten")) if on else null
	keys.mitten = key
	mitten.visible = p != null
	if p == null: return
	mitten.position = p
	mitten.rotation.y = TAU * WorldGenerator._hash(p.x, p.z, 721)
	for c in mitten.get_children(): c.free()
	var col: String = WOOL[int(WorldGenerator._hash(floorf(p.x / CELL), floorf(p.z / CELL), 722) * WOOL.size())]
	var m := Shape.new()
	m.drum("e8e2d4", Vector3(0, -.03, 0), .07, .05)  # the cuff, down over the post whichever way it is turned
	m.drum(col, Vector3(0, .035, 0), .056, .08, .05)
	m.oval(col, Vector3(0, .09, 0), Vector3(.055, .075, .036))
	m.oval(col, Vector3(.068, .055, 0), Vector3(.021, .045, .022), 0.0, true)
	if day >= 60 and day <= 110:  # by spring someone has found the other: it hangs down the front
		var b: Dictionary = m.parts.body
		b.v.append_array(Transform3D(Basis(Vector3.BACK, PI + .15) * Basis.from_scale(Vector3(1, 1, .5)), Vector3(0, -.09, .08)) * b.v)
		b.c.append_array(b.c.duplicate())
	_show(m.parts, mitten, wool)


func _gnome(eye: Vector3, key: Array) -> void:
	if not _due("gnome", gnome, eye, key): return
	var p: Variant = _near(pick(world.posts, 740, .5, eye), eye, not keys.has("gnome"))  # a garden with a picket fence
	keys.gnome = key
	var w: Variant = null
	var d := 18.0
	for q in world.windows if p != null else []:
		if q[0].distance_to(p) < d:
			d = q[0].distance_to(p)
			w = q
	if w != null and home == w[0]: return
	home = w[0] if w != null else Vector3.INF
	gnome.visible = false
	if w != null: _move_gnome(eye, null)


func _move_gnome(eye: Vector3, cam: Camera3D) -> void:  # to another spot under the same house's windows, out of view, with its face to you
	var spots := []
	for w in world.windows:
		if w[0].distance_to(home) > 14.0: continue
		var out := Vector3(cos(w[1]), 0, sin(w[1]))
		var p: Vector3 = w[0] + out * (1.0 + 1.6 * WorldGenerator._hash(w[0].x, w[0].z, 741)) + out.cross(Vector3.UP) * .9
		if world.ground_kind(p.x, p.z) != "grass" or world.blocked(p.x, p.z): continue
		p.y = world.height(p.x, p.z)
		if absf(p.y - w[0].y) > 3.0 or p.distance_to(gnome.position) < 1.0: continue
		if cam == null or not cam.is_position_in_frustum(p + cam.global_position - cam.position + Vector3.UP * .3): spots.append(p)
	if spots.is_empty(): return
	gnome_step += 1
	gnome.position = spots[int(WorldGenerator._hash(home.x + gnome_step, home.z, 742) * spots.size())]
	gnome.rotation.y = atan2(eye.x - gnome.position.x, eye.z - gnome.position.z)
	gnome.visible = true
	seen = false
	unseen = 0.0


func _show(parts: Dictionary, into: Node3D, mat: Material) -> void:
	for key in parts:
		if parts[key].v.is_empty(): continue
		var mi := MeshInstance3D.new()
		mi.name = key
		mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, parts[key].v, parts[key].c)
		mi.material_override = mat
		mi.position = parts[key].pivot
		mi.visibility_range_end = 45.0
		into.add_child(mi)
