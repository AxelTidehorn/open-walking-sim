extends Control
# The map editor (D-013, Experiment): the place from above, a house picked with a tap, and what to change about it. The picked house's door, the
# way into its plot and the plot's corners are dragged on the map; they and the fences round it are the generator's own (WorldGenerator.outline). It reads the map data and
# writes only the place's file of edits (world/edits.gd); the place itself is built with them the next time one walks out into it.
# Authoring, not play: it is reached from the place picker and never during a walk. Every change is saved at once and can be undone.

signal changed_place  # an edit was saved: the built place no longer matches

const AS_MAP := "Som på kartan"

var place := ""
var houses := []  # the map data's own buildings
var polys: Array[PackedVector2Array] = []
var keys := []  # Edits.key() of each
var edits := []
var past := []  # earlier versions of edits, for undo
var locked := false  # the file is there but cannot be read: nothing is written over it
var data := {}
var picked := -1
var near: WorldGenerator  # the picked house's surroundings as they will be built
var solid := -1  # the picked house there
var drag := {}  # what a finger holds: {what: "front", "opening" or "corner", i, at, plot}

const GRAB := 24.0  # pixels round a handle
const DOOR_OUT := 2.2  # metres from the wall to the door's handle

var canvas: Control
var base: Node2D  # drawn once, in metres
var marks: Node2D  # the edited houses and the picked one
var zoom := 1.0  # pixels per metre
var half := Vector2.ZERO  # of the canvas
var press := Vector2.INF
var dragged := false

var info: Label
var say: Label
var kind: OptionButton
var floors: OptionButton
var colour: OptionButton
var fence: OptionButton
var opening: OptionButton
var turns := []
var plot: Button
var remove: Button
var reset: Button
var undo: Button


func open(a: String) -> void:
	place = a
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a))
	houses = data.b
	for h in houses:
		var p := WorldGenerator.pts(h[1])
		if p.size() > 1 and p[0] == p[-1]: p.remove_at(p.size() - 1)
		polys.append(p)
		keys.append(Edits.key(h))
	var r := Edits.read(a)
	edits = r.houses.duplicate(true)
	locked = r.error
	_layout()
	_refresh()
	var lost: int = edits.filter(func(e: Dictionary) -> bool: return Edits.find(keys, e) < 0).size()
	if locked: say.text = "Ändringsfilen går inte att läsa. Inget sparas över den."
	elif lost: say.text = "%d ändringar hittar inte längre sitt hus." % lost


func _layout() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(PRESET_FULL_RECT)
	add_child(row)
	canvas = Control.new()
	canvas.size_flags_horizontal = SIZE_EXPAND_FILL
	canvas.clip_contents = true
	canvas.gui_input.connect(_on_map)
	canvas.draw.connect(func() -> void: canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Map.PAPER))
	row.add_child(canvas)
	base = Node2D.new()
	base.draw.connect(_draw_base)
	canvas.add_child(base)
	marks = Node2D.new()
	marks.draw.connect(_draw_marks)
	canvas.add_child(marks)
	canvas.resized.connect(func() -> void:  # what was in the middle stays there; at first the place's own middle
		base.position += canvas.size / 2 - half
		marks.position = base.position
		half = canvas.size / 2)

	var pad := MarginContainer.new()
	pad.custom_minimum_size.x = 290
	for side in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + side, 14)
	row.add_child(pad)
	var side_col := VBoxContainer.new()
	pad.add_child(side_col)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	side_col.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(v)
	var title := Label.new()
	title.text = Areas.ALL[place].name
	title.add_theme_font_size_override("font_size", 26)
	v.add_child(title)
	info = _label(v)
	kind = _choice(v, "Typ", "kind", Edits.KINDS.keys(), Edits.KINDS.values().map(func(k: Array) -> String: return k[0]))
	floors = _choice(v, "Våningar", "floors", range(1, Edits.FLOORS + 1), range(1, Edits.FLOORS + 1).map(func(n: int) -> String: return str(n)))
	colour = _choice(v, "Färg", "colour", Edits.COLOURS.keys(), Edits.COLOURS.values().map(func(c: Array) -> String: return c[0]))
	var row_t := _row(v, "Vrid")
	for d: float in [-5.0, 5.0]:
		var b := _button(row_t, "%+d°" % d, func() -> void: turn(d))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		turns.append(b)
	fence = _choice(v, "Gräns", "fence", Edits.FENCES.keys(), Edits.FENCES.values())
	opening = _choice(v, "Öppning", "opening", Edits.OPENINGS.keys(), Edits.OPENINGS.values())
	plot = _button(v, "", _plot_button)
	remove = _button(v, "Ta bort huset", func() -> void: change("remove", null if of(picked).get("remove", false) else true))
	reset = _button(v, "Återställ huset", func() -> void: change("", null))
	undo = _button(v, "Ångra", step_back)
	say = _label(v)
	say.add_theme_color_override("font_color", Color("#e7bd80"))
	var z := HBoxContainer.new()
	side_col.add_child(z)
	for f in [["−", 1 / 1.5], ["+", 1.5]]: _button(z, f[0], func() -> void: _zoom(f[1], canvas.size / 2)).size_flags_horizontal = SIZE_EXPAND_FILL


func _label(parent: Control) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 16)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, call: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	b.pressed.connect(call)
	parent.add_child(b)
	return b


func _row(parent: Control, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := _label(h)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = 72
	return h


func _choice(parent: Control, text: String, field: String, values: Array, names: Array) -> OptionButton:
	var o := OptionButton.new()
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	o.custom_minimum_size.y = 40
	o.add_item(AS_MAP)
	for n: String in names: o.add_item(n)
	o.set_meta("values", values)
	o.set_meta("field", field)
	o.item_selected.connect(func(i: int) -> void: change(field, null if i == 0 else values[i - 1]))
	_row(parent, text).add_child(o)
	return o


func of(i: int) -> Dictionary:  # what has been changed about a house, {} for nothing
	for e: Dictionary in edits: if i >= 0 and Edits.find(keys, e) == i: return e
	return {}


func change(field: String, value: Variant) -> void:  # value null: as on the map again; field "": all of it
	if picked < 0 or locked: return
	if field == "opening" and value is String:  # where it is now, else the border's point nearest the house
		var g: Vector2 = near.openings[solid][0] if near.openings.has(solid) else _on_border(_middle(picked), near.plots[solid])
		if of(picked).has("opening"): g = Vector2(of(picked).opening.at[0], of(picked).opening.at[1])
		value = {at = _point(g), kind = value}
	var before := edits.duplicate(true)
	var e := of(picked)
	edits.erase(e)
	var now: Dictionary = keys[picked].duplicate(true)
	if field != "":
		now = now.merged(e, true)
		if value == null: now.erase(field)
		else: now[field] = value
		if field == "plot" and value != null and now.has("opening"):  # stays on the border
			now.opening = {at = _point(_on_border(Vector2(now.opening.at[0], now.opening.at[1]), WorldGenerator.pts(value))), kind = now.opening.kind}
	if now.size() > keys[picked].size(): edits.append(now)
	_store(before)


func turn(degrees: float) -> void:
	var t := wrapf(of(picked).get("turn", 0.0) + degrees, -180.0, 180.0)
	change("turn", null if absf(t) < .1 else t)


func _plot_button() -> void:  # back to the generator's own, or one for a building that has none
	if of(picked).has("plot"): change("plot", null)
	else: change("plot", Array(Geometry2D.offset_polygon(Geometry2D.convex_hull(shape(picked)).slice(0, -1), 6.0, Geometry2D.JOIN_MITER)[0]).map(_point))


static func _point(q: Vector2) -> Array: return [snappedf(q.x, .1), snappedf(q.y, .1)]


static func _on_border(q: Vector2, p: PackedVector2Array) -> Vector2:
	var best := p[0]
	for k in p.size():
		var c := Geometry2D.get_closest_point_to_segment(q, p[k], p[(k + 1) % p.size()])
		if c.distance_to(q) < best.distance_to(q): best = c
	return best


func _middle(i: int) -> Vector2: return WorldGenerator._centre(polys[i])


func shape(i: int) -> PackedVector2Array:  # the house as it will stand
	var t: float = of(i).get("turn", 0.0)
	return Edits.turned(polys[i], _middle(i), t) if t != 0.0 else polys[i]


func step_back() -> void:
	if past.is_empty() or locked: return
	var now := edits
	edits = past.pop_back()
	if not Edits.save(place, edits): past.append(edits); edits = now; say.text = "Kunde inte spara."
	else: say.text = "Ångrat."; changed_place.emit()
	_refresh()


func _store(before: Array) -> void:
	if Edits.save(place, edits):
		past.append(before)
		say.text = "Sparat. Syns när du går ut hit."
		changed_place.emit()
	else:
		edits = before
		say.text = "Kunde inte spara."
	_refresh()


func pick(at: Vector2) -> void:  # a point in metres; the smallest house there
	picked = -1
	for i in polys.size():
		if absf(polys[i][0].x - at.x) > 200 or absf(polys[i][0].y - at.y) > 200: continue
		if WorldGenerator.in_poly(at, shape(i)) and (picked < 0 or keys[i].area < keys[picked].area): picked = i
	say.text = ""
	if picked >= 0 and zoom < 5.0:  # close enough to take hold of a corner
		_zoom(8.0 / zoom, canvas.size / 2)
		base.position = canvas.size / 2 - _middle(picked) * zoom
		marks.position = base.position
	_refresh()


func _refresh() -> void:
	var e := of(picked)
	var none := picked < 0 or locked
	near = null
	solid = -1
	if picked >= 0:  # shortcut: built anew for every change, about half a second; keep it if that is felt
		near = WorldGenerator.outline(data, edits, _middle(picked))
		for k in near.solid_edit.size(): if near.solid_edit[k].get("id", -1) == picked: solid = k
	var has_plot: bool = near != null and near.plots.has(solid)
	info.text = "Tryck på ett hus på kartan." if picked < 0 else "Valt hus: %d m²%s" % [roundi(keys[picked].area), ", borttaget" if e.get("remove", false) else ""]
	for o: OptionButton in [kind, floors, colour, fence, opening]:
		o.disabled = none or e.get("remove", false)
		var v = e.get(o.get_meta("field"))
		if v is Dictionary: v = v.kind
		o.select(0 if v == null else o.get_meta("values").find(int(v) if v is float else v) + 1)
	for o: OptionButton in [fence, opening]: o.disabled = o.disabled or not has_plot
	for b: Button in turns: b.disabled = none or e.get("remove", false)
	plot.text = "Återställ tomten" if e.has("plot") else "Lägg till tomt"
	plot.visible = e.has("plot") or (solid >= 0 and not has_plot)
	plot.disabled = none
	if picked >= 0 and not e.get("remove", false): info.text += "\nDra dörren (D), öppningen (Ö) eller tomtens hörn på kartan."
	remove.text = "Ta tillbaka huset" if e.get("remove", false) else "Ta bort huset"
	remove.disabled = none
	reset.disabled = none or e.is_empty()
	undo.disabled = past.is_empty() or locked
	marks.queue_redraw()


func _on_map(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				press = ev.position
				dragged = false
				drag = _handle((ev.position - base.position) / zoom)
			else:
				if drag.size() and dragged: _drop()
				elif press.is_finite() and not dragged and drag.is_empty(): pick((ev.position - base.position) / zoom)
				press = Vector2.INF
				drag = {}
				marks.queue_redraw()
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1.2, ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(1 / 1.2, ev.position)
	elif ev is InputEventMagnifyGesture: _zoom(ev.factor, ev.position)
	elif ev is InputEventMouseMotion and press.is_finite():
		if ev.position.distance_to(press) > 8.0: dragged = true  # a finger is never quite still
		if dragged and drag.size(): _pull((ev.position - base.position) / zoom)
		elif dragged:
			base.position += ev.relative
			marks.position = base.position


func _handles() -> Array:  # [what, index, where], the ones to take first first; "side" makes a new corner
	if solid < 0 or locked: return []
	var o := []
	if near.fronts.has(solid): o.append(["front", 0, near.fronts[solid][0] + near.fronts[solid][1] * DOOR_OUT])
	if near.openings.has(solid): o.append(["opening", 0, near.openings[solid][0]])
	if near.plots.has(solid):
		var p: PackedVector2Array = near.plots[solid]
		for k in p.size(): o.append(["corner", k, p[k]])
		for k in p.size(): if p[k].distance_to(p[(k + 1) % p.size()]) * zoom > 90: o.append(["side", k, (p[k] + p[(k + 1) % p.size()]) / 2])
	return o


func _handle(at: Vector2) -> Dictionary:  # what is under the finger, {} for the map itself
	var best := {}
	var bd := GRAB / zoom
	for h in _handles():
		var d: float = h[2].distance_to(at) + (GRAB * .3 / zoom if h[0] in ["corner", "side"] else 0.0)
		if d < bd:
			bd = d
			best = {what = h[0], i = h[1], at = h[2]}
	if best.size() and near.plots.has(solid): best.plot = near.plots[solid].duplicate()
	if best.get("what") == "side":
		best.what = "corner"
		best.i += 1
		best.plot.insert(best.i, best.at)
	return best


func _pull(at: Vector2) -> void:
	drag.at = at
	match drag.what:
		"front": drag.at = _on_border(at, shape(picked))
		"opening": drag.at = _on_border(at, drag.plot)
		"corner": drag.plot[drag.i] = at
	marks.queue_redraw()


func _drop() -> void:
	match drag.what:
		"front": change("front", _point(Edits.turned([drag.at], _middle(picked), -of(picked).get("turn", 0.0))[0]))
		"opening": change("opening", {at = _point(drag.at), kind = "drive" if near.openings[solid][1] > 1.0 else "gate"})
		"corner":
			var p: PackedVector2Array = drag.plot
			for k: int in [posmod(drag.i - 1, p.size()), (drag.i + 1) % p.size()]:  # let go on the next corner: one of them goes
				if p.size() > 3 and p[k].distance_to(p[drag.i]) * zoom < GRAB * .6: p.remove_at(drag.i); break
			if Geometry2D.triangulate_polygon(p).is_empty() or not WorldGenerator.in_poly(_middle(picked), p): say.text = "Tomten måste gå runt huset utan att korsa sig själv."
			else: change("plot", Array(p).map(_point))


func _zoom(f: float, about: Vector2) -> void:  # the point under the finger stays there
	var z := clampf(zoom * f, .25, 12.0)
	base.position = about - (about - base.position) * z / zoom
	zoom = z
	for n: Node2D in [base, marks]:
		n.position = base.position
		n.scale = Vector2(zoom, zoom)
	marks.queue_redraw()


func _draw_base() -> void:
	for a in data.areas:
		var p := WorldGenerator.pts(a[1])
		if a[0] == "parking" and Geometry2D.triangulate_polygon(p.slice(0, -1)).size(): base.draw_colored_polygon(p.slice(0, -1), Color("#e4e0d4"))
	for raw in data.water:
		var p := WorldGenerator.pts(raw).slice(0, -1)
		if Geometry2D.triangulate_polygon(p).size(): base.draw_colored_polygon(p, Color("#a8d0e8"))
	for raw in data.river + data.stream: base.draw_polyline(WorldGenerator.pts(raw), Color("#7ab4d8"), 4.0)
	for e in data.r:
		var foot: bool = e[0] in ["path", "footway", "track", "cycleway", "bridleway"]
		base.draw_polyline(WorldGenerator.pts(e[1]), Color("#d8ccb0") if foot else Color("#c4bcae"), 1.5 if foot else WorldGenerator.width(e))
	for raw in data.rail: base.draw_polyline(WorldGenerator.pts(raw), Color("#404040"), 1.6)
	for p in polys: _house(base, p, Color("#8a7a70"))


func _house(on: Node2D, p: PackedVector2Array, col: Color) -> void:
	if p.size() >= 3 and Geometry2D.triangulate_polygon(p).size(): on.draw_colored_polygon(p, col)


func _draw_marks() -> void:
	var px := 1.0 / zoom
	for e: Dictionary in edits:
		var i := Edits.find(keys, e)
		if i < 0: continue
		if e.get("remove", false):
			_house(marks, polys[i], Map.PAPER)
			var r := Rect2(polys[i][0], Vector2.ZERO)
			for q in polys[i]: r = r.expand(q)
			marks.draw_line(r.position, r.end, Color("#c0201a"), 2 * px)
			marks.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Color("#c0201a"), 2 * px)
		else:
			if e.has("turn"): _house(marks, polys[i], Map.PAPER)
			_house(marks, shape(i), Color(Edits.COLOURS[e.colour][1]) if e.has("colour") else Color("#d08a2a"))
		_ring(shape(i), Color("#c0201a"), 1.5 * px)
	if picked < 0: return
	for d in near.drive_list: marks.draw_line(d[0], d[1], Color("#b8a888"), 3.0)
	for f in near.plot_fence: marks.draw_line(f[0], f[1], Color("#5c7a48"), maxf(.4, 1.5 * px))
	_ring(shape(picked), Color("#1a5cc0"), 4 * px)
	var held: PackedVector2Array = drag.get("plot", near.plots.get(solid, PackedVector2Array()))
	if held.size(): _ring(held, Color("#1a5cc0"), 2 * px)
	var font := get_theme_default_font()
	for h in _handles():
		var letter: String = {front = "D", opening = "Ö"}.get(h[0], "")
		var at: Vector2 = h[2]
		if drag.size() and dragged:  # only what is held, where it is held
			if h[0] != drag.what or h[0] == "corner" and h[1] != 0: continue
			at = drag.at
		if h[0] == "side": marks.draw_circle(at, 5 * px, Color("#1a5cc0", .45)); continue
		marks.draw_circle(at, (12 if letter else 9) * px, Color("#1a5cc0"))
		marks.draw_circle(at, (10 if letter else 6) * px, Color("#1a5cc0") if letter else Color.WHITE)
		if letter:
			marks.draw_set_transform(at, 0.0, Vector2(px, px))
			marks.draw_string(font, Vector2(-5.5, 6), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
			marks.draw_set_transform(Vector2.ZERO)


func _ring(p: PackedVector2Array, col: Color, w: float) -> void: marks.draw_polyline(p + PackedVector2Array([p[0]]), col, w)
