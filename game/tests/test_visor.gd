# Run: godot --headless --path game --script res://tests/test_visor.gd
extends SceneTree

const Visor := preload("res://visor.gd")
const Menu := preload("res://menu.gd")
const Cabin := preload("res://world/cabin.gd")
var menu := Menu.new()
var fail := 0


func check(ok: bool, what: String) -> void:
	if not ok: fail += 1; print("FAIL ", what)


func press(label: String) -> void:
	for b: Button in menu.find_children("*", "Button", true, false):
		if b.text == label:
			b.pressed.emit()
			return
	check(false, "button missing: " + label)


func _init() -> void:
	var stamp := "test_visor_%d" % Time.get_ticks_usec()
	Visor.path = "user://" + stamp + ".json"
	root.add_child(menu)
	await process_frame
	var world := WorldView.new(root, ShaderMaterial.new())
	var cabin := Cabin.new(world)
	world.root.add_child(cabin)
	menu.visor_changed.connect(cabin.refresh_print)
	check(not cabin.print_photo, "starts empty")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(60, 90)]:
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
		image.fill(Color.CORAL)
		menu.files.append(Menu.save_photo(image, Menu.PHOTOS, stamp))
	var first := menu.files[0]
	var second := menu.files[1]
	menu.show_viewer(0)
	press("Fäst vid solskyddet")
	check(Visor.selected() == first and cabin.print_photo != null, "choose from the gallery")
	var print_size: Vector2 = cabin.print_photo.mesh.size
	check(is_equal_approx((print_size.x - .008) / (print_size.y - .019), 16.0 / 9.0), "uncropped")
	var pinned := cabin.print_photo
	for style: String in ["sport", "nordic", "original"]:
		cabin.set_style(style)
		check(cabin.print_photo == pinned and is_instance_valid(pinned), "lost visor print changing cabin")
		check(cabin.hours.position == cabin.extra and cabin.minutes.position == cabin.extra, "clock moved away from its hands")
		check(cabin.counter.position == cabin.speed.position, "odometer moved away from speedometer")
	press("Ta ner från solskyddet")
	check(not cabin.print_photo and Visor.selected() == "" and FileAccess.file_exists(first), "remove just the print")
	press("Fäst vid solskyddet")
	menu.show_viewer(1)
	press("Fäst vid solskyddet")
	check(Visor.selected() == second and cabin.print_photo.mesh.size.x < .06, "replace with portrait")
	var next := Cabin.new(world)
	check(next.print_photo != null, "another car uses the same profile")
	next.free()
	press("Ta bort")
	press("Säker?")
	check(not FileAccess.file_exists(second) and not cabin.print_photo and Visor.selected() == "", "delete clears visor")
	check(Visor.set_photo(first), "pin again")
	DirAccess.remove_absolute(first)
	cabin.refresh_print()
	check(not cabin.print_photo and Visor.selected() == "", "missing file")
	Visor.Journeys.write(Visor.path, {v = 2, photo = "new.png"})
	check(not Visor.set_photo(""), "newer file left alone")
	DirAccess.remove_absolute(Visor.path)
	menu.free()
	world.root.free()
	await process_frame
	print("PASS visor" if not fail else "FAIL visor")
	quit(fail)
