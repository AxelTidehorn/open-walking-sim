extends Control
# Start screen, pause menu and photo gallery, drawn over the running world. main.gd owns the game state and the save file;
# this only shows screens and says what was chosen.

signal new_walk(area: String, season: int, hour: float, free_mode: bool)  # the place (areas.gd) and moment to start in; hour NAN: its blue hour
signal keep  # the walk being left becomes a journey
signal discard  # or is thrown away; the photos stay
signal ask_rest  # main answers with show_rest
signal rest(hour: float)  # sleep until the clock shows it
signal open_journey(path: String)
signal journeys_changed  # one was deleted
signal edited(area: String)  # its map was changed by hand (editor.gd): what is built no longer matches
signal resume
signal save
signal to_start
signal revisit(rec: Dictionary, compose: bool)  # back to where a photo was taken (#41); compose: its aim and camera too
signal lens_chosen(i: int)  # the lens picker: index into PhotoCamera.CAM_LENSES
signal visor_changed
signal charm_chosen(id: String)
signal cabin_chosen(style: String)
signal drive_chosen(mode: String)
signal changed  # shown or hidden: main hides its HUD and buttons behind a menu

const Visor := preload("res://visor.gd")
const PHOTOS := Visor.PHOTOS
const Journeys := preload("res://journeys.gd")
const Discoveries := preload("res://discoveries.gd")
const Trails := preload("res://trails.gd")
const Charms := preload("res://charms.gd")
const Bingo := preload("res://bingo.gd")
const HOURS := [["Morgon 08:00", 8.0], ["Middag 12:00", 12.0], ["Eftermiddag 16:00", 16.0], ["Kväll 19:00", 19.0], ["Blå timmen", NAN]]  # when a walk can start

var screen := ""  # "", "start", "places", "journeys", "end", "rest", "resting", "editor", "loading", "pause", "gallery", "viewer", "lenses", "journal", "bingo", "charms", "drive", "cabin"
const DRIVE_MODES := {
	"original": ["Original", "Direkt gasrespons och kortare bromssträcka."],
	"weighted": ["Tyngre", "Mjukare gaspådrag. Greppet varierar med underlaget."],
	"auto": ["Tyngre + automat", "Samma grepp, med fem växlar och motorbroms."],
}
const CABINS := {
	"original": ["Original", "Blårutigt tyg och tre små mätare ovanpå brädan."],
	"nordic": ["Norr", "Ljus sandfärgad klädsel, träpanel och grönt instrumentljus."],
	"sport": ["Sport", "Treekrad ratt, förarvänd mittkonsol och bärnstensljus."],
}
var cabin_style := "original"
var drive_mode := ""  # empty where there is no car
var has_save := false
const VERSION := "90"  # bumped by hand on every push to main, and told to the user, so they can see which build they run

var status: Label
var files: PackedStringArray = []
var at := 0
var back_to := "start"

# Picker state lasts only while choosing. A preview is an imported, bounded still, never a world.
var selected_area := ""
var place_name: Label
var place_sub: Label
var place_preview: TextureRect
var place_confirm: Button
var place_edit: Button
var place_buttons: Dictionary = {}
var place_date: OptionButton
var season := 0  # the last choices, kept through the map editor and to the next walk
var hour := HOURS.size() - 1  # the blue hour (D-002)
var free_mode := false


func _ready() -> void:
	theme = preload("res://ui/camera.tres")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	place_buttons.clear()
	place_name = null
	place_sub = null
	place_preview = null
	place_confirm = null
	place_edit = null
	place_date = null
	status = null


func _shade(a: float) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.065, 0.055, a)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)


func _button(text: String, call: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 19)
	if call.is_valid(): b.pressed.connect(call)
	parent.add_child(b)
	return b


func _heading(title: String, parent: Control) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 32)
	parent.add_child(label)
	parent.add_child(HSeparator.new())


func _page(title: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	page.add_theme_constant_override("separation", 10)
	_heading(title, page)
	return page


func _column(title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 260
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_heading(title, column)
	return column


func _status(parent: Control) -> void:
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(0, 0)
	status.add_theme_color_override("font_color", Color("#e7bd80"))
	parent.add_child(status)


func say(t: String) -> void:
	if status: status.text = t


func _show(s: String) -> void:
	screen = s
	visible = s != ""
	position = Vector2.ZERO
	size = get_viewport_rect().size  # parent is a plain Node: anchors alone left this at zero size
	changed.emit()


func close() -> void:
	_clear()
	_show("")


func show_start(note := "") -> void:  # note: why you are back here
	_clear()
	var slides := preload("res://ui/start_slides.gd").new()
	slides.name = "StartSlides"
	add_child(slides)
	var masthead := VBoxContainer.new()
	masthead.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	masthead.offset_left = 28
	masthead.offset_right = -28
	masthead.offset_top = 30
	masthead.add_theme_constant_override("separation", 10)
	add_child(masthead)
	var title := TextureRect.new()
	title.texture = preload("res://ui/poster-title.png")
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	masthead.add_child(title)
	var fit_title := func() -> void:
		var w := minf(660, masthead.size.x)
		title.custom_minimum_size = Vector2(w, w * title.texture.get_height() / title.texture.get_width())
	masthead.resized.connect(fit_title)
	fit_title.call()
	var sub := Label.new()
	sub.text = "GÅ OCH FOTOGRAFERA     /     v%s" % VERSION
	sub.add_theme_font_size_override("font_size", 14)
	masthead.add_child(sub)
	var v := VBoxContainer.new()
	add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	v.offset_left = 28
	v.offset_right = 248
	v.offset_bottom = -54
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.add_theme_constant_override("separation", 4)
	if note: _status(v); say(note)
	if has_save: _button("Fortsätt", func() -> void: close(); resume.emit(), v)
	_button("Ny promenad", show_places, v)
	if not Journeys.list().is_empty(): _button("Resor", show_journeys, v)
	if not (Discoveries.journal().is_empty() and Trails.book().is_empty()): _button("Fältjournal", func() -> void: back_to = "start"; show_journal(), v)
	_button("Galleri", func() -> void: back_to = "start"; show_gallery(), v)
	if not OS.has_feature("mobile") and not OS.has_feature("web"): _button("Avsluta", func() -> void: get_tree().quit(), v)
	var actions := v.find_children("*", "Button", false, false)
	for action: Button in actions:
		action.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_show("start")
	actions[0].grab_focus()


func show_places() -> void:
	_clear()
	_shade(.88)
	selected_area = ""
	var root := _page("Välj plats")

	var body := BoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(220, 100)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var group := ButtonGroup.new()
	for a: String in Areas.ORDER:
		var b := _button(Areas.ALL[a].name, _select_place.bind(a), list)
		b.custom_minimum_size = Vector2(180, 52)
		b.focus_mode = Control.FOCUS_ALL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_group = group
		place_buttons[a] = b

	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio = 2.5
	detail.add_theme_constant_override("separation", 6)
	body.add_child(detail)
	place_preview = TextureRect.new()
	place_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	place_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	place_preview.custom_minimum_size.y = 90
	detail.add_child(place_preview)
	place_name = Label.new()
	place_name.add_theme_font_size_override("font_size", 30)
	place_name.add_theme_color_override("font_color", Color("#f2e6cc"))
	detail.add_child(place_name)
	place_sub = Label.new()
	place_sub.add_theme_font_size_override("font_size", 20)
	place_sub.add_theme_color_override("font_color", Color("#b8b0a0"))
	detail.add_child(place_sub)
	var choices := HFlowContainer.new()  # wraps in a narrow window
	choices.add_theme_constant_override("h_separation", 8)
	choices.add_theme_constant_override("v_separation", 6)
	detail.add_child(choices)
	place_date = _choice(choices, func(i: int) -> void: season = i)
	for S: Dictionary in Atmosphere.SEASONS: place_date.add_item(S.name)
	place_date.select(season)
	var time := _choice(choices, func(i: int) -> void: hour = i)
	for h: Array in HOURS: time.add_item(h[0])
	time.select(hour)
	var label := func() -> String: return "Fritt läge: " + ("på" if free_mode else "av")
	var free_box := _button(label.call(), Callable(), choices)  # a check box's empty square hardly shows on the dark theme
	free_box.tooltip_text = "Ändra tid, väder och årstid när du vill. Promenaden kan inte bli en resa."
	free_box.add_theme_font_size_override("font_size", 16)
	free_box.toggle_mode = true
	free_box.button_pressed = free_mode
	free_box.toggled.connect(func(on: bool) -> void: free_mode = on; free_box.text = label.call())
	place_edit = _button("Ändra kartan", func() -> void: show_editor(selected_area), choices)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)
	var back := _button("Tillbaka", show_start, footer)
	back.custom_minimum_size.x = 130
	back.focus_mode = Control.FOCUS_ALL
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(space)
	place_confirm = _button("Börja promenad", _confirm_place, footer)
	place_confirm.custom_minimum_size.x = 200
	place_confirm.focus_mode = Control.FOCUS_ALL
	place_confirm.disabled = true
	# At narrow widths the same controls stack, while the list still scrolls.
	var fit := func() -> void:
		body.vertical = root.size.x < 520
		scroll.size_flags_stretch_ratio = 1.0
	root.resized.connect(fit)
	scroll.resized.connect(func() -> void: if selected_area != "": scroll.ensure_control_visible.call_deferred(place_buttons[selected_area]))  # more places than a low window has room for
	_show("places")
	fit.call()
	if not Areas.ORDER.is_empty():
		_select_place(Areas.ORDER[0])
		place_buttons[selected_area].grab_focus()


func _select_place(a: String) -> void:
	if screen != "places" or not place_buttons.has(a): return
	selected_area = a
	for id in place_buttons: place_buttons[id].set_pressed_no_signal(id == a)
	place_name.text = Areas.ALL[a].name
	place_sub.text = Areas.ALL[a].sub
	var path := "res://assets/place_previews/%s.jpg" % a
	place_preview.texture = load(path) if ResourceLoader.exists(path) else null
	place_preview.visible = place_preview.texture != null
	place_confirm.disabled = false
	for i in Atmosphere.SEASONS.size(): place_date.set_item_text(i, "%s, %s" % [Atmosphere.SEASONS[i].name, Atmosphere.date_text(Atmosphere.day_of(i, Areas.ALL[a].fjall))])  # the fjäll's autumn comes earlier
	place_edit.disabled = Areas.ALL[a].fjall  # its huts are not the map's buildings (FjallGenerator._huts)


func _choice(parent: Control, chosen: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_ALL
	o.custom_minimum_size = Vector2(0, 44)
	o.add_theme_font_size_override("font_size", 16)
	o.item_selected.connect(chosen)
	parent.add_child(o)
	return o


func show_journeys() -> void:
	_clear()
	_shade(.88)
	var page := _page("Resor")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	var first: Button
	for path in Journeys.list():
		var d := Journeys.read(path)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var b := _button(journey_text(d) + "\nSparad " + _saved_at(path), func() -> void: open_journey.emit(path), row)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 60
		b.disabled = d.err != ""  # left alone: another version of the game may read it
		if not first and not b.disabled: first = b
		var del := _button("Ta bort", Callable(), row)
		del.custom_minimum_size.x = 110
		del.pressed.connect(func() -> void:
			if del.text != "Säker?": del.text = "Säker?"; return
			if DirAccess.remove_absolute(path) != OK: say("Kunde inte ta bort resan"); return
			journeys_changed.emit()
			show_journeys())
	_status(page)
	if v.get_child_count() == 0: say("Inga sparade resor")
	var back := _button("Tillbaka", show_start, page)
	_show("journeys")
	(first if first else back).grab_focus()


func show_journal() -> void:  # the trails walked on (trails.gd) and what has been found (discoveries.gd), in the order it was. Nothing here tells what is left to find
	_clear()
	_shade(.92)
	var page := _page("Fältjournal")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 16)
	scroll.add_child(v)
	var b := Trails.book()
	for id: String in Trails.TRAILS:
		var w := Trails.walked(b, id)
		if w.is_empty(): continue
		var done = b[id].get("done")
		var badge := Control.new()
		badge.custom_minimum_size = Vector2(300, 200)
		badge.draw.connect(func() -> void: Trails.draw_badge(badge, id, w, done is Dictionary))
		_entry(v, badge, [[Trails.TRAILS[id].name, 24], ["Hela leden gången · " + found_text(done) if done is Dictionary else "%s av %s km gångna" % [Trails.km(w.size()), Trails.km(Trails.marks(id).size())], 16], [Trails.TRAILS[id].text, 16]])
	var j := Discoveries.journal()
	for id in j:
		if not Discoveries.KINDS.has(id) or not j[id] is Dictionary: continue  # from a newer version, or damaged
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(300, 200)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var file := PHOTOS + "/" + str(j[id].get("photo")).get_file()
		var img := Image.load_from_file(file) if FileAccess.file_exists(file) else null  # the photo may be deleted; the find stays
		if img: pic.texture = ImageTexture.create_from_image(img)
		_entry(v, pic, [[Discoveries.KINDS[id].name, 24], [found_text(j[id]), 16], [Discoveries.KINDS[id].text, 16]] + ([] if img else [["Bilden är borttagen.", 16]]))
	_status(page)
	if j.has("err") or b.has("err"): say("Fältjournalen går inte att läsa. Den lämnas orörd.")
	elif v.get_child_count() == 0: say("Tomt än. Vissa saker syns bara ibland. Fotografera dem, så skrivs de in här.")
	var back := _button("Tillbaka", _back, page)
	_show("journal")
	back.grab_focus()


func _entry(v: Control, pic: Control, lines: Array) -> void:  # a row in the journal: the picture and lines of [text, size]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	row.add_child(pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	for t in lines:
		var l := Label.new()
		l.text = t[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", t[1])
		words.add_child(l)


static func found_text(r: Dictionary) -> String:  # "Moheda · 12 december 09:40 · Halvklart"
	var t := PackedStringArray([caption({area = r.get("area"), day = r.get("day"), hour = r.get("hour")})])
	if r.get("weather") is String: t.append(r.weather.left(40))
	return " · ".join(t)


static func journey_text(d: Dictionary) -> String:  # "Vrigstad · 5 juli 22:41 · Sommar", or why it cannot be walked
	if d.err: return d.err
	var st = d.get("state")
	var i = st.get("season") if st is Dictionary else null
	var h = st.get("hour") if st is Dictionary else null
	var A: Dictionary = Areas.ALL[d.area]
	if not i is float or i < 0 or i >= Atmosphere.SEASONS.size() or not h is float or h < 0 or h >= 24: return A.name
	var day = st.get("day")
	var d_ := int(day) if day is float and day >= 1 and day <= 365 else Atmosphere.day_of(int(i), A.fjall)
	return "%s · %s · %s" % [A.name, Atmosphere.moment_text(d_, h), Atmosphere.SEASONS[int(i)].name]


func _saved_at(path: String) -> String:  # the player's own clock
	var t := Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(path) + int(Time.get_time_zone_from_system().bias) * 60)
	return "%d %s %d %02d:%02d" % [t.day, Atmosphere.MONTHS[t.month - 1], t.year, t.hour, t.minute]


func show_rest(until: Array) -> void:  # [[name, hour, "6 juli 03:41"], ...]
	_clear()
	_shade(.55)
	var v := _column("Vila till")
	for u: Array in until: _button("%s · %s" % [u[0], u[2]], func() -> void: rest.emit(u[1]), v)
	_button("Tillbaka", show_pause, v)
	_show("rest")
	v.find_children("*", "Button", false, false)[0].grab_focus()


func resting() -> void:
	_clear()
	_shade(1.0)
	_column("Vilar …")
	_show("resting")


func show_end() -> void:  # leaving a walk nobody has decided about
	_clear()
	_shade(.55)
	var v := _column("Behåll promenaden?")
	var yes := _button("Behåll som resa", func() -> void: keep.emit(), v)
	var no := _button("Släng promenaden", Callable(), v)
	no.pressed.connect(func() -> void:
		if no.text != "Säker?": no.text = "Säker?"; return
		discard.emit())
	_button("Tillbaka", show_pause, v)
	_status(v)
	say("Bilderna finns kvar i galleriet hur du än väljer.")
	_show("end")
	yes.grab_focus()


func show_editor(a: String) -> void:
	_clear()
	_shade(1.0)
	var page := _page("Ändra kartan")
	var editor := preload("res://editor.gd").new()
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(editor)
	editor.changed_place.connect(func() -> void: edited.emit(a))
	editor.open(a)
	var footer := HBoxContainer.new()
	page.add_child(footer)
	_button("Tillbaka", func() -> void: show_places(); _select_place(a), footer).custom_minimum_size.x = 130
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(space)
	_button("Gå ut hit", func() -> void: selected_area = a; _confirm_place(), footer).custom_minimum_size.x = 200
	_show("editor")


func _confirm_place() -> void:
	if not screen in ["places", "editor"] or not Areas.ORDER.has(selected_area): return
	var a := selected_area
	loading(Areas.ALL[a].name)  # changes screen synchronously; another confirm cannot start another build
	new_walk.emit(a, season, HOURS[hour][1], free_mode)


func loading(place: String) -> void:  # shown while main builds the world: the menu is not closed until it is done
	_clear()
	_shade(.6)
	_column("Bygger %s …" % place)
	_show("loading")


func show_pause() -> void:
	_clear()
	_shade(.55)
	var v := _column("Paus")
	var resume_button := _button("Fortsätt", func() -> void: close(); resume.emit(), v)
	_button("Vila", func() -> void: ask_rest.emit(), v)
	_button("Spara", func() -> void: save.emit(), v)
	_button("Fältjournal", func() -> void: back_to = "pause"; show_journal(), v)
	if drive_mode:
		_button("Kupé · " + CABINS[cabin_style][0], show_cabins, v)
		_button("Körmodell · " + DRIVE_MODES[drive_mode][0], show_drive_modes, v)
	_button("Backspegeln", show_charms, v)
	_button("Galleri", func() -> void: back_to = "pause"; show_gallery(), v)
	_button("Till startsidan", func() -> void: to_start.emit(), v)
	_status(v)
	if drive_mode and get_viewport_rect().size.y < 580:
		v.add_theme_constant_override("separation", 3)
		for child in v.get_children():
			if child is Button: child.custom_minimum_size.y = 38
	_show("pause")
	resume_button.grab_focus()


func show_cabins() -> void:
	_car_options("Kupé", "cabin", CABINS, cabin_style, func(id: String) -> void:
		cabin_style = id
		cabin_chosen.emit(id))


func show_drive_modes() -> void:
	_car_options("Körmodell", "drive", DRIVE_MODES, drive_mode, func(id: String) -> void:
		drive_mode = id
		drive_chosen.emit(id))


func _car_options(title: String, page: String, options: Dictionary, selected: String, choose: Callable) -> void:
	_clear()
	_shade(.78)
	var v := _column(title)
	v.custom_minimum_size.x = minf(480., get_viewport_rect().size.x - 32.)
	var current: Button
	for id: String in options:
		var b := _button(options[id][0], func() -> void:
			choose.call(id)
			show_pause(), v)
		if id == selected:
			current = b
			b.text += "  ·  Vald"
			b.add_theme_color_override("font_color", Color("#e7bd80"))
		var hint := Label.new()
		hint.text = options[id][1]
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(hint)
	v.add_child(HSeparator.new())
	_button("Tillbaka", show_pause, v)
	_show(page)
	if current: current.grab_focus()


func show_charms() -> void:
	_clear()
	_shade(.78)
	var page := _page("Hängen till backspegeln")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	page.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	var ids := Charms.available()
	var current := Charms.chosen()
	var selected: Button
	for id: String in Charms.NAMES:
		var unlocked := id in ids
		var title: String = Charms.NAMES[id] if unlocked else "Låst"
		if not unlocked:
			title += "  ·  " + ("Gör en upptäckt i fältjournalen" if id == "finch" else "Få ett ledmärke vid Sälka")
		elif id == current: title += "  ·  Valt"
		var b := _button(title, func() -> void:
			if not Charms.choose(id): say("Det gick inte att spara valet."); return
			charm_chosen.emit(id)
			show_charms(), v)
		b.custom_minimum_size.y = 68
		b.disabled = not unlocked or current == ""
		if id == current: selected = b
		if unlocked and Charms.ART.has(id):
			b.draw.connect(func() -> void:
				b.draw_set_transform(Vector2(40, 34), 0, Vector2(1, -1))
				for layer: Array in Charms.ART[id]: b.draw_colored_polygon(Charms.points(layer), Color(layer[0]))
				b.draw_set_transform(Vector2.ZERO))
	_status(page)
	if current == "": say("Valet går inte att läsa. Filen lämnas orörd.")
	var back := _button("Tillbaka", show_pause, page)
	_show("charms")
	if selected: selected.grab_focus()
	else: back.grab_focus()


func show_lenses(current: int) -> void:  # pick a lens from a list sorted by focal length, instead of cycling through them
	_clear()
	_shade(.55)
	var page := _page("Objektiv")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	var selected: Button
	var order := range(PhotoCamera.CAM_LENSES.size())
	order.sort_custom(func(a: int, b: int) -> bool: return PhotoCamera.CAM_LENSES[a].f < PhotoCamera.CAM_LENSES[b].f)
	for i: int in order:
		var L: Dictionary = PhotoCamera.CAM_LENSES[i]
		var b := _button("%s%s  ·  %s" % ["● " if i == current else "", L.name, L.desc], func() -> void: close(); lens_chosen.emit(i), v)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if i == current: selected = b
		b.add_theme_font_size_override("font_size", 16)
	_button("Avbryt", close, page)
	_show("lenses")
	if selected: selected.grab_focus()

func _back() -> void:
	if back_to == "pause": show_pause()
	else: show_start()


# a photograph is irreplaceable: never write over one, and never leave half a file under a photo's name. Returns the path, or "" on failure
static func save_photo(img: Image, dir: String, stamp: String) -> String:
	if not DirAccess.dir_exists_absolute(dir) and DirAccess.make_dir_recursive_absolute(dir) != OK: return ""
	var path := "%s/%s.png" % [dir, stamp]
	var n := 1
	while FileAccess.file_exists(path):  # two shots in one second: _02, _03 ... sort after the first, so the gallery keeps them in order
		n += 1
		path = "%s/%s_%02d.png" % [dir, stamp, n]
	var part := path + ".part"  # _list() shows only .png
	if img.save_png(part) == OK and DirAccess.rename_absolute(part, path) == OK: return path
	DirAccess.remove_absolute(part)
	return ""


static func save_record(png: String, rec: Dictionary) -> bool:  # the photo's note (#40): same name as the PNG, .json, written whole or not at all
	var path := png.get_basename() + ".json"
	var part := path + ".part"
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null: return false
	var ok := f.store_string(JSON.stringify(rec, " "))
	f.close()
	if ok and DirAccess.rename_absolute(part, path) == OK: return true
	DirAccess.remove_absolute(part)
	return false


static func read_record(png: String) -> Dictionary:  # {} when missing, too big, unreadable or of a version this build does not know
	var path := png.get_basename() + ".json"
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > 65536: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary and d.get("v") is float and d.v == 1.0 else {}


static func caption(r: Dictionary) -> String:  # "Moheda · 5 juli 22:41 · 50 mm f/1.8 · f/2.8 · 1/60 s · ISO 200"; a bad field is left out
	var num := func(k: String) -> float:
		var v = r.get(k)
		return float(v) if (v is float or v is int) and is_finite(float(v)) else NAN
	var t := PackedStringArray()
	if r.get("area") is String and Areas.ALL.has(r.area): t.append(Areas.ALL[r.area].name)
	var d: float = num.call("day")
	var h: float = num.call("hour")
	if d >= 1 and d <= 365 and h >= 0 and h < 24:
		t.append(Atmosphere.moment_text(int(d), h))
	if r.get("lens") is String: t.append(r.lens.left(40))
	if num.call("f") > 0: t.append("f/" + ("%.1f" % num.call("f")).trim_suffix(".0"))
	var s: float = num.call("s")
	if s > 0: t.append("1/%d s" % roundi(1.0 / s) if s < .99 else ("%.1f" % s).trim_suffix(".0") + " s")
	if num.call("iso") > 0: t.append("ISO %d" % int(num.call("iso")))
	if num.call("focus_m") > 0: t.append("fokus %.1f m" % num.call("focus_m"))
	return " · ".join(t)


func _list() -> void:
	files = PackedStringArray()
	if not DirAccess.dir_exists_absolute(PHOTOS): return
	for f in DirAccess.get_files_at(PHOTOS): if f.ends_with(".png"): files.append(PHOTOS + "/" + f)
	files.sort()
	files.reverse()  # newest first


func show_gallery() -> void:
	_clear()
	_shade(.92)
	_list()
	var root := _page("Galleri")
	var top := HFlowContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	var back := _button("◀ Tillbaka", _back, top)
	back.focus_mode = Control.FOCUS_ALL
	_button("Fotobingo", show_bingo, top)
	if files.size(): _button("Exportera alla", func() -> void: export_files(files), top)
	if not OS.has_feature("mobile") and not OS.has_feature("web"): _button("Öppna mappen", func() -> void: OS.shell_open(ProjectSettings.globalize_path(PHOTOS)), top)
	_status(root)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var fit_grid := func() -> void: grid.columns = maxi(1, floori((scroll.size.x - 16) / 256.0))
	scroll.resized.connect(fit_grid)
	fit_grid.call()
	if files.is_empty(): say("Inga foton än. Tryck C i spelet för kameran.")
	var pinned := Visor.selected()
	for i in files.size():
		var img := Image.load_from_file(files[i])
		if img == null: continue
		img.resize(300, roundi(300.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)  # shortcut: thumbnails made on every open; cache them if the gallery grows large
		var b := Button.new()
		b.custom_minimum_size = Vector2(244, 180)
		b.tooltip_text = files[i].get_file()
		b.pressed.connect(show_viewer.bind(i))
		grid.add_child(b)
		var thumb := TextureRect.new()
		thumb.texture = ImageTexture.create_from_image(img)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(thumb)
		thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		thumb.offset_bottom = -27
		var number := Label.new()
		number.text = "%02d  /  %02d" % [files.size() - i, files.size()]
		if files[i] == pinned: number.text += "  ·  Vid solskyddet"
		number.add_theme_font_size_override("font_size", 13)
		b.add_child(number)
		number.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		number.position = Vector2(10, 155)
	_show("gallery")
	back.grab_focus()


func show_viewer(i: int) -> void:
	_clear()
	_shade(.97)
	at = i
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	root.add_theme_constant_override("separation", 12)
	add_child(root)
	var pic := TextureRect.new()
	pic.texture = ImageTexture.create_from_image(Image.load_from_file(files[i]))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(pic)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	root.add_child(row)
	_button("◀", func() -> void: show_viewer((at + 1) % files.size()), row).custom_minimum_size.x = 70  # older
	_button("▶", func() -> void: show_viewer((at + files.size() - 1) % files.size()), row).custom_minimum_size.x = 70
	var rec := read_record(files[i])
	if rec.get("area") is String and Areas.ALL.has(rec.area):
		_button("Gå dit", func() -> void: revisit.emit(rec, false), row)
		_button("Ta om bilden", func() -> void: revisit.emit(rec, true), row)
	if Journeys.counts(rec): _button("Fotobingo", func() -> void: show_bingo(files[at]), row)
	_button("Exportera", func() -> void: export_files([files[at]]), row)
	var pin := _button("Ta ner från solskyddet" if Visor.selected() == files[i] else "Fäst vid solskyddet", Callable(), row)
	pin.pressed.connect(func() -> void:
		var take_down := Visor.selected() == files[i]
		if not Visor.set_photo("" if take_down else files[i]): say("Det gick inte att spara valet."); return
		visor_changed.emit()
		pin.text = "Fäst vid solskyddet" if take_down else "Ta ner från solskyddet"
		say("Fotot är kvar i galleriet." if take_down else "Fotot sitter vid förarens solskydd."))
	var del := _button("Ta bort", Callable(), row)
	del.pressed.connect(func() -> void:
		if del.text != "Säker?": del.text = "Säker?"; return
		var pinned := Visor.selected() == files[at]
		if DirAccess.remove_absolute(files[at]) == OK:
			DirAccess.remove_absolute(files[at].get_basename() + ".json")  # the note goes only with its photo
			if pinned:
				Visor.set_photo("")
				visor_changed.emit()
		show_gallery())
	var gallery := _button("Galleriet", show_gallery, row)
	_status(root)
	var cap := caption(rec)
	say(files[i].get_file() + ("\n" + cap if cap else ""))
	_show("viewer")
	gallery.grab_focus()


func show_bingo(photo := "") -> void:  # photo: the one to place; without it the card is only looked at
	_clear()
	_shade(.92)
	var page := _page("Fotobingo")
	var c := Bingo.card()
	var lines := Bingo.full(c)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	page.add_child(grid)
	for i in Bingo.SUBJECTS.size():
		var id: String = Bingo.SUBJECTS[i][0]
		var b := _button("", Callable(), grid)
		b.custom_minimum_size = Vector2(180, 120)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.tooltip_text = Bingo.SUBJECTS[i][1]
		if photo: b.pressed.connect(func() -> void: _place(id, photo))
		elif c.has(id) and FileAccess.file_exists(PHOTOS + "/" + c[id].get_file()): b.pressed.connect(func() -> void: _list(); show_viewer(files.find(PHOTOS + "/" + c[id].get_file())))
		else: b.pressed.connect(func() -> void: say("Bilden är borttagen. Välj en ny i galleriet." if c.has(id) else BINGO_HOW))
		var file: String = PHOTOS + "/" + c[id].get_file() if c.has(id) else ""
		var img := Image.load_from_file(file) if file and FileAccess.file_exists(file) else null
		if img:
			img.resize(480, roundi(480.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
			var pic := TextureRect.new()
			pic.texture = ImageTexture.create_from_image(img)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(pic)
			pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
			pic.offset_bottom = -30
		var name_ := Label.new()
		name_.text = Bingo.SUBJECTS[i][1]
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if c.has(id) else VERTICAL_ALIGNMENT_CENTER
		name_.add_theme_font_size_override("font_size", 16 if c.has(id) else 20)
		if lines.any(func(l: Array) -> bool: return i in l): name_.add_theme_color_override("font_color", Color("#d9a441"))  # in a full line
		b.add_child(name_)
		name_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_status(page)
	if c.has("err"): say("Fotobingot går inte att läsa. Det lämnas orört.")
	elif photo: say("Vilken ruta hör bilden till? Du avgör själv vad den visar.")
	elif c.is_empty(): say(BINGO_HOW)
	var back := _button("Tillbaka", show_gallery, page)
	_show("bingo")
	back.grab_focus()


const BINGO_HOW := "Öppna en bild i galleriet och välj Fotobingo. Du avgör själv vad den visar. Bilder från fritt läge räknas inte."


func _place(id: String, photo: String) -> void:
	var before := Bingo.full(Bingo.card())
	if not Bingo.place(id, photo): say("Kunde inte spara"); return
	show_bingo()
	var now := Bingo.full(Bingo.card())
	if now.size() == Bingo.LINES.size(): say("Hela brickan är full.")
	elif now.any(func(l: Array) -> bool: return not l in before): say("Bingo! Tre i rad.")


# get photos off the device: a download on the web, the system's save dialog where there is one, else a folder the user can reach
func export_files(list: PackedStringArray) -> void:
	if list.is_empty(): return
	if OS.has_feature("web"):
		for f in list: JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(f), f.get_file(), "image/png")
		say("Nedladdat: %d foto" % list.size())
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		if list.size() == 1:
			DisplayServer.file_dialog_show("Spara foto", "", list[0].get_file(), false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.png"]),
				func(ok: bool, paths: PackedStringArray, _f: int) -> void: if ok and paths.size(): say(_copy(list, paths[0].get_base_dir(), paths[0])))
		else:
			DisplayServer.file_dialog_show("Välj mapp för fotona", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, PackedStringArray(),
				func(ok: bool, paths: PackedStringArray, _f: int) -> void: if ok and paths.size(): say(_copy(list, paths[0])))
		return
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if dir == "" or not DirAccess.dir_exists_absolute(dir):  # no pictures folder (iPad): run from the editor, the project folder is reachable in Files
		dir = ProjectSettings.globalize_path("res://photos") if OS.has_feature("editor") else ProjectSettings.globalize_path(PHOTOS)
	else: dir += "/Moheda"
	if dir == ProjectSettings.globalize_path(PHOTOS):  # exported to iOS: nowhere else to copy to, the photos stay in the app's own folder
		say("Fotona ligger i appens mapp (Filer-appen, om exporten tillåter det):\n%s" % dir)
		return
	say(_copy(list, dir))


func _copy(list: PackedStringArray, dir: String, single := "") -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	if dir.begins_with(ProjectSettings.globalize_path("res://")) and not FileAccess.file_exists(dir + "/.gdignore"):
		FileAccess.open(dir + "/.gdignore", FileAccess.WRITE)  # keep the editor from importing exported photos as assets
	var n := 0
	for f in list:
		var to := single if single != "" else dir + "/" + f.get_file()
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(f), to) == OK: n += 1
	return "Exporterade %d av %d till %s" % [n, list.size(), dir]
