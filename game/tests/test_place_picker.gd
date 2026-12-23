extends SceneTree
# #129: real menu controls, no world needed. Run with game/tests/run_all.sh.

const MenuS = preload("res://menu.gd")
const Journeys = preload("res://journeys.gd")
var fail := 0
var walks: Array[String] = []
var resumes := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		print("FAIL ", why)
		fail += 1


func _button(menu: Control, label: String) -> Button:
	for b: Button in menu.find_children("*", "Button", true, false):
		if b.text == label: return b
	return null


func _key(vp: SubViewport, code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		vp.push_input(event, true)


func _init() -> void:
	Journeys.dir = "user://test_no_journeys"
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	root.add_child(vp)
	var menu := MenuS.new()
	vp.add_child(menu)
	menu.new_walk.connect(func(a: String, _season: int, _hour: float, _free: bool) -> void: walks.append(a))
	menu.resume.connect(func() -> void: resumes += 1)
	await process_frame
	for saved in [false, true]:
		menu.has_save = saved
		menu.show_start()
		_check(_button(menu, "Ny promenad") != null, "no single new-walk entry")
		_check((_button(menu, "Fortsätt") != null) == saved, "continue visibility")
		_check(_button(menu, "Galleri") != null, "gallery absent")
		for a in Areas.ORDER:
			_check(_button(menu, Areas.ALL[a].name) == null and _button(menu, "Ny promenad · %s" % Areas.ALL[a].name) == null, "place still on start page")
		if saved:
			_check(vp.gui_get_focus_owner() == _button(menu, "Fortsätt"), "saved walk lacks keyboard focus")
			_key(vp, KEY_TAB)
		_check(vp.gui_get_focus_owner() == _button(menu, "Ny promenad"), "new walk unreachable by keyboard")
		_key(vp, KEY_ENTER)
		_check(menu.screen == "places", "new-walk entry didn't open picker")
		_check(menu.place_buttons.keys() == Areas.ORDER, "not exactly the playable places")
		_check(not menu.place_buttons.has("bracke"), "held-out test leaked into menu")
		_check(walks.is_empty(), "opening picker starts a walk")
		for a: String in Areas.ORDER:
			menu.place_buttons[a].pressed.emit()
			_check(menu.selected_area == a and menu.place_name.text == Areas.ALL[a].name and menu.place_sub.text == Areas.ALL[a].sub, "wrong details for %s" % a)
			_check(menu.place_preview.texture != null and menu.place_preview.texture.get_size() == Vector2(768, 432), "missing/bad preview for %s" % a)
			for id in menu.place_buttons:
				_check(menu.place_buttons[id].button_pressed == (id == a), "selection highlight")
			_check(walks.is_empty(), "selecting %s starts a walk" % a)
		menu._select_place("bracke")
		_check(menu.selected_area == Areas.ORDER[-1], "held-out place can be selected")
		for dims in [Vector2i(1600, 900), Vector2i(1024, 768), Vector2i(640, 480), Vector2i(480, 640)]:
			vp.size = dims
			menu.size = Vector2(dims)
			for i in 4: await process_frame
			var viewport_rect := Rect2(Vector2.ZERO, Vector2(dims))
			if dims == Vector2i(640, 480):
				var selected: Button = menu.place_buttons[menu.selected_area]
				var scroll := selected.get_parent().get_parent() as ScrollContainer
				_check(scroll.get_global_rect().encloses(selected.get_global_rect()), "selected place clipped at 640x480")
				_check(menu.place_preview.get_global_rect().position.x >= scroll.get_global_rect().end.x, "preview stacked in a landscape window")
			for control in [menu.place_confirm, menu.place_edit, menu.place_date, _button(menu, "Fritt läge: av"), _button(menu, "Tillbaka"), menu.place_name, menu.place_preview]:
				_check(viewport_rect.encloses(control.get_global_rect()), "control overflow at %s: %s %s" % [dims, control, control.get_global_rect()])
		_button(menu, "Tillbaka").pressed.emit()
		_check(menu.screen == "start" and walks.is_empty(), "back started a walk")
		if saved: _key(vp, KEY_TAB)
		_key(vp, KEY_TAB)
		_key(vp, KEY_ENTER)
		_check(menu.screen == "gallery", "gallery unreachable by keyboard")
		_key(vp, KEY_ENTER)
		_check(menu.screen == "start", "cannot leave gallery by keyboard")
	# Resume remains a different action.
	_button(menu, "Fortsätt").pressed.emit()
	_check(resumes == 1 and walks.is_empty(), "continue used new walk")
	for a: String in Areas.ORDER:
		menu.show_start()
		_button(menu, "Ny promenad").pressed.emit()
		menu.place_buttons[a].pressed.emit()
		var confirm: Button = menu.place_confirm
		confirm.pressed.emit()
		confirm.pressed.emit()  # stale signal / double tap in the same frame
		_check(menu.screen == "loading" and walks[-1] == a, "confirm didn't emit selected place")
	menu.show_places()  # the map editor (D-013): towns only, and out into the same place from there
	menu.place_buttons["salka"].pressed.emit()
	_check(menu.place_edit.disabled, "Sälka can be edited")
	menu.place_buttons["vrigstad"].pressed.emit()
	menu.place_edit.pressed.emit()
	_check(menu.screen == "editor", "no editor")
	_button(menu, "Tillbaka").pressed.emit()
	_check(menu.screen == "places" and menu.selected_area == "vrigstad", "back from the editor loses the place")
	menu.place_edit.pressed.emit()
	_button(menu, "Gå ut hit").pressed.emit()
	_check(menu.screen == "loading" and walks.pop_back() == "vrigstad", "the editor didn't start the walk")
	_check(walks == Areas.ORDER, "unexpected new_walk signals: %s" % [walks])
	menu.close()
	vp.queue_free()
	await process_frame
	print("place picker: %s" % ("PASS" if fail == 0 else "%d failures" % fail))
	quit(fail)
