extends Node3D
# Experiment: isolated walking calibration using the production Walker.
# Flat reference course; no world generation, collisions, audio or final art.
const WalkerS = preload("res://walker.gd")
const BASELINE := [2.2, 6.0, 14.0, 18.0, 1.0]
const CANDIDATE := [1.8, 5.4, 6.0, 9.0, 0.65]
const SPAWN := Vector2(0, 0)
var walker := WalkerS.new()
var planar := SPAWN
var yaw := 0.0
var pitch := 0.0
var distance := 0.0
var camera := Camera3D.new()
var telemetry := Label.new()
var status := Label.new()
var sliders: Array[HSlider] = []
var value_labels: Array[Label] = []
var red := Color(0.9, 0.08, 0.08)
var captured := false

func _ready() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.23, 0.26, 0.3)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.8
	world.environment = environment
	add_child(world)
	add_child(camera)
	camera.current = true
	camera.fov = 70
	camera.far = 220
	_box(Vector3(0, -0.15, -45), Vector3(30, 0.3, 110), Color(0.24, 0.26, 0.29))
	_box(Vector3(0, 0.005, -45), Vector3(0.12, 0.01, 100), Color.WHITE)
	for m in range(0, 100, 5):
		_box(Vector3(0, 0.015, -m), Vector3(6, 0.02, 0.12), red)
		# Repeated near-field references make translation and stopping visible.
		for x in [-4.0, 4.0]:
			_box(Vector3(x, 1.0, -m), Vector3(0.25, 2, 0.25), red)
	_ui()
	_apply(BASELINE)
	_reset()

func _box(at: Vector3, size: Vector3, colour: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	node.material_override = material
	node.position = at
	add_child(node)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size.x = 320
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var heading := Label.new()
	heading.text = "Development Lab / Walking"
	heading.add_theme_font_size_override("font_size", 22)
	column.add_child(heading)
	column.add_child(status)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_button(buttons, "A: Current", func(): _apply(BASELINE); _reset())
	_button(buttons, "B: Weight", func(): _apply(CANDIDATE); _reset())
	_button(buttons, "Reset pose", _reset)
	# Speed ranges do not overlap: smoothstep requires distinct endpoints.
	_slider(column, "Walk (m/s)", 0.5, 3.0, 0.05)
	_slider(column, "Run (m/s)", 3.5, 9.0, 0.1)
	_slider(column, "Acceleration (m/s²)", 1.0, 30.0, 0.5)
	_slider(column, "Braking (m/s²)", 1.0, 35.0, 0.5)
	_slider(column, "Sway multiplier", 0.0, 1.5, 0.05)
	column.add_child(telemetry)
	var instructions := Label.new()
	instructions.text = "Right click: capture mouse\nWASD / Shift: move / run\nEsc: release mouse\nRed lines: 5 m apart"
	column.add_child(instructions)
	_update_status()

func _button(parent: Control, title: String, action: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)

func _slider(parent: Control, title: String, lo: float, hi: float, step_size: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var name_label := Label.new()
	name_label.text = title
	row.add_child(name_label)
	var value := Label.new()
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	value_labels.append(value)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step_size
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(_value: float): _sync())
	parent.add_child(slider)
	sliders.append(slider)

func _apply(values: Array) -> void:
	for i in sliders.size():
		sliders[i].set_value_no_signal(values[i])
	_sync()

func _sync() -> void:
	if sliders.size() != 5: return
	walker.walk_speed = sliders[0].value
	walker.run_speed = sliders[1].value
	walker.acceleration = sliders[2].value
	walker.braking = sliders[3].value
	walker.sway_scale = sliders[4].value
	for i in sliders.size():
		value_labels[i].text = "%.2f" % sliders[i].value

func _reset() -> void:
	# Restart A/B from exactly the same state, including sway phase.
	planar = SPAWN
	yaw = 0.0
	pitch = 0.0
	distance = 0.0
	walker.stop()
	walker.phase = 0.0
	walker.bob = 0.0
	_pose()

func _update_status() -> void:
	status.text = "Mouse captured" if captured else "Right click to start walking"

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		captured = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_update_status()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_update_status()
	elif captured and event is InputEventMouseMotion:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.4, 1.4)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and captured:
		captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_update_status()

func _physics_process(dt: float) -> void:
	var input := Vector2.ZERO
	if captured:
		input.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		input.y = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	var step := walker.step(dt, input, captured and Input.is_physical_key_pressed(KEY_SHIFT), yaw, 0.0)
	var next := planar + step
	next.x = clampf(next.x, -12, 12)
	next.y = clampf(next.y, -95, 4)
	if next.x != planar.x + step.x: walker.vel.x = 0
	if next.y != planar.y + step.y: walker.vel.y = 0
	distance += planar.distance_to(next)
	planar = next
	_pose()
	telemetry.text = "Speed: %.2f m/s\nDistance: %.2f m\nSway: %.1f mm vertical" % [walker.vel.length(), distance, walker.sway(0).y * 1000]

func _pose() -> void:
	var sway := walker.sway(0.0)
	camera.position = Vector3(planar.x + cos(yaw) * sway.x, walker.eye + sway.y, planar.y - sin(yaw) * sway.x)
	camera.rotation = Vector3(pitch, yaw, 0)
