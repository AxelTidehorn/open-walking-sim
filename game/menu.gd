extends Control
# Start screen, pause menu and photo gallery, drawn over the running world. main.gd owns the game state and the save file;
# this only shows screens and says what was chosen.

signal new_walk(area: String)  # the place to start in (areas.gd)
signal resume
signal save
signal to_start
signal revisit(rec: Dictionary, compose: bool)  # back to where a photo was taken (#41); compose: its aim and camera too
signal lens_chosen(i: int)  # the lens picker: index into PhotoCamera.CAM_LENSES
signal changed  # shown or hidden: main hides its HUD and buttons behind a menu

const PHOTOS := "user://photos"

var screen := ""  # "", "start", "places", "loading", "pause", "gallery", "viewer", "lenses"
var has_save := false
var box: VBoxContainer
const VERSION := "9"  # bumped by hand on every push to main, and told to the user, so they can see which build they run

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
var place_buttons: Dictionary = {}


func _ready() -> void:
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
	status = null


func _shade(a: float) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.07, a)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)


func _button(text: String, call: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(280, 54)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(call)
	parent.add_child(b)
	return b


func _column(title: String, sub: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46 if sub != "" else 40)
	if title == "Somewhere":  # Jupiteroid Light (CC0, assets/fonts/CREDITS.md)
		t.add_theme_font_override("font", load("res://assets/fonts/Jupiteroid-Light.ttf"))
		t.add_theme_font_size_override("font_size", 72)
	t.add_theme_color_override("font_color", Color("#f2e6cc"))
	v.add_child(t)
	if sub != "":
		var s := Label.new()
		s.text = sub
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add_theme_font_size_override("font_size", 18)
		s.add_theme_color_override("font_color", Color("#b8b0a0"))
		v.add_child(s)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	v.add_child(gap)
	return v


func _status(parent: Control) -> void:
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(280, 0)
	status.add_theme_color_override("font_color", Color("#a8f08a"))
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


func show_start() -> void:
	_clear()
	_shade(.35)
	var v := _column("Somewhere", "gå och fotografera  ·  v%s" % VERSION)
	if has_save: _button("Fortsätt", func() -> void: close(); resume.emit(), v)
	_button("Ny promenad", show_places, v)
	_button("Galleri", func() -> void: back_to = "start"; show_gallery(), v)
	if not OS.has_feature("mobile") and not OS.has_feature("web"): _button("Avsluta", func() -> void: get_tree().quit(), v)
	var actions := v.find_children("*", "Button", false, false)
	for action: Button in actions:
		action.focus_mode = Control.FOCUS_ALL
	_show("start")
	actions[0].grab_focus()


func show_places() -> void:
	_clear()
	_shade(.88)
	selected_area = ""
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	root.add_theme_constant_override("separation", 16)
	add_child(root)
	var heading := Label.new()
	heading.text = "Välj plats"
	heading.add_theme_color_override("font_color", Color("#f2e6cc"))
	heading.add_theme_font_size_override("font_size", 40)
	root.add_child(heading)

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


func _confirm_place() -> void:
	if screen != "places" or not Areas.ORDER.has(selected_area): return
	var a := selected_area
	loading(Areas.ALL[a].name)  # changes screen synchronously; another confirm cannot start another build
	new_walk.emit(a)


func loading(place: String) -> void:  # shown while main builds the world: the menu is not closed until it is done
	_clear()
	_shade(.6)
	var v := _column("Bygger %s …" % place, "")
	_show("loading")


func show_pause() -> void:
	_clear()
	_shade(.55)
	var v := _column("Paus", "")
	_button("Fortsätt", func() -> void: close(); resume.emit(), v)
	_button("Spara", func() -> void: save.emit(), v)
	_button("Galleri", func() -> void: back_to = "pause"; show_gallery(), v)
	_button("Till startsidan", func() -> void: to_start.emit(), v)
	_status(v)
	_show("pause")



func show_lenses(current: int) -> void:  # pick a lens from a list sorted by focal length, instead of cycling through them
	_clear()
	_shade(.55)
	var v := _column("Objektiv", "")
	var order := range(PhotoCamera.CAM_LENSES.size())
	order.sort_custom(func(a: int, b: int) -> bool: return PhotoCamera.CAM_LENSES[a].f < PhotoCamera.CAM_LENSES[b].f)
	for i: int in order:
		var L: Dictionary = PhotoCamera.CAM_LENSES[i]
		var b := _button("%s%s  ·  %s" % ["● " if i == current else "", L.name, L.desc], func() -> void: close(); lens_chosen.emit(i), v)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(560, 44)
	_button("Avbryt", close, v)
	_show("lenses")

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
		var m := 0
		var days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
		var dd := int(d)
		while dd > days[m]: dd -= days[m]; m += 1
		t.append("%d %s %02d:%02d" % [dd, Atmosphere.MONTHS[m], int(h), int(fmod(h, 1.0) * 60)])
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
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	root.add_theme_constant_override("separation", 12)
	add_child(root)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	var back := _button("◀ Tillbaka", _back, top)
	back.focus_mode = Control.FOCUS_ALL
	if files.size(): _button("Exportera alla", func() -> void: export_files(files), top)
	if not OS.has_feature("mobile") and not OS.has_feature("web"): _button("Öppna mappen", func() -> void: OS.shell_open(ProjectSettings.globalize_path(PHOTOS)), top)
	_status(top)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	if files.is_empty(): say("Inga foton än. Tryck C i spelet för kameran.")
	for i in files.size():
		var img := Image.load_from_file(files[i])
		if img == null: continue
		img.resize(300, roundi(300.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)  # shortcut: thumbnails made on every open; cache them if the gallery grows large
		var b := TextureButton.new()
		b.texture_normal = ImageTexture.create_from_image(img)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(show_viewer.bind(i))
		grid.add_child(b)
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
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	root.add_child(row)
	_button("◀", func() -> void: show_viewer((at + 1) % files.size()), row).custom_minimum_size.x = 70  # older
	_button("▶", func() -> void: show_viewer((at + files.size() - 1) % files.size()), row).custom_minimum_size.x = 70
	var rec := read_record(files[i])
	if rec.get("area") is String and Areas.ALL.has(rec.area):
		_button("Gå dit", func() -> void: revisit.emit(rec, false), row)
		_button("Ta om bilden", func() -> void: revisit.emit(rec, true), row)
	_button("Exportera", func() -> void: export_files([files[at]]), row)
	var del := _button("Ta bort", Callable(), row)
	del.pressed.connect(func() -> void:
		if del.text != "Säker?": del.text = "Säker?"; return
		if DirAccess.remove_absolute(files[at]) == OK: DirAccess.remove_absolute(files[at].get_basename() + ".json")  # the note goes only with its photo
		show_gallery())
	_button("Galleriet", show_gallery, row)
	_status(root)
	var cap := caption(rec)
	say(files[i].get_file() + ("\n" + cap if cap else ""))
	_show("viewer")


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
