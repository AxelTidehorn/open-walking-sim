# The map you take out (M, or the Karta button): a sheet of paper held in the hand, drawn once from the place's own data when it is
# built: land cover (NMD), contours from the measured ground, water, the ways, the buildings and the huts' names. On the fjäll it is
# drawn like a mountain map (brown 20 m contours, red trail, the bare ground shown); elsewhere like an ordinary town and terrain map.
# North is up; the dot is you, the paper moves to keep you on it. On the road between Moheda and Vrigstad the country round it is there too, roughly
# (data/road_map.json), and M once more turns to the sheet that shows how the roads go. Status: Experiment.
class_name Map
extends Control

const SPAN := 1600.0  # metres across the paper (about 1:50 000 on a tablet held at arm's length)
const WIDE := 8  # times as far across, on the road's own sheet
var open := false
var wide := false  # that sheet
var far := {}  # what is on it, and under the squares on the other: {cover: [texture, Rect2], ways: [class, points], refs}
var fjall := false
var centre := Vector2.ZERO  # the world point at the paper's middle; it moves when you near the edge
var you := Vector3.ZERO  # x, z, yaw
var car := Vector2.INF  # where yours stands (car.gd)
var bob := 0.0
var paper: Control
var sheet: Node2D
var pen: Node2D  # over the sheet, so that a few new metres do not redraw all of it
var inked := PackedVector2Array()  # the marked trail as far as it is walked (trails.gd), pairs of points
var top: Control
var k := 1.0  # pixels per metre
var covers := []  # [ImageTexture, Rect2]
var minor := PackedVector2Array()  # contour segments, pairs of points
var index := PackedVector2Array()  # every fifth contour, heavier
var lakes := []  # PackedVector2Array
var isles := []  # islands in the lakes
var shores := []
var streams := []  # [PackedVector2Array, half width]
var ways := []  # [class, PackedVector2Array]
var houses := []  # PackedVector2Array, or an outline where it does not triangulate: [PackedVector2Array]
var rails := []
var names := []  # [text, Vector2, size]
var refs := []  # [a road's number, Vector2]

# NMD classes: fjäll paper white with the bare ground grey and the bogs blue; elsewhere the forest green, fields yellow, towns tan
const FJALL_COVER := {200: "#d9e8e6", 411: "#e3e0d8", 61: "#a8d0e8"}
const TOWN_COVER := {3: "#f3e6a6", 51: "#e7d8c8", 52: "#e7d8c8", 53: "#e7d8c8", 61: "#a8d0e8", 200: "#d4e6e2"}
const PAPER := Color("#f6f3ea")
const RANK := ["rail", "unclassified", "tertiary", "secondary", "primary", "trunk", "motorway"]


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	paper = Control.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW  # the sheet is cut to the paper however the hand tilts it
	paper.draw.connect(func() -> void: paper.draw_rect(Rect2(Vector2.ZERO, paper.size), PAPER))
	add_child(paper)
	sheet = Node2D.new()
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # the land cover smooth, not in 10 m blocks (the project draws nearest)
	sheet.draw.connect(_draw_sheet)
	paper.add_child(sheet)
	pen = Node2D.new()
	pen.draw.connect(func() -> void: if inked.size(): pen.draw_multiline(inked, Color("#7d1712"), 3.6 / k))
	sheet.add_child(pen)
	top = Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.draw.connect(_draw_top)
	paper.add_child(top)
	resized.connect(_layout)


func setup(world: WorldView, is_fjall: bool) -> void:
	fjall = is_fjall
	avail = world.avail
	_exit_tree()
	for a in [covers, lakes, isles, shores, streams, ways, houses, rails, names, refs]: a.clear()
	minor = PackedVector2Array()
	index = PackedVector2Array()
	drawn.clear()
	far = {}
	wide = false
	var along := Areas.names(world.place)
	for n: String in along: names.append([n, along[n], 22])
	if along:
		var o: Vector2 = along.Moheda
		_job(func() -> Dictionary: return {far = _country(o)})
	for t in world.tiles:
		drawn[t.o] = true
		_lay(_survey(t))
	_layout()


var avail := {}  # WorldView.avail: the squares of map there are
var drawn := {}  # the tiles on the paper, by centre: a tile loaded while walking is added, and stays on it when it is dropped
var jobs := []  # tiles being surveyed: {id: the task, got}


func add_tile(t: Dictionary) -> void:  # one that came in on the way: surveyed on a thread (100-200 ms) and laid on the paper in tick
	if drawn.has(t.o): return
	drawn[t.o] = true
	_job(_survey.bind(t))


func _job(what: Callable) -> void:
	var job := {id = -1, got = {}}  # both there from the start: the thread writes to it too
	job.id = WorkerThreadPool.add_task(func() -> void: job.got = what.call())
	jobs.append(job)


func turn() -> void:  # M: take it out, turn to the road's sheet if there is one, put it away
	wide = open and not wide and not far.is_empty()
	open = not open or wide
	centre = Vector2(you.x, you.y)
	_layout()


func _country(o: Vector2) -> Dictionary:  # the country round the road, whose metres have their zero at o; on a thread
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/road_map.json"))
	var raw := Marshalls.base64_to_raw(D.cover.z)
	D.cover.c = raw.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)  # however large: with a limit of 1 MB the sheet had no woods or lakes from build 95, when it outgrew that
	var G := {cover = _cover(D.cover, o), ways = [], refs = []}
	for w in D.ways:
		var p := _moved(WorldGenerator.pts(w[2]), o)
		G.ways.append([w[0], p])
		var mid := p[p.size() / 2]
		if w[1].is_valid_int() and G.refs.all(func(q: Array) -> bool: return q[0] != w[1] or q[1].distance_to(mid) > 4000.0): G.refs.append([w[1], mid])
	G.ways.sort_custom(func(a: Array, b: Array) -> bool: return RANK.find(a[0]) < RANK.find(b[0]))  # the big roads on top
	return G


func _exit_tree() -> void:
	for job in jobs: WorkerThreadPool.wait_for_task_completion(job.id)
	jobs.clear()


func _survey(t: Dictionary) -> Dictionary:  # what of a tile goes on the paper, in the world's metres; also on a thread
	var G := {lakes = [], isles = [], shores = [], streams = [], ways = [], houses = [], rails = [], names = [], refs = []}
	var o: Vector2 = t.o
	var g: WorldGenerator = t.gen
	var T: Terrain = g.terrain
	var M: Dictionary = t.map
	if not g.cover.is_empty(): G.cover = _cover(g.cover, o)
	var every := 20.0 if fjall else 5.0
	var c := contours(T.h, T.n, T.x0, T.step, M.base, every, t.half)
	G.minor = PackedVector2Array()
	G.index = PackedVector2Array()
	for n in c[1].size():
		var into: PackedVector2Array = G.index if is_zero_approx(fmod(c[1][n], every * 5)) else G.minor
		into.append(c[0][n * 2] + o)
		into.append(c[0][n * 2 + 1] + o)
	var box := Rect2(-1e4, -1e4, 2e4, 2e4)  # what lies past a side where the next tile goes on is the next tile's to draw
	if avail.size() > 1: box = Rect2(-t.half, -t.half, t.half * 2.0, t.half * 2.0)
	var edge := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	var inside := func(line: PackedVector2Array) -> Array: return Geometry2D.intersect_polyline_with_polygon(line, edge).map(func(q: PackedVector2Array) -> PackedVector2Array: return _moved(q, o))
	for wp in T.wpolys:
		for q in Geometry2D.intersect_polygons(wp[0], edge): G.lakes.append(_moved(q, o))
		G.shores.append_array(inside.call(wp[0] + PackedVector2Array([wp[0][0]])))
	for wp in T.isles:
		G.isles.append(_moved(wp[0], o))
		G.shores.append(_moved(wp[0] + PackedVector2Array([wp[0][0]]), o))
	for L in T.water_lines: for q in inside.call(L[0]): G.streams.append([q, L[1]])
	for e in M.r:
		var p := WorldGenerator.pts(e[1])
		for q in inside.call(p): G.ways.append(["primary" if M.main.has(p[0]) else e[0], q])
	for e in M.b:
		var p := WorldGenerator.pts(e[1])
		if p.is_empty() or not box.has_point(p[0]): continue
		p = _moved(p, o)
		if p.size() > 1 and p[0] == p[p.size() - 1]: p.remove_at(p.size() - 1)
		if p.size() >= 3: G.houses.append(p if Geometry2D.triangulate_polygon(p).size() else [p])
	for q in M.refs: G.refs.append([q[0], Vector2(q[1], q[2]) + o])
	for raw in M.rail: G.rails.append_array(inside.call(WorldGenerator.pts(raw)))
	for q in M.poi: if q[0] == "alpine_hut" and q[1] != "": G.names.append([q[1], Vector2(q[2], q[3]) + o, 13])
	return G


func _lay(G: Dictionary) -> void:
	if G.has("far"):
		far = G.far
		far.cover[0] = ImageTexture.create_from_image(far.cover[0])
		sheet.queue_redraw()
		return
	if G.has("cover"): covers.append([ImageTexture.create_from_image(G.cover[0]), G.cover[1]])
	minor.append_array(G.minor)
	index.append_array(G.index)
	for a in [[lakes, G.lakes], [isles, G.isles], [shores, G.shores], [streams, G.streams], [ways, G.ways], [houses, G.houses], [rails, G.rails], [names, G.names], [refs, G.refs]]: a[0].append_array(a[1])
	sheet.queue_redraw()


func ink(p: PackedVector2Array) -> void:
	if p == inked: return
	inked = p
	pen.queue_redraw()


static func _moved(p: PackedVector2Array, o: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in p: out.append(q + o)
	return out


func _cover(C: Dictionary, o: Vector2) -> Array:  # the NMD grid as a small picture, smoothed when drawn large
	var cols := FJALL_COVER if fjall else TOWN_COVER
	var rows: int = C.c.size() / int(C.n)
	var img := Image.create(C.n, rows, false, Image.FORMAT_RGBA8)
	for j in rows:
		for i in C.n:
			var v: int = C.c[j * C.n + i]
			var col := Color(PAPER, 0)  # see-through, but paper-coloured so the smoothing below leaves no dark fringe
			if cols.has(v): col = Color(cols[v])
			elif not fjall and v >= 111 and v < 130: col = Color("#d3e5bc") if v < 120 else Color("#cde0c8")  # forest; on wet ground a little bluer
			img.set_pixel(i, j, col)
	var by := 2 if C.has("z0") else 4
	img.resize(C.n * by, rows * by, Image.INTERPOLATE_CUBIC)  # rounded patches, not 10 m blocks
	var s: float = C.step
	return [img, Rect2(Vector2(C.x0, C.get("z0", C.x0)) - Vector2(s, s) / 2 + o, Vector2(C.n, rows) * s)]


# Contours by marching squares over the measured grid (heights h above base, row j = z), every `every` metres above sea level, within
# `half` of the tile's centre so neighbouring tiles do not draw the seam twice. Returns [segment end points in pairs, each segment's level].
static func contours(h: PackedFloat32Array, n: int, x0: float, step: float, base: float, every: float, half: float) -> Array:
	var segs := PackedVector2Array()
	var lv := PackedFloat32Array()
	for j in n - 1:
		var z := x0 + j * step
		if absf(z + step / 2) > half: continue
		for i in n - 1:
			var x := x0 + i * step
			if absf(x + step / 2) > half: continue
			var k := j * n + i
			var a := h[k] + base  # corners: a (x, z), b (x+1, z), c (x+1, z+1), d (x, z+1)
			var b := h[k + 1] + base
			var c := h[k + n + 1] + base
			var d := h[k + n] + base
			var lo := minf(minf(a, b), minf(c, d))
			var hi := maxf(maxf(a, b), maxf(c, d))
			for m in range(ceili(lo / every), floori(hi / every) + 1):
				var L := m * every
				var pts := PackedVector2Array()  # where the level crosses the edges ab, bc, cd, da, in that order
				if (a >= L) != (b >= L): pts.append(Vector2(x + step * (L - a) / (b - a), z))
				if (b >= L) != (c >= L): pts.append(Vector2(x + step, z + step * (L - b) / (c - b)))
				if (c >= L) != (d >= L): pts.append(Vector2(x + step * (L - d) / (c - d), z + step))
				if (d >= L) != (a >= L): pts.append(Vector2(x, z + step * (L - a) / (d - a)))
				if pts.size() == 2:
					segs.append_array(pts)
					lv.append(L)
				elif pts.size() == 4:  # a saddle: pair the crossings by the middle's side
					var mid := (a + b + c + d) / 4 >= L
					segs.append_array([pts[0], pts[1 if mid == (a >= L) else 3], pts[2], pts[3 if mid == (a >= L) else 1]])
					lv.append(L)
					lv.append(L)
	return [segs, lv]


func _layout() -> void:
	var s := minf(size.y * .86, size.x * .62)
	paper.size = Vector2(s * .8, s)
	paper.pivot_offset = paper.size / 2
	paper.rotation = deg_to_rad(-2.5)
	k = paper.size.x / SPAN / (WIDE if wide else 1)
	sheet.scale = Vector2(k, k)
	sheet.queue_redraw()
	pen.queue_redraw()


func tick(show: bool, x: float, z: float, yaw: float, phase: float, speed: float) -> void:  # show: no camera to the eye, no menu
	for job in jobs.duplicate():
		if not WorkerThreadPool.is_task_completed(job.id): continue
		WorkerThreadPool.wait_for_task_completion(job.id)
		jobs.erase(job)
		_lay(job.got)
	visible = open and show
	if not visible: return
	you = Vector3(x, z, yaw)
	var half := paper.size / k / 2
	if absf(x - centre.x) > half.x * .7 or absf(z - centre.y) > half.y * .7: centre = Vector2(x, z)  # refolded round where you are
	bob = lerpf(bob, clampf(speed / 1.4, 0, 1), .1)
	paper.position = (size - paper.size) / 2 + Vector2(sin(phase * PI) * 2.0, absf(sin(phase * TAU)) * 5.0) * bob  # it sways with the steps
	if wide:  # the sheet ends where its land cover does
		var all: Rect2 = far.cover[1].grow_individual(-half.x, -half.y, -half.x, -half.y)
		centre = centre.clamp(all.position, all.end)
	sheet.position = paper.size / 2 - centre * k
	top.queue_redraw()


func _draw_sheet() -> void:  # in world metres; the node's scale makes them pixels. Widths under a pixel are given in pixels / k
	var px := 1.0 / k
	if far:
		sheet.draw_texture_rect(far.cover[0], far.cover[1], false)
		for w in far.ways: _way(w[0], w[1], px)
	if wide:
		_labels(far.refs, px)
		return
	for c in covers:
		if far: sheet.draw_rect(c[1], PAPER)
		sheet.draw_texture_rect(c[0], c[1], false)
	var brown := Color("#b8794a") if fjall else Color("#c89a6a")
	if minor.size(): sheet.draw_multiline(minor, brown)
	if index.size(): sheet.draw_multiline(index, brown.darkened(.15), 1.6 * px)
	var blue := Color("#2b7cb8")
	for p in lakes: if Geometry2D.triangulate_polygon(p).size(): sheet.draw_colored_polygon(p, Color("#a8d0e8"))
	for p in isles: if Geometry2D.triangulate_polygon(p).size(): sheet.draw_colored_polygon(p, PAPER)
	for p in shores: sheet.draw_polyline(p, blue, 1.0 * px)
	for s in streams: sheet.draw_polyline(s[0], blue, maxf(s[1] * 2, (2.2 if s[1] > 2 else 1.3) * px), true)
	for r in rails: _dashed(r, Color("#202020"), 2.0 * px, 0.0)
	for w in ways:
		var cls: String = w[0]
		var p: PackedVector2Array = w[1]
		if fjall: _dashed(p, Color("#d0322a"), 1.8 * px, 6.0 * px)  # the marked trail
		elif cls in ["path", "footway", "track", "cycleway", "bridleway"]: _dashed(p, Color("#3a3a3a"), 1.0 * px, 4.0 * px)
		else: _way(cls, p, px)
	for hp in houses:
		if hp is PackedVector2Array: sheet.draw_colored_polygon(hp, Color("#2a2622") if fjall else Color("#8a7a70"))
		else: sheet.draw_polyline(hp[0] + PackedVector2Array([hp[0][0]]), Color("#8a7a70"), 1.0 * px)
	_labels(refs, px)


func _way(cls: String, p: PackedVector2Array, px: float) -> void:
	if cls == "rail": _dashed(p, Color("#202020"), (1.2 if wide else 2.0) * px, 0.0); return
	var w := (4.0 if cls in ["motorway", "trunk", "primary", "secondary", "tertiary"] else 1.2 if wide else 3.0) * px
	sheet.draw_polyline(p, Color("#6a6a6a"), w + 1.4 * px, true)
	sheet.draw_polyline(p, Color("#e2664a") if cls in ["motorway", "trunk", "primary"] else Color("#f0a23a") if cls == "secondary" else Color("#f7e07a") if cls == "tertiary" else Color.WHITE, w, true)


func _labels(numbers: Array, px: float) -> void:
	var font := ThemeDB.fallback_font
	var taken := names.map(func(nm: Array) -> Rect2: return Rect2(nm[1] / px + Vector2(8, -6 - nm[2]), font.get_string_size(nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, nm[2])))
	for q in numbers:  # the number in a box on the road, where no name lies
		var w := font.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		if taken.any(func(r: Rect2) -> bool: return r.intersects(Rect2(q[1] / px - Vector2(w / 2 + 6, 10), Vector2(w + 12, 20)))): continue
		sheet.draw_set_transform(q[1], 0, Vector2(px, px))
		sheet.draw_rect(Rect2(-w / 2 - 4, -8, w + 8, 16), Color("#6a6a6a"))
		sheet.draw_rect(Rect2(-w / 2 - 3, -7, w + 6, 14), Color.WHITE)
		sheet.draw_string(font, Vector2(-w / 2, 4), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#1e1a16"))
	for nm in names:
		sheet.draw_set_transform(nm[1] + Vector2(8, -6) * px, 0, Vector2(px, px))
		if nm[2] > 13: sheet.draw_string_outline(font, Vector2.ZERO, nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, nm[2], 6, PAPER)  # over a town's houses
		sheet.draw_string(font, Vector2.ZERO, nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, nm[2], Color("#1e1a16"))
	sheet.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _dashed(p: PackedVector2Array, col: Color, w: float, dash: float) -> void:
	if dash <= 0.0: sheet.draw_polyline(p, col, w, true); return
	for i in p.size() - 1: sheet.draw_dashed_line(p[i], p[i + 1], col, w, dash, false)


func _draw_top() -> void:  # the folds, the paper's darker edge and the dot that is you
	var S := paper.size
	for f in [Vector2(S.x / 2, 0), Vector2(0, S.y / 3), Vector2(0, S.y * 2 / 3)]:
		var along := Vector2(0, S.y) if f.y == 0 else Vector2(S.x, 0)
		top.draw_line(f, f + along, Color(0, 0, 0, .07), 2.0)
		top.draw_line(f + Vector2(1, 1), f + along + Vector2(1, 1), Color(1, 1, 1, .25), 1.0)
	for i in 6: top.draw_rect(Rect2(Vector2(i, i), S - Vector2(i, i) * 2), Color(.35, .3, .2, .05), false, 1.0)
	# A printed scale on the map margin follows the actual pixels per metre.
	var origin := Vector2(12, S.y - 14)
	var bar := (2000.0 if wide else 250.0) * k
	var ink := Color("#34382f")
	top.draw_rect(Rect2(origin - Vector2(5, 23), Vector2(maxf(bar, 42) + 10, 31)), PAPER)
	top.draw_string(ThemeDB.fallback_font, origin - Vector2(0, 5), "2 km" if wide else "250 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
	top.draw_rect(Rect2(origin, Vector2(bar, 4)), ink, false, 1)
	top.draw_rect(Rect2(origin, Vector2(bar * .5, 4)), ink)
	if car.is_finite():  # a square; at the paper's edge towards it when it is off the sheet
		var at := (S / 2 + (car - centre) * k).clamp(Vector2(10, 10), S - Vector2(10, 10))
		for r: Array in [[6, Color.WHITE], [4, Color("#1f4e8c")]]: top.draw_rect(Rect2(at - Vector2(r[0], r[0]), Vector2(r[0], r[0]) * 2), r[1])
	var p := S / 2 + (Vector2(you.x, you.y) - centre) * k
	var f := Vector2(-sin(you.z), -cos(you.z))  # where you face: north is up
	top.draw_colored_polygon(PackedVector2Array([p + f * 14, p + f.orthogonal() * 5, p - f.orthogonal() * 5]), Color("#c0201a"))
	top.draw_circle(p, 5.5, Color("#c0201a"))
	top.draw_circle(p, 2.5, Color.WHITE)
