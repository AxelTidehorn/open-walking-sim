# The start-screen title: pixel lettering in the orange of a film camera's date imprint, with a faint glow. Painted into a small image in code and shown
# with nearest filtering, so it has the same hard pixels as the game. No font or image file to keep in step.
extends TextureRect

const GLYPHS := {
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
	"H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
}
const W := 118
const H := 22
const ORANGE := Color("#ff8a2c")


func _init() -> void:
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var word := "SOMEWHERE"
	for i in word.length():
		var g: Array = GLYPHS[word[i]]
		for gy in 14:
			for gx in 10:
				if g[gy / 2][gx / 2] != "#": continue
				var x := 4 + i * 12 + gx
				var y := 4 + gy
				for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1)]:  # the glow
					var p: Vector2i = Vector2i(x, y) + d
					if im.get_pixelv(p).a < .01: im.set_pixelv(p, Color(ORANGE, .28))
	for i in word.length():
		var g: Array = GLYPHS[word[i]]
		for gy in 14:
			for gx in 10:
				if g[gy / 2][gx / 2] == "#": im.set_pixel(4 + i * 12 + gx, 4 + gy, ORANGE if gy < 12 else ORANGE.darkened(.12))
	texture = ImageTexture.create_from_image(im)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	custom_minimum_size = Vector2(W, H) * 4.0
