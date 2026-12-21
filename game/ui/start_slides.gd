extends Control
# Two opaque stills dissolve by changing only the upper layer's opacity.
const HOLD := 5.5
const FADE := 1.5
const PLACES := ["moheda", "salka", "vrigstad", "jokkmokk"]

var plate: TextureRect
var incoming: TextureRect
var caption := Label.new()
var index := 0
var elapsed := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 2:
		var frame := TextureRect.new()
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(frame)
		if i == 0: plate = frame
		else: incoming = frame
	var veil := ColorRect.new()
	veil.material = ShaderMaterial.new()
	veil.material.shader = preload("res://ui/start_shade.gdshader")
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	caption.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.offset_right = -24
	caption.offset_bottom = -18
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.add_theme_font_size_override("font_size", 16)
	plate.texture = _still(index)
	_prepare()

func _still(i: int) -> Texture2D:
	return load("res://assets/place_previews/%s.jpg" % PLACES[i])

func _prepare() -> void:
	incoming.texture = _still((index + 1) % PLACES.size())
	incoming.modulate.a = 0.0
	caption.text = "%02d / %02d    ·    %s" % [index + 1, PLACES.size(), Areas.ALL[PLACES[index]].name]

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= HOLD + FADE:
		index = (index + 1) % PLACES.size()
		elapsed = 0
		plate.texture = incoming.texture
		_prepare()
	incoming.modulate.a = smoothstep(HOLD, HOLD + FADE, elapsed)
