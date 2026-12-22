extends Control
# The map editor (D-013, Experiment): the place from above, a house picked with a tap, and what to change about it. It reads the map data and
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
	pad.custom_minimum_size.x = 270
	for side in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + side, 14)
	row.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	pad.add_child(v)
	var title := Label.new()
	title.text = Areas.ALL[place].name
	title.add_theme_font_size_override("font_size", 26)
	v.add_child(title)
	info = _label(v)
	kind = _choice(v, "Typ", "kind", Edits.KINDS.keys(), Edits.KINDS.values().map(func(k: Array) -> String: return k[0]))
	floors = _choice(v, "Våningar", "floors", range(1, Edits.FLOORS + 1), range(1, Edits.FLOORS + 1).map(func(n: int) -> String: return str(n)))
	colour = _choice(v, "Färg", "colour", Edits.COLOURS.keys(), Edits.COLOURS.values().map(func(c: Array) -> String: return c[0]))
	remove = _button(v, "Ta bort huset", func() -> void: change("remove", null if of(picked).get("remove", false) else true))
	reset = _button(v, "Återställ huset", func() -> void: change("", null))
	undo = _button(v, "Ångra", step_back)
	say = _label(v)
	say.size_flags_vertical = SIZE_EXPAND_FILL
	say.add_theme_color_override("font_color", Color("#e7bd80"))
	var z := HBoxContainer.new()
	v.add_child(z)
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


func _choice(parent: Control, text: String, field: String, values: Array, names: Array) -> OptionButton:
	_label(parent).text = text
	var o := OptionButton.new()
	o.custom_minimum_size.y = 40
	o.add_item(AS_MAP)
	for n: String in names: o.add_item(n)
	o.set_meta("values", values)
	o.set_meta("field", field)
	o.item_selected.connect(func(i: int) -> void: change(field, null if i == 0 else values[i - 1]))
	parent.add_child(o)
	return o


func of(i: int) -> Dictionary:  # what has been changed about a house, {} for nothing
	for e: Dictionary in edits: if i >= 0 and Edits.find(keys, e) == i: return e
	return {}


func change(field: String, value: Variant) -> void:  # value null: as on the map again; field "": all of it
	if picked < 0 or locked: return
	var before := edits.duplicate(true)
	var e := of(picked)
	edits.erase(e)
	var now: Dictionary = keys[picked].duplicate(true)
	if field != "":
		now = now.merged(e, true)
		if value == null: now.erase(field)
		else: now[field] = value
	if now.size() > keys[picked].size(): edits.append(now)
	_store(before)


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
		if WorldGenerator.in_poly(at, polys[i]) and (picked < 0 or keys[i].area < keys[picked].area): picked = i
	say.text = ""
	_refresh()


func _refresh() -> void:
	var e := of(picked)
	var none := picked < 0 or locked
	info.text = "Tryck på ett hus på kartan." if picked < 0 else "Valt hus: %d m²%s" % [roundi(keys[picked].area), ", borttaget" if e.get("remove", false) else ""]
	for o: OptionButton in [kind, floors, colour]:
		o.disabled = none or e.get("remove", false)
		var v = e.get(o.get_meta("field"))
		o.select(0 if v == null else o.get_meta("values").find(int(v) if v is float else v) + 1)
	remove.text = "Ta tillbaka huset" if e.get("remove", false) else "Ta bort huset"
	remove.disabled = none
	reset.disabled = none or e.is_empty()
	undo.disabled = past.is_empty() or locked
	marks.queue_redraw()


func _on_map(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed: press = ev.position; dragged = false
			else:
				if press.is_finite() and not dragged: pick((ev.position - base.position) / zoom)
				press = Vector2.INF
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1.2, ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(1 / 1.2, ev.position)
	elif ev is InputEventMagnifyGesture: _zoom(ev.factor, ev.position)
	elif ev is InputEventMouseMotion and press.is_finite():
		if ev.position.distance_to(press) > 8.0: dragged = true  # a finger is never quite still
		if dragged:
			base.position += ev.relative
			marks.position = base.position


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
		else: _house(marks, polys[i], Color(Edits.COLOURS[e.colour][1]) if e.has("colour") else Color("#d08a2a"))
		marks.draw_polyline(polys[i] + PackedVector2Array([polys[i][0]]), Color("#c0201a"), 1.5 * px)
	if picked >= 0: marks.draw_polyline(polys[picked] + PackedVector2Array([polys[picked][0]]), Color("#1a5cc0"), 4 * px)
