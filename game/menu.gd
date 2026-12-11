extends Control
# Start screen, pause menu and photo gallery, drawn over the running world. main.gd owns the game state and the save file;
# this only shows screens and says what was chosen.

signal new_walk(area: String)  # the place to start in (areas.gd)
signal resume
signal save
signal to_start
signal lens_chosen(i: int)  # the lens picker: index into PhotoCamera.CAM_LENSES
signal changed  # shown or hidden: main hides its HUD and buttons behind a menu

const PHOTOS := "user://photos"

var screen := ""  # "", "start", "pause", "gallery", "viewer"
var has_save := false
var box: VBoxContainer
const VERSION := "5"  # bumped by hand on every push to main, and told to the user, so they can see which build they run

var status: Label
var files: PackedStringArray = []
var at := 0
var back_to := "start"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _clear() -> void:
	for c in get_children(): c.queue_free()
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
	for a in Areas.ORDER:
		var A: Dictionary = Areas.ALL[a]
		_button("Ny promenad · %s" % A.name, func() -> void: _loading(A.name); new_walk.emit(a), v)
	_button("Galleri", func() -> void: back_to = "start"; show_gallery(), v)
	if not OS.has_feature("mobile") and not OS.has_feature("web"): _button("Avsluta", func() -> void: get_tree().quit(), v)
	_show("start")


func _loading(place: String) -> void:  # shown while main builds the world: the menu is not closed until it is done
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
	_button("◀ Tillbaka", _back, top)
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
	_button("Exportera", func() -> void: export_files([files[at]]), row)
	var del := _button("Ta bort", Callable(), row)
	del.pressed.connect(func() -> void:
		if del.text != "Säker?": del.text = "Säker?"; return
		DirAccess.remove_absolute(files[at])
		show_gallery())
	_button("Galleriet", show_gallery, row)
	_status(root)
	say(files[i].get_file())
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
