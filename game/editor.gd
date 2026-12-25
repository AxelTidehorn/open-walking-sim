extends Control
# The map editor (D-013, Experiment): the place from above; a house, a street or a car park picked with a tap, and what to change about it. New houses, streets, car
# parks, foot and cycle ways are drawn point by point. The picked house itself, its door, the
# way into its plot and the plot's corners are dragged on the map; they and the fences round it are the generator's own (WorldGenerator.outline). It reads the map data and
# writes only the place's file of edits (world/edits.gd); the place itself is built with them the next time one walks out into it.
# Authoring, not play: it is reached from the place picker and never during a walk. Every change is saved at once and can be undone.

signal changed_place  # an edit was saved: the built place no longer matches

const AS_MAP := "Som på kartan"

var place := ""
var houses := []  # the map data's own buildings
var polys: Array[PackedVector2Array] = []  # their footprints as mapped, and after them those of the houses one has drawn (_with_new)
var keys := []  # Edits.key() of each
var all := Edits.none()  # every edit, as Edits.read gives them
var edits: Array:  # the houses'
	get: return all.houses
var past := []  # earlier versions of all, for undo
var roads := []  # the map data's roads and car parks as polylines and polygons, and their keys
var road_keys := []
var lots := []
var lot_keys := []
var what := "houses"  # which of Edits.LISTS the picked thing is in; a house is picked, anything else sel
var sel := -1
var pen := ""  # what is being drawn (Edits.DRAWN), "" for nothing
var ink := []  # its points so far
var tapped := Vector2.ZERO
var grove := Vector2.ZERO  # with the trees' pen: the middle of the piece whose trees are shown
var woods: WorldGenerator  # the piece they stand in, kept while only trees change
var woods_of := []
var tree := Vector2.INF  # where the picked one stands
var locked := false  # the file is there but cannot be read: nothing is written over it
var data := {}
var picked := -1
var near: WorldGenerator  # the picked house's surroundings as they will be built
var solid := -1  # the picked house there
var drag := {}  # what a finger holds: {what: "front", "opening", "corner" or "house", i, at, from, plot}

const HOUSE := "house"  # the pens that are none of Edits.DRAWN
const TREE := "tree"  # not for one tree but until one is done: a tap on a tree picks it, anywhere else plants one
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
var house_box: VBoxContainer
var road_box: VBoxContainer
var draw_box: VBoxContainer
var tree_box: VBoxContainer
var tree_kind: OptionButton
var tree_size: OptionButton
var tree_remove: Button
var pens := []  # rows of buttons
var pen_end: HBoxContainer
var pen_off: Button
var road_choices := []
var street_name: LineEdit  # of a drawn street
var road_remove: Button
var road_reset: Button
var way_surface: OptionButton  # of a drawn foot or cycle way
var shape_remove: Button
var shape_reset: Button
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
var check: Button
var share: Button
var fetch: Button
var offer: VBoxContainer  # while somebody else's file is only looked at: take it or not
var take_first: CheckButton  # theirs where both have changed one thing
var trial := {}  # {mine: one's own edits meanwhile, theirs, lost: how many edits found nothing}, {} for none. Nothing is saved until it is taken
var notes: VBoxContainer  # what the check found


func open(a: String) -> void:
	place = a
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a))
	houses = data.b
	for h in houses:
		var p := WorldGenerator.pts(h[1])
		if p.size() > 1 and p[0] == p[-1]: p.remove_at(p.size() - 1)
		polys.append(p)
		keys.append(Edits.key(h))
	for e in data.r:
		roads.append(WorldGenerator.pts(e[1]))
		road_keys.append(Edits.road_key(e))
	for i in Edits.lots(data):
		lots.append(WorldGenerator.pts(data.areas[i][1]).slice(0, -1))
		lot_keys.append(Edits.key(data.areas[i]))
	var r := Edits.read(a)
	for l in Edits.LISTS: all[l] = r[l].duplicate(true)
	locked = r.error
	_layout()
	_refresh()
	var lost: int = edits.filter(func(e: Dictionary) -> bool: return Edits.find(keys, e) < 0).size() + all.roads.filter(func(e: Dictionary) -> bool: return Edits.find(road_keys, e, "length") < 0).size() \
		+ all.lots.filter(func(e: Dictionary) -> bool: return Edits.find(lot_keys, e) < 0).size()
	if locked: say.text = "Ändringsfilen går inte att läsa. Inget sparas över den."
	elif lost: say.text = "%d ändringar hittar inte längre det de gällde." % lost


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
	var panel := v
	house_box = _box(panel)
	v = house_box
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
	v = _box(panel)
	road_box = v
	road_choices = [_choice(v, "Vägtyp", "kind", Edits.ROADS.keys(), Edits.ROADS.values().map(func(k: Array) -> String: return k[0])),
		_choice(v, "Yta", "surface", Edits.SURFACES.keys(), Edits.SURFACES.values()),
		_choice(v, "Bredd", "width", range(3, 10), range(3, 10).map(func(n: int) -> String: return "%d m" % n)),
		_choice(v, "Trottoar", "walk", Edits.SIDES.keys(), Edits.SIDES.values()),
		_choice(v, "Gångyta", "walk_surface", WorldGenerator.STONES.keys(), WorldGenerator.STONES.keys().map(func(k: String) -> String: return Edits.SURFACES[k])),
		_choice(v, "Trädrad", "trees", Edits.SIDES.keys().slice(1), Edits.SIDES.values().slice(1)),
		_choice(v, "P-fickor", "parking", Edits.SIDES.keys().slice(1), Edits.SIDES.values().slice(1)),
		_choice(v, "Slalom", "islands", Edits.ISLANDS.keys(), Edits.ISLANDS.values())]
	for i in range(5, 8): road_choices[i].set_item_text(0, "Inga")
	road_choices[4].set_item_text(0, "Asfalt")
	street_name = LineEdit.new()
	street_name.max_length = Edits.NAME
	street_name.custom_minimum_size.y = 40
	street_name.size_flags_horizontal = SIZE_EXPAND_FILL
	street_name.text_submitted.connect(func(_t: String) -> void: street_name.release_focus())
	street_name.focus_exited.connect(_named)
	var row_n := _row(v, "Namn")
	row_n.add_child(street_name)
	v.move_child(row_n, 0)
	road_remove = _button(v, "Ta bort vägen", func() -> void: change("remove", null if of_sel().get("remove", false) else true))
	road_reset = _button(v, "Återställ vägen", func() -> void: change("", null))
	v = _box(panel)
	draw_box = v
	way_surface = _choice(v, "Yta", "surface", Edits.SURFACES.keys().slice(1), Edits.SURFACES.values().slice(1))
	way_surface.set_item_text(0, "Asfalt")
	shape_remove = _button(v, "Ta bort", func() -> void: change("remove", null if of_sel().get("remove", false) else true))
	shape_reset = _button(v, "Återställ", func() -> void: change("", null))
	v = panel
	tree_box = _box(panel)
	tree_kind = OptionButton.new()
	for k in Edits.TREES.values(): tree_kind.add_item(k[0])
	tree_size = OptionButton.new()
	for k in Edits.SIZES.values(): tree_size.add_item(k)
	tree_size.select(1)
	for o: Array in [["Slag", tree_kind], ["Storlek", tree_size]]:
		o[1].size_flags_horizontal = SIZE_EXPAND_FILL
		o[1].custom_minimum_size.y = 40
		o[1].item_selected.connect(func(_i: int) -> void: if tree.is_finite(): _set_tree({at = _point(tree), kind = Edits.TREES.keys()[tree_kind.selected], size = Edits.SIZES.keys()[tree_size.selected]}))
		_row(tree_box, o[0]).add_child(o[1])
	tree_remove = _button(tree_box, "Ta bort trädet", func() -> void: _set_tree({}))
	pens = ["Rita", "Väg", "Mark", "Sten"].map(func(text: String) -> HBoxContainer: return _row(v, text))
	_button(pens[0], "Hus", func() -> void: draw_new(HOUSE)).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(pens[0], "Träd", func() -> void: draw_new(TREE)).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(pens[1], "Gata", func() -> void: draw_new("street")).size_flags_horizontal = SIZE_EXPAND_FILL
	var short := {parking = "P-yta", asphalt = "Asfalt", gravel = "Grus", footway = "Gång", cycleway = "Cykel", cobble = "Kuller", sett = "Gatsten", sett_square = "Kvadrat"}
	for k: String in Edits.DRAWN: _button(pens[3 if WorldGenerator.STONES.has(k) else 2 if WorldGenerator.YARDS.has(k) else 0 if k in Edits.RINGS else 1], short[k], func() -> void: draw_new(k)).size_flags_horizontal = SIZE_EXPAND_FILL
	pen_end = HBoxContainer.new()
	v.add_child(pen_end)
	_button(pen_end, "Klar", finish).size_flags_horizontal = SIZE_EXPAND_FILL
	pen_off = _button(pen_end, "Avbryt", func() -> void: draw_new(""))
	pen_off.size_flags_horizontal = SIZE_EXPAND_FILL
	undo = _button(v, "Ångra", step_back)
	var row_c := HBoxContainer.new()
	v.add_child(row_c)
	check = _button(v, "Kontrollera", look_over)
	share = _button(row_c, "Exportera", hand_on)
	fetch = _button(row_c, "Importera", _choose)
	fetch.tooltip_text = "Eller släpp filen på fönstret."
	if OS.has_feature("web"): fetch.hide()  # shortcut: the browser has no such dialog; a file can be dropped on the window
	get_window().files_dropped.connect(func(paths: PackedStringArray) -> void: take_in(paths[0]))
	for b in [share, fetch]: b.size_flags_horizontal = SIZE_EXPAND_FILL
	say = _label(v)
	say.add_theme_color_override("font_color", Color("#e7bd80"))
	offer = _box(v)
	take_first = CheckButton.new()
	take_first.text = "Filens vid krock"
	take_first.toggled.connect(func(_on: bool) -> void: _try())
	offer.add_child(take_first)
	var row_o := HBoxContainer.new()
	offer.add_child(row_o)
	_button(row_o, "Lägg in", func() -> void: _end_trial(true)).size_flags_horizontal = SIZE_EXPAND_FILL
	_button(row_o, "Avbryt", func() -> void: _end_trial(false)).size_flags_horizontal = SIZE_EXPAND_FILL
	offer.hide()
	notes = _box(v)
	var z := HBoxContainer.new()
	side_col.add_child(z)
	for f in [["−", 1 / 1.5], ["+", 1.5]]: _button(z, f[0], func() -> void: _zoom(f[1], canvas.size / 2)).size_flags_horizontal = SIZE_EXPAND_FILL


func _box(parent: Control) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 7)
	parent.add_child(b)
	return b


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
	if what != "houses": _change_other(field, value); return
	if picked < 0 or locked: return
	if field == "opening" and value is String:  # where it is now, else the border's point nearest the house
		var g: Vector2 = near.openings[solid][0] if near.openings.has(solid) else _on_border(_middle(picked), near.plots[solid])
		if of(picked).has("opening"): g = Vector2(of(picked).opening.at[0], of(picked).opening.at[1])
		value = {at = _point(g), kind = value}
	var before := all.duplicate(true)
	var e := of(picked)
	var drawn := picked >= houses.size()
	var row := edits.find(e)
	var now: Dictionary = keys[picked].duplicate(true)
	if field != "":
		now = now.merged(e, true)
		if field == "to":  # what one has set round it goes along
			var by := Vector2(value[0], value[1]) - _middle(picked)
			if now.has("plot"): now.plot = now.plot.map(func(q: Array) -> Array: return _point(Vector2(q[0], q[1]) + by))
			if now.has("opening"): now.opening = {at = _point(Vector2(now.opening.at[0], now.opening.at[1]) + by), kind = now.opening.kind}
		if value == null: now.erase(field)
		else: now[field] = value
		if field == "plot" and value != null and now.has("opening"):  # stays on the border
			now.opening = {at = _point(_on_border(Vector2(now.opening.at[0], now.opening.at[1]), WorldGenerator.pts(value))), kind = now.opening.kind}
	if drawn and field == "remove":
		edits.remove_at(row)
		picked = -1
	elif row >= 0 and (drawn or now.size() > keys[picked].size()): edits[row] = now  # in its place: the drawn ones are known by their order
	elif row >= 0: edits.remove_at(row)
	elif now.size() > keys[picked].size(): edits.append(now)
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


func _middle(i: int) -> Vector2:  # where the house will stand
	var e := of(i)
	return Vector2(e.to[0], e.to[1]) if e.has("to") else WorldGenerator._centre(polys[i])


func shape(i: int) -> PackedVector2Array:  # the house as it will stand
	var e := of(i)
	return Edits.placed(polys[i], WorldGenerator._centre(polys[i]), e) if e.has("turn") or e.has("to") else polys[i]


func _with_new() -> void:  # the drawn houses after the map's own, as Edits.with_new has them
	polys.resize(houses.size())
	keys.resize(houses.size())
	for e: Dictionary in edits:
		if not e.has("new"): continue
		polys.append(WorldGenerator.pts(e.new))
		keys.append({at = e.at, area = e.area, new = e.new})
	if picked >= polys.size(): picked = -1


func of_sel() -> Dictionary:  # of() for a road or a car park; a drawn thing is its own edit
	if sel < 0: return {}
	if what == "drawn": return all.drawn[sel]
	var ks := road_keys if what == "roads" else lot_keys
	for e: Dictionary in all[what]: if Edits.find(ks, e, "length" if what == "roads" else "area") == sel: return e
	return {}


func _change_other(field: String, value: Variant) -> void:
	if sel < 0 or locked: return
	var before := all.duplicate(true)
	var e := of_sel()
	if what == "drawn":
		if field == "remove": all.drawn.remove_at(sel); sel = -1
		elif value == null and field == "kind": return  # it has no map to go by
		elif value == null: e.erase(field)
		else: e[field] = value; _one_beside(e, field)
		_store(before)
		return
	var own: Dictionary = (road_keys if what == "roads" else lot_keys)[sel]
	var now := own.duplicate(true)
	if field != "":
		now.merge(e, true)
		if value == null: now.erase(field)
		else: now[field] = value; _one_beside(now, field)
	all[what].erase(e)
	if now.size() > own.size(): all[what].append(now)
	_store(before)


static func _one_beside(e: Dictionary, field: String) -> void:  # the islands stand where the bays would open
	if field in ["islands", "parking"]: e.erase("parking" if field == "islands" else "islands")


func _is_street() -> bool: return what == "drawn" and sel >= 0 and all.drawn[sel].kind in Edits.ROADS


func _named() -> void:
	if not _is_street() or street_name.text.strip_edges() == of_sel().get("name", ""): return
	change("name", street_name.text.strip_edges() if street_name.text.strip_edges() != "" else null)


func _on_way(q: Vector2) -> Vector2:  # a point of a street goes to the middle of the one under the finger, seen at once; Edits._knit joins them
	var lines := []
	for i in roads.size(): if WorldGenerator._level(data.r[i]) and WorldGenerator.CARS.has(WorldGenerator.CLASS_AS.get(data.r[i][0], data.r[i][0])): lines.append(roads[i])
	for i in all.drawn.size(): if all.drawn[i].kind in Edits.ROADS and not (what == "drawn" and i == sel): lines.append(WorldGenerator.pts(all.drawn[i].shape))
	var best := q
	var bd := clampf(GRAB * .5 / zoom, Edits.JOIN, 12.0)
	for p: PackedVector2Array in lines:
		var c: Vector2 = Edits.nearest(p, q)[0]
		if c.distance_to(q) < bd: bd = c.distance_to(q); best = c
	return best


func draw_new(kind_: String) -> void:  # taps on the map now set its points; "" gives up
	if locked: return
	pen = kind_
	tree = Vector2.INF
	if pen == TREE:
		if zoom < 5.0: _zoom(6.0 / zoom, canvas.size / 2)
		grove = _view()
	ink = []
	picked = -1
	sel = -1
	say.text = ""
	_refresh()


func _view() -> Vector2: return (canvas.size / 2 - base.position) / zoom


func _trees() -> Array:  # those shown: [where, size, kind]
	var o := []
	if pen != TREE or near == null: return o
	for k in near.trees.size(): for t in near.trees[k]: if t[2] > 0.0 and Vector2(t[0], t[1]).distance_to(grove) < 100.0: o.append([Vector2(t[0], t[1]), t[2], k])
	return o


func _pick_tree(at: Vector2) -> void:
	tree = Vector2.INF
	var bd := maxf(1.5, GRAB * .5 / zoom)
	for t in _trees():
		if t[0].distance_to(at) >= bd: continue
		bd = t[0].distance_to(at)
		tree = t[0]
		tree_kind.select(Edits.TREES.values().find_custom(func(k: Array) -> bool: return k[1] == t[2]))
		var sizes := Edits.SIZES.keys()
		tree_size.select(range(sizes.size()).reduce(func(a: int, b: int) -> int: return b if absf(sizes[b] - t[1]) < absf(sizes[a] - t[1]) else a))
	if tree.is_finite(): _refresh()
	else: _set_tree({at = _point(at), kind = Edits.TREES.keys()[tree_kind.selected], size = Edits.SIZES.keys()[tree_size.selected]})


func _set_tree(e: Dictionary) -> void:  # e in the picked one's place, wherever it stands now; {}: none. With none picked, a new one
	if locked: return
	var before := all.duplicate(true)
	if tree.is_finite():
		var i: int = all.trees.find_custom(func(x: Dictionary) -> bool: return not x.get("remove", false) and Vector2(x.at[0], x.at[1]).distance_to(tree) < .1)
		if i >= 0: all.trees.remove_at(i)
		elif e.is_empty() or Vector2(e.at[0], e.at[1]).distance_to(tree) >= .1: all.trees.append({at = _point(tree), remove = true})  # else the new one crowds it out
	if e.size(): all.trees.append(e)
	tree = Vector2(e.at[0], e.at[1]) if e.size() else Vector2.INF
	_store(before)
	if all == before: tree = Vector2.INF; return  # could not be saved
	if e.size() and not _trees().any(func(t: Array) -> bool: return t[0].distance_to(tree) < .1):
		say.text = "Trädet får inte plats där, för nära ett hus, en gata, en bil eller vatten."
		all = past.pop_back()
		tree = Vector2.INF
		Edits.save(place, all)
		_refresh()


func finish() -> void:
	if pen == TREE: draw_new(""); return
	if pen == HOUSE:
		var ring: Array = Array(Edits.squared(WorldGenerator.pts(ink))).map(_point)
		var h: Dictionary = Edits.key([0, ring]).merged({new = ring}) if ring.size() > 2 else {}
		if not Edits.valid(h): say.text = "Huset behöver minst tre hörn, vara minst %d m² och får inte korsa sig själv." % Edits.HOUSE[0]; return
		var was := all.duplicate(true)
		edits.append(h)
		pen = ""
		what = "houses"
		_with_new()
		picked = polys.size() - 1
		_store(was)
		return
	var e := {kind = pen, shape = ink.duplicate()}
	if not Edits.valid_drawn(e): say.text = "Ytan behöver minst tre hörn och får inte korsa sig själv." if pen in Edits.RINGS else "Vägen behöver minst två punkter."; return
	var before := all.duplicate(true)
	all.drawn.append(e)
	pen = ""
	what = "drawn"
	sel = all.drawn.size() - 1
	tapped = Vector2(ink[0][0], ink[0][1])
	_store(before)


func held() -> PackedVector2Array:  # the outline of the picked car park, or the line of the picked drawn way
	if sel < 0 or what == "roads": return PackedVector2Array()
	var e := of_sel()
	return WorldGenerator.pts(e.shape) if e.has("shape") else lots[sel]


func _is_open() -> bool: return what == "drawn" and sel >= 0 and not all.drawn[sel].kind in Edits.RINGS  # a line, not a ring


func step_back() -> void:
	if past.is_empty() or locked: return
	var now := all
	all = past.pop_back()
	tree = Vector2.INF
	if picked >= houses.size(): picked = -1  # another drawn one may have its number now
	if what == "drawn": sel = -1
	if not Edits.save(place, all): past.append(all); all = now; say.text = "Kunde inte spara."
	else: say.text = "Ångrat."; _clear_notes(); changed_place.emit()
	_refresh()


func _store(before: Dictionary) -> void:
	if Edits.save(place, all):
		past.append(before)
		say.text = "Sparat. Syns när du går ut hit."
		_clear_notes()
		changed_place.emit()
	else:
		all = before
		if what == "drawn": sel = -1
		say.text = "Kunde inte spara."
	_refresh()


func pick(at: Vector2) -> void:  # a point in metres: the smallest house there, else what is drawn, a car park or the nearest road
	if pen == TREE: say.text = ""; _pick_tree(at); return
	if pen != "":
		ink.append(_point(_on_way(at) if pen in Edits.ROADS else at))
		say.text = ""
		_refresh()
		return
	picked = -1
	sel = -1
	what = "houses"
	tapped = at
	var moved: Array = edits.filter(func(e: Dictionary) -> bool: return e.has("to")).map(func(e: Dictionary) -> int: return Edits.find(keys, e))
	for i in polys.size():
		if (absf(polys[i][0].x - at.x) > 200 or absf(polys[i][0].y - at.y) > 200) and not i in moved: continue
		if WorldGenerator.in_poly(at, shape(i)) and (picked < 0 or keys[i].area < keys[picked].area): picked = i
	if picked < 0: _pick_other(at)
	say.text = ""
	if picked >= 0 and zoom < 5.0:  # close enough to take hold of a corner
		_zoom(8.0 / zoom, canvas.size / 2)
		base.position = canvas.size / 2 - _middle(picked) * zoom
		marks.position = base.position
	_refresh()


func _pick_other(at: Vector2) -> void:
	var reach := maxf(1.0, GRAB * .5 / zoom)
	var bd := reach
	for i in all.drawn.size():
		var p := WorldGenerator.pts(all.drawn[i].shape)
		if all.drawn[i].kind in Edits.RINGS:
			if WorldGenerator.in_poly(at, p): what = "drawn"; sel = i; return
			continue
		for k in p.size() - 1: if WorldGenerator.seg_dist(at, p[k], p[k + 1]) < bd: what = "drawn"; sel = i; bd = WorldGenerator.seg_dist(at, p[k], p[k + 1])
	if sel >= 0: return
	for i in roads.size():
		var p: PackedVector2Array = roads[i]
		for k in p.size() - 1:
			var d := WorldGenerator.seg_dist(at, p[k], p[k + 1]) - WorldGenerator.width(data.r[i]) / 2
			if d < bd: bd = d; what = "roads"; sel = i
	if sel >= 0 and bd < 0.0: return
	for i in lots.size():
		var e: Array = all.lots.filter(func(x: Dictionary) -> bool: return Edits.find(lot_keys, x) == i)
		if WorldGenerator.in_poly(at, WorldGenerator.pts(e[0].shape) if e.size() and e[0].has("shape") else lots[i]): what = "lots"; sel = i; return


func _refresh() -> void:
	_with_new()
	house_box.visible = picked >= 0
	road_box.visible = sel >= 0 and (what == "roads" or _is_street())
	draw_box.visible = what in ["lots", "drawn"] and sel >= 0 and not _is_street()
	for b in pens: b.visible = pen == "" and trial.is_empty()
	pen_end.visible = pen != ""
	pen_off.visible = pen != TREE
	tree_box.visible = pen == TREE
	tree_remove.visible = tree.is_finite()
	undo.visible = trial.is_empty()
	share.get_parent().visible = trial.is_empty()
	for r: Control in pens: for b in r.get_children(): if b is Button: b.disabled = locked
	if picked < 0:
		_refresh_other()
		undo.disabled = past.is_empty() or locked
		share.disabled = all == Edits.none() or locked
		fetch.disabled = locked
		marks.queue_redraw()
		return
	var e := of(picked)
	var none := picked < 0 or locked
	near = null
	solid = -1
	if picked >= 0:  # shortcut: built anew for every change, about half a second; keep it if that is felt
		near = WorldGenerator.outline(data, all, _middle(picked))
		for k in near.solid_edit.size(): if near.solid_edit[k].get("id", -1) == picked or picked >= houses.size() and near.solid_edit[k].get("new") == keys[picked].at: solid = k
	var has_plot: bool = near != null and near.plots.has(solid)
	info.text = "%s: %d m²%s" % ["Ritat hus" if picked >= houses.size() else "Valt hus", roundi(keys[picked].area), ", borttaget" if e.get("remove", false) else ""]
	for o: OptionButton in [kind, floors, colour, fence, opening]:
		o.disabled = none or e.get("remove", false)
		o.set_item_text(0, "Automatiskt" if picked >= houses.size() else AS_MAP)
		var v = e.get(o.get_meta("field"))
		if v is Dictionary: v = v.kind
		o.select(0 if v == null else o.get_meta("values").find(int(v) if v is float else v) + 1)
	for o: OptionButton in [fence, opening]: o.disabled = o.disabled or not has_plot
	for b: Button in turns: b.disabled = none or e.get("remove", false)
	plot.text = "Återställ tomten" if e.has("plot") else "Lägg till tomt"
	plot.visible = e.has("plot") or (solid >= 0 and not has_plot)
	plot.disabled = none
	if picked >= 0 and not e.get("remove", false): info.text += "\nDra huset, dörren (D), öppningen (Ö) eller tomtens hörn på kartan."
	remove.text = "Ta tillbaka huset" if e.get("remove", false) else "Ta bort huset"
	remove.disabled = none
	reset.disabled = none or e.size() <= keys[picked].size()
	undo.disabled = past.is_empty() or locked
	fetch.disabled = locked
	share.disabled = all == Edits.none() or locked
	marks.queue_redraw()


func look_over() -> int:  # PlaceCheck: the map at once, then the street as it will be built round each edited one. How many errors, -1 if it was broken off
	picked = -1  # its choices would push what is found out of sight
	sel = -1
	_refresh()
	var of_all := all.duplicate(true)
	var found := PlaceCheck.map(data, all)
	check.disabled = true
	share.disabled = true
	fetch.disabled = true
	var streets: Array = all.roads + all.drawn.filter(func(e: Dictionary) -> bool: return e.kind in Edits.ROADS).map(func(e: Dictionary) -> Dictionary: return Edits.road_key(["", e.shape]))
	for i in streets.size():
		say.text = "Kontrollerar gata %d av %d …" % [i + 1, streets.size()]
		await get_tree().process_frame
		if all != of_all: break  # changed meanwhile: what is found no longer holds
		var at := Vector2(streets[i].at[0], streets[i].at[1])
		for n in PlaceCheck.built(WorldGenerator.outline(data, all, at)): if not n in found: found.append(n)
	check.disabled = false
	fetch.disabled = locked
	share.disabled = all == Edits.none() or locked
	if all != of_all: say.text = "Kartan ändrades under kontrollen. Kör den igen."; return -1
	_clear_notes()
	var bad: int = found.filter(func(n: Array) -> bool: return n[0] == PlaceCheck.STOP).size()
	say.text = "Inget att anmärka på." if found.is_empty() else "%d fel, %d att se över. Tryck för att gå dit." % [bad, found.size() - bad]
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] == PlaceCheck.STOP and b[0] != PlaceCheck.STOP)
	for n in found:
		var b := _button(notes, "%s: %s" % [n[0], n[1]], func() -> void: if n[2].is_finite(): _go(n[2]))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if n[0] == PlaceCheck.STOP: b.add_theme_color_override("font_color", Color("#ff8a78"))
	return bad


func hand_on() -> void:  # the place's file off the device, to be sent to somebody or put in data/edits; what the check finds is told, not a hindrance
	var bad := await look_over()
	if bad < 0: return
	var text := Edits.text_of(all, {place = place})
	var file := place + ".json"
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file, "application/json")
		_handed("Nedladdad: " + file, bad)
	elif DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DisplayServer.file_dialog_show("Exportera %s" % Areas.ALL[place].name, "", file, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.json"]),
			func(ok: bool, paths: PackedStringArray, _f: int) -> void: if ok and paths.size(): _write_out(paths[0], text, bad))
	else:  # as the photos: run from the editor on the iPad, the project's folder can be reached in Files
		var dir := ProjectSettings.globalize_path("res://exports" if OS.has_feature("editor") else "user://exports")
		DirAccess.make_dir_recursive_absolute(dir)
		if OS.has_feature("editor"): FileAccess.open(dir + "/.gdignore", FileAccess.WRITE)
		_write_out(dir + "/" + file, text, bad)


func _write_out(to: String, text: String, bad: int) -> void:
	var f := FileAccess.open(to, FileAccess.WRITE)
	if f: f.store_string(text); f.close()
	if not f or FileAccess.get_file_as_string(to) != text: say.text = "Kunde inte spara filen: " + to
	else: _handed("Exporterad: " + to, bad)


func _handed(text: String, bad: int) -> void: say.text = text + ("\nDen har %d fel som behöver rättas innan den kan ingå i spelet." % bad if bad else "")


func _choose() -> void:
	var d := FileDialog.new()
	d.use_native_dialog = true  # Godot's own where the system has none
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.filters = PackedStringArray(["*.json"])
	d.title = "Importera till %s" % Areas.ALL[place].name
	d.file_selected.connect(func(file: String) -> void: d.queue_free(); take_in(file))
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered_ratio(.8)


func take_in(file: String) -> void:  # somebody else's edits, as "Exportera" writes them: shown on the map first, and only what it finds there
	if locked: return
	var got := Edits._file(file)
	var of_place: String = got.place if got.place != "" else file.get_file().get_basename()  # a file from before build 60 has only its name
	if not got.there or got.error: say.text = "Filen går inte att läsa som ändringar av en karta."; return
	if of_place != place and Areas.ALL.has(of_place): say.text = "Filen gäller %s. Öppna den kartan och importera där." % Areas.ALL[of_place].name; return
	if got.place != "" and of_place != place: say.text = "Filen gäller en ort som inte finns i det här bygget."; return
	if pen != "": draw_new("")
	var lost := 0
	for l in [["houses", keys, "area"], ["roads", road_keys, "length"], ["lots", lot_keys, "area"]]:
		var had: int = got[l[0]].size()
		got[l[0]] = got[l[0]].filter(func(e: Dictionary) -> bool: return e.has("new") or Edits.find(l[1], e, l[2]) >= 0)
		lost += had - got[l[0]].size()
	trial = {mine = all, theirs = got, lost = lost}
	if Edits.joined(all, got, Edits._file("%s/%s.json" % [Edits.shipped, place]), false).new.is_empty():
		trial = {}
		say.text = "Filen har inget nytt." + (" %d ändringar hittar inte det de gäller här." % lost if lost else "")
		return
	locked = true  # one looks, and changes nothing meanwhile
	take_first.set_pressed_no_signal(false)
	offer.show()
	_try()


func _try() -> void:
	var j := Edits.joined(trial.mine, trial.theirs, Edits._file("%s/%s.json" % [Edits.shipped, place]), take_first.button_pressed)
	all = j.all
	var bad := await look_over()
	if bad < 0 or trial.is_empty() or all != j.all: return  # answered meanwhile
	var clash: int = j.new.filter(func(n: Array) -> bool: return n[2]).size()
	take_first.visible = clash > 0
	say.text = "Filen har %d ändringar du inte har." % j.new.size()
	if clash: say.text += " %d gäller sådant du själv har ändrat." % clash
	if trial.lost: say.text += " %d hittar inte det de gäller och följer inte med." % trial.lost
	if notes.get_child_count(): say.text += "\nKontrollen hittade %d fel och %d att se över med dem på plats." % [bad, notes.get_child_count() - bad]
	for n: Array in j.new:
		var b := _button(notes, _told(n[0], n[1]) + (" (krock)" if n[2] else ""), _go.bind(Vector2(n[1].at[0], n[1].at[1]) if n[1].has("at") else Vector2(n[1].shape[0][0], n[1].shape[0][1])))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT


func _end_trial(take: bool) -> void:
	var mine: Dictionary = trial.mine
	trial = {}
	locked = false
	offer.hide()
	picked = -1
	sel = -1
	if take and all != mine: _store(mine); return
	all = mine
	_clear_notes()
	say.text = "Inget ändrat."
	_refresh()


static func _told(list: String, e: Dictionary) -> String:  # an edit in words
	if list == "trees": return "Träd: borttaget" if e.get("remove", false) else "Träd: " + Edits.TREES[e.kind][0].to_lower()
	if list == "drawn": return "Ny: " + Edits.name_of(e.kind).to_lower() + (" " + e.name if e.has("name") else "")
	var o: String = {houses = "Hus", roads = "Väg", lots = "Parkering"}[list] + ": "
	if e.has("new"): return "Nytt hus"
	if e.get("remove", false): return o + "borttagen" if list != "houses" else o + "borttaget"
	var names := {to = "plats", kind = "typ", floors = "våningar", colour = "färg", turn = "vridning", front = "framsida", plot = "tomt", fence = "gräns", opening = "öppning", surface = "yta", width = "bredd",
		walk = "trottoar", walk_surface = "gångyta", trees = "träd", parking = "p-fickor", islands = "slalom", shape = "form"}
	return o + ", ".join(names.keys().filter(func(k: String) -> bool: return e.has(k)).map(func(k: String) -> String: return names[k]))


func _go(at: Vector2) -> void:
	if pen != "": draw_new("")
	_zoom(maxf(zoom, 4.0) / zoom, canvas.size / 2)
	pick(at)
	base.position = canvas.size / 2 - at * zoom
	marks.position = base.position


func _clear_notes() -> void: for n in notes.get_children(): notes.remove_child(n); n.queue_free()


func _refresh_other() -> void:
	near = null
	solid = -1
	if pen == TREE:
		var of := [place, grove, all.merged({trees = []}, true).hash()]
		if woods == null or of != woods_of: woods = WorldGenerator.outline(data, all, grove, true)
		else: woods.replant(all.trees)
		woods_of = of
		near = woods
		info.text = "Tryck på ett träd för att välja det, eller där ett nytt ska stå. Det valda går att dra."
	elif pen != "": info.text = "Rita %s: tryck ut %s på kartan och välj Klar." % ["hus" if pen == HOUSE else "gata" if pen == "street" else Edits.DRAWN[pen].to_lower(), "hörnen (de rätas upp)" if pen == HOUSE else "hörnen" if pen in Edits.RINGS else "punkterna"]
	if pen == "street": info.text += " Börja och sluta på en annan gata, så blir det en korsning."
	elif pen == "" and sel < 0: info.text = ("Tryck på ett hus, en väg eller en parkering på kartan, eller rita något nytt." if trial.is_empty() else "Någon annans ändringar, för att titta på. Inget är sparat än.")
	if sel < 0: return
	var e := of_sel()
	var gone: bool = e.get("remove", false)
	near = WorldGenerator.outline(data, all, tapped)
	var ours := _is_street()
	if what == "roads" or ours:
		var row: Array = Edits.row_of(e) if ours else data.r[sel]
		info.text = "%s, %d m%s" % [row[4] if row.size() > 4 and row[4] != "" else "Väg utan namn", roundi(WorldGenerator._length(held()) if ours else road_keys[sel].length), ", borttagen" if gone else ".\nH och V på kartan visar höger och vänster." + (" Dra punkterna för att ändra gatan." if ours else "")]
		var cars: bool = WorldGenerator.CARS.has(Edits.ROADS[e.kind][1] if e.has("kind") else WorldGenerator.CLASS_AS.get(row[0], row[0]))
		street_name.get_parent().visible = ours
		street_name.editable = not locked
		street_name.text = e.get("name", "")
		for i in 4: road_choices[i].set_item_text(0, "Automatiskt" if ours else AS_MAP)
		road_choices[0].set_item_disabled(0, ours)
		road_reset.visible = not ours
		for o: OptionButton in road_choices:
			var f: String = o.get_meta("field")
			o.disabled = locked or gone or (f in Edits.BESIDE and not cars) or (row.size() > 3 and row[3] == "tunnel")
			var v = e.get(f)
			o.select(0 if v == null else o.get_meta("values").find(int(v) if v is float else v) + 1)
		road_remove.text = "Ta tillbaka vägen" if gone else "Ta bort vägen"
		road_remove.disabled = locked
		road_reset.disabled = locked or e.is_empty()
	else:
		var p := held()
		info.text = "%s%s" % [Edits.name_of(e.kind) if what == "drawn" else "Parkering", ", borttagen" if gone else (", %d m" % roundi(WorldGenerator._length(p)) if _is_open() else ", %d m²" % roundi(WorldGenerator.area(p))) + ".\nDra punkterna på kartan."]
		way_surface.get_parent().visible = _is_open()
		way_surface.disabled = locked
		way_surface.select(way_surface.get_meta("values").find(e.get("surface", "")) + 1)
		shape_remove.text = "Ta tillbaka" if gone else "Ta bort"
		shape_remove.disabled = locked
		shape_reset.visible = what == "lots"
		shape_reset.disabled = locked or e.is_empty()


func _on_map(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				press = ev.position
				dragged = false
				drag = _handle((ev.position - base.position) / zoom)
			else:
				if drag.size() and dragged: _drop()
				elif dragged and pen == TREE and _view().distance_to(grove) > 40.0:  # the trees there
					grove = _view()
					_refresh()
				elif press.is_finite() and not dragged and drag.get("what", HOUSE) == HOUSE: pick((ev.position - base.position) / zoom)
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
	if locked: return []
	var o := []
	if pen == TREE and tree.is_finite(): return [[TREE, 0, tree]]
	if held().size() and not of_sel().get("remove", false):
		var p := held()
		for k in p.size(): o.append(["corner", k, p[k]])
		for k in p.size() - int(_is_open()): if p[k].distance_to(p[(k + 1) % p.size()]) * zoom > 90: o.append(["side", k, (p[k] + p[(k + 1) % p.size()]) / 2])
		return o
	if solid < 0: return []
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
	if best.get("what") == TREE: return best
	if best.size() and picked < 0: best.plot = held()
	elif best.is_empty() and picked >= 0 and not locked and not of(picked).get("remove", false) and WorldGenerator.in_poly(at, shape(picked)): return {what = HOUSE, i = 0, at = at, from = at}
	elif best.size() and near.plots.has(solid): best.plot = near.plots[solid].duplicate()
	if best.get("what") == "side":
		best.what = "corner"
		best.i += 1
		best.plot.insert(best.i, best.at)
	return best


func _unplaced(at: Vector2) -> Vector2:  # back to where a point of the picked house is on the map
	var mid := WorldGenerator._centre(polys[picked])
	return Edits.turned([at - _middle(picked) + mid], mid, -of(picked).get("turn", 0.0))[0]


func _pull(at: Vector2) -> void:
	drag.at = at
	match drag.what:
		"front": drag.at = _on_border(at, shape(picked))
		"opening": drag.at = _on_border(at, drag.plot)
		"corner": drag.plot[drag.i] = at
	marks.queue_redraw()


func _drop() -> void:
	match drag.what:
		"front": change("front", _point(_unplaced(drag.at)))
		TREE:
			var t: Array = _trees().filter(func(x: Array) -> bool: return x[0].distance_to(tree) < .1)[0]
			_set_tree({at = _point(drag.at), kind = Edits.TREES.keys()[tree_kind.selected], size = clampf(snappedf(t[1], .05), .4, 1.6)})
		HOUSE:
			var to: Vector2 = _middle(picked) + drag.at - drag.from
			if maxf(absf(to.x), absf(to.y)) > -float(data.height.x0): say.text = "Huset måste stå på kartan."
			else: change("to", _point(to))
		"opening": change("opening", {at = _point(drag.at), kind = "drive" if near.openings[solid][1] > 1.0 else "gate"})
		"corner":
			var p: PackedVector2Array = drag.plot
			if picked < 0:
				var open := _is_open()
				if _is_street(): p[drag.i] = _on_way(p[drag.i])
				for k: int in [drag.i - 1, drag.i + 1]:
					if open and (k < 0 or k >= p.size()): continue
					if p.size() > (2 if open else 3) and p[posmod(k, p.size())].distance_to(p[drag.i]) * zoom < GRAB * .6: p.remove_at(drag.i); break
				if not open and Geometry2D.triangulate_polygon(p).is_empty(): say.text = "Ytan får inte korsa sig själv."
				else: change("shape", Array(p).map(_point))
				return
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
	for p in polys.slice(0, houses.size()): _house(base, p, Color("#8a7a70"))


func _house(on: Node2D, p: PackedVector2Array, col: Color) -> void:
	if p.size() >= 3 and Geometry2D.triangulate_polygon(p).size(): on.draw_colored_polygon(p, col)


func _side_line(p: PackedVector2Array, j: int, off: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for s in WorldGenerator._stations(p): o.append(s[0] + s[1] * (off if j == 0 else -off))
	return o


func _as_edited(i: int, e: Dictionary) -> Array:  # the map data's road with an edit laid over it
	var one := {r = [data.r[i].duplicate(true)], areas = [], b = []}
	if e.size() and not e.get("remove", false): Edits.lay(one, {houses = [], roads = [e]}, true)
	return one.r[0]


func _draw_road(i: int, e: Dictionary) -> void:  # an edited road as it will be: its width, sidewalks, bays and trees. The islands and trees where they will stand only round what is picked
	var p: PackedVector2Array = roads[i]
	if p.size() < 2: return
	if e.get("remove", false): marks.draw_polyline(p, Color("#c0201a"), maxf(1.0, 2.0 / zoom)); return
	_draw_row(p, _as_edited(i, e))


func _draw_row(p: PackedVector2Array, row: Array) -> void:
	var hw := WorldGenerator.width(row) / 2
	marks.draw_polyline(p, Color("#a8a296") if WorldGenerator.CARS.has(row[0]) else Color("#c8a878"), hw * 2)
	for j in 2:
		var by := WorldGenerator.flank(row, j)
		if by[0] > 0: marks.draw_polyline(_side_line(p, j, hw + by[0] / 2), Color("#8088a0"), by[0])
		if by[1] > 0: marks.draw_polyline(_side_line(p, j, hw + by[0] + by[1] / 2), Color("#8fb070"), by[1])
		if by[2] > 0: marks.draw_polyline(_side_line(p, j, hw + by[0] + by[1] + by[2] / 2), Color("#e8e2d4"), by[2])


func _draw_shape(p: PackedVector2Array, kind_: String, picked_: bool) -> void:
	var px := 1.0 / zoom
	if not kind_ in Edits.RINGS and kind_ != HOUSE:
		if p.size() > 1: marks.draw_polyline(p, Color("#c8785a") if kind_ == "cycleway" else Color("#c8a878"), maxf(WorldGenerator.RW[kind_], 2 * px))
		return
	if p.size() > 2 and Geometry2D.triangulate_polygon(p).size(): marks.draw_colored_polygon(p, {parking = Color("#b8bccc"), asphalt = Color("#a4a6ac"), gravel = Color("#dccfae")}.get(kind_, Color("#c9b9a4")))
	if p.size() > 1: _ring(p, Color("#1a5cc0") if picked_ else Color("#8088a0"), (3 if picked_ else 1.5) * px)


func _draw_marks() -> void:
	var px := 1.0 / zoom
	for e: Dictionary in all.roads:
		var i := Edits.find(road_keys, e, "length")
		if i >= 0: _draw_road(i, e)
	for e: Dictionary in all.lots:
		var i := Edits.find(lot_keys, e)
		if i < 0: continue
		_house(marks, lots[i], Map.PAPER)
		if not e.get("remove", false): _draw_shape(WorldGenerator.pts(e.shape), "parking", false)
		else: _ring(lots[i], Color("#c0201a"), 1.5 * px)
	for e: Dictionary in all.drawn:
		if e.kind in Edits.ROADS: _draw_row(WorldGenerator.pts(e.shape), Edits.row_of(e))
		else: _draw_shape(WorldGenerator.pts(e.shape), e.kind, false)
	if near != null:
		for b in near.bays:
			for sd in [-.5, .5]: marks.draw_line(b[0] + b[2] * sd * WorldGenerator.PARK_L - b[1] * WorldGenerator.PARK_W / 2, b[0] + b[2] * sd * WorldGenerator.PARK_L + b[1] * WorldGenerator.PARK_W / 2, Color.WHITE, .3)
		for l in near.islands:
			var ring: PackedVector2Array = l[1].duplicate()
			ring.reverse()
			_house(marks, l[0] + ring.slice(1, -1), Color("#7ba05a"))
		for t in near.street_trees: marks.draw_circle(Vector2(t[0], t[1]), 1.6, Color("#4a7038"))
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
			if (e.has("turn") or e.has("to")) and i < houses.size(): _house(marks, polys[i], Map.PAPER)
			_house(marks, shape(i), Color(Edits.COLOURS[e.colour][1]) if e.has("colour") else Color("#d08a2a"))
		_ring(shape(i), Color("#c0201a"), 1.5 * px)
	for e: Dictionary in all.trees:
		var q := Vector2(e.at[0], e.at[1])
		if e.get("remove", false): for w in [Vector2(1, 1), Vector2(1, -1)]: marks.draw_line(q - w, q + w, Color("#c0201a"), maxf(.3, 1.5 * px))
		elif pen != TREE: marks.draw_circle(q, 1.6, Color("#3c6a2c"))
	for t in _trees():
		var ours: bool = all.trees.any(func(e: Dictionary) -> bool: return Vector2(e.at[0], e.at[1]).distance_to(t[0]) < .1)
		var at: Vector2 = drag.at if drag.get("what") == TREE and dragged and t[0].distance_to(tree) < .1 else t[0]
		marks.draw_circle(at, WorldGenerator.CROWN_R[t[2]] * t[1], Color("#24483a", .55) if t[2] in [WorldGenerator.SPRUCE, WorldGenerator.PINE] else Color("#6a9a4a", .55))
		marks.draw_circle(at, .5, Color("#4a3a2a"))
		if ours or t[0].distance_to(tree) < .1: marks.draw_arc(at, WorldGenerator.CROWN_R[t[2]] * t[1], 0, TAU, 32, Color("#1a5cc0") if t[0].distance_to(tree) < .1 else Color("#c0201a"), (3 if t[0].distance_to(tree) < .1 else 1.5) * px)
	if pen != "" and pen != TREE:
		var line := WorldGenerator.pts(ink)
		if pen in Edits.ROADS and line.size() > 1: _draw_row(line, Edits.row_of({kind = pen, shape = ink}))
		elif not pen in Edits.ROADS: _draw_shape(line, pen, true)
		for q in line: marks.draw_circle(q, 6 * px, Color("#1a5cc0"))
	if picked < 0:
		_draw_sel(px)
		return
	for d in near.drive_list: marks.draw_line(d[0], d[1], Color("#b8a888"), 3.0)
	for f in near.plot_fence: marks.draw_line(f[0], f[1], Color("#5c7a48"), maxf(.4, 1.5 * px))
	_ring(Transform2D(0.0, drag.at - drag.from if drag.get("what") == HOUSE else Vector2.ZERO) * shape(picked), Color("#1a5cc0"), 4 * px)
	var ring: PackedVector2Array = drag.get("plot", near.plots.get(solid, PackedVector2Array()))
	if ring.size(): _ring(ring, Color("#1a5cc0"), 2 * px)
	_draw_handles(px)


func _letter(at: Vector2, letter: String, px: float) -> void:
	marks.draw_circle(at, 12 * px, Color("#1a5cc0"))
	marks.draw_set_transform(at, 0.0, Vector2(px, px))
	marks.draw_string(get_theme_default_font(), Vector2(-5.5, 6), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	marks.draw_set_transform(Vector2.ZERO)


func _draw_sel(px: float) -> void:  # the picked road with its right and left, or the picked car park or drawn way
	if sel < 0: return
	if what == "roads" or _is_street():
		var e := of_sel()
		var p: PackedVector2Array = roads[sel] if what == "roads" else drag.get("plot", held())
		var row := _as_edited(sel, e) if what == "roads" else Edits.row_of(e)
		var out := WorldGenerator.width(row) / 2 + WorldGenerator.reach(row)
		var off := maxf(out + 4.0, 26 * px)
		for j in 2: marks.draw_polyline(_side_line(p, j, maxf(out, 2 * px)), Color("#1a5cc0"), 2 * px)
		if e.get("remove", false): return
		var best: Array = WorldGenerator._stations(p).reduce(func(a: Array, b: Array) -> Array: return b if b[0].distance_to(tapped) < a[0].distance_to(tapped) else a)
		for j in 2: _letter(best[0] + best[1].normalized() * (off if j == 0 else -off), ["H", "V"][j], px)
		if _is_street(): _draw_handles(px)
		return
	var p: PackedVector2Array = drag.get("plot", held())
	if _is_open(): marks.draw_polyline(p, Color("#1a5cc0"), 3 * px)
	else: _ring(p, Color("#1a5cc0"), 3 * px)
	_draw_handles(px)


func _draw_handles(px: float) -> void:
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
