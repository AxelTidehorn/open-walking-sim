# A few signs of use on existing street furniture. Coordinates match StreetProps (+Z is the front).
# Build one near-only solid mesh per occupied cell, with no collision or changes to the world's RNG.
extends RefCounted

const Choice := preload("res://world/local_choice.gd")
const TAG_PATHS := [
	[Vector2(0.00, 0.13), Vector2(0.12, 0.17), Vector2(0.03, 0.00), Vector2(0.20, 0.09),
		Vector2(0.17, 0.01), Vector2(0.27, 0.15), Vector2(0.23, 0.02), Vector2(0.32, 0.09)],
	[Vector2(0.02, 0.00), Vector2(0.08, 0.18), Vector2(0.14, 0.04), Vector2(0.02, 0.10),
		Vector2(0.25, 0.17), Vector2(0.19, 0.02), Vector2(0.32, 0.10)],
	[Vector2(0.01, 0.12), Vector2(0.05, 0.17), Vector2(0.12, 0.16), Vector2(0.15, 0.12),
		Vector2(0.11, 0.09), Vector2(0.04, 0.09), Vector2(0.08, 0.05), Vector2(0.21, 0.04),
		Vector2(0.27, 0.08), Vector2(0.25, 0.14), Vector2(0.18, 0.13), Vector2(0.17, 0.08),
		Vector2(0.31, 0.03)],
	[Vector2(0.00, 0.06), Vector2(0.04, 0.16), Vector2(0.09, 0.09), Vector2(0.14, 0.18),
		Vector2(0.17, 0.08), Vector2(0.25, 0.17), Vector2(0.23, 0.04), Vector2(0.31, 0.09)],
	[Vector2(0.02, 0.02), Vector2(0.06, 0.15), Vector2(0.14, 0.18), Vector2(0.19, 0.15),
		Vector2(0.16, 0.11), Vector2(0.05, 0.08), Vector2(0.20, 0.06), Vector2(0.28, 0.01),
		Vector2(0.24, 0.09), Vector2(0.31, 0.13)],
	[Vector2(0.01, 0.11), Vector2(0.07, 0.16), Vector2(0.14, 0.14), Vector2(0.11, 0.06),
		Vector2(0.05, 0.05), Vector2(0.04, 0.09), Vector2(0.16, 0.11), Vector2(0.22, 0.18),
		Vector2(0.18, 0.03), Vector2(0.31, 0.09)],
	[Vector2(0.01, 0.15), Vector2(0.08, 0.18), Vector2(0.05, 0.04), Vector2(0.12, 0.08),
		Vector2(0.18, 0.17), Vector2(0.15, 0.02), Vector2(0.24, 0.06), Vector2(0.30, 0.14),
		Vector2(0.23, 0.11)],
	[Vector2(0.00, 0.07), Vector2(0.08, 0.13), Vector2(0.12, 0.18), Vector2(0.15, 0.14),
		Vector2(0.08, 0.04), Vector2(0.16, 0.03), Vector2(0.21, 0.08), Vector2(0.24, 0.14),
		Vector2(0.29, 0.12), Vector2(0.27, 0.06), Vector2(0.32, 0.08)],
]
const CELL := 32.0
const RANGE := 48.0
const RUST := Color("#884727")
const DUST := Color("#514f44")
const INK := Color("#353245")
var cells := {}
var verts := PackedVector3Array()
var cols := PackedColorArray()
var frame := Transform3D.IDENTITY


func build(items: Dictionary, ground: Callable, roll: Callable, solid: int, area: String) -> Array:
	for kind in ["cab", "shelter", "bench"]:
		for item in items[kind]:
			var x: float = item[0]
			var z: float = item[1]
			var wear: float = roll.call(x, z, 101)
			var mark: float = roll.call(x, z, 102)
			var paper: float = roll.call(x, z, 103)
			if kind == "cab" and wear >= .32 and mark >= .23: continue
			if kind == "bench" and wear >= .28 and paper >= .16: continue
			frame = Transform3D(Basis(Vector3.UP, item[2]), Vector3(x, ground.call(x, z), z))
			var motif := 0
			if (kind == "cab" and mark < .07) or (kind == "shelter" and mark < .55):
				motif = Choice.sample(area, kind, Vector2(x, z), str(roundi(rad_to_deg(item[2]))), "tag_motif") % TAG_PATHS.size()
			match kind:
				"cab":
						_cabinet(wear, mark, motif)
						if wear < .32:
							_cabinet_chip(area, Vector2(x, z), item[2])
				"shelter": _shelter(mark, motif)
				"bench":
					if wear < .28:
						var side := -.72 if wear < .14 else .72
						_streak(side, .14, .364, .045, .12)
			if kind == "shelter" or (kind == "bench" and paper < .16):
				var side_sign := 1.0 if roll.call(x, z, 104) < .5 else -1.0
				var offset := Vector2(.88, .04) if kind == "shelter" else Vector2(.57, .41)
				_receipt(ground, Vector2(offset.x * side_sign, offset.y))
			_flush()
	var batches := cells.values()
	for batch in batches: batch.cls = solid
	cells.clear()
	return batches


# The generator visits walls and kerbs before furniture. Share the same close-range cells.
func _flush() -> void:
	if verts.is_empty(): return
	var p := frame.origin
	var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	if not cells.has(key):
		cells[key] = {verts = PackedVector3Array(), cols = PackedColorArray(), near = RANGE}
	cells[key].verts.append_array(verts)
	cells[key].cols.append_array(cols)
	verts.clear()
	cols.clear()


func runoff(at: Transform3D, paint: Color, length: float) -> void:
	frame = at
	var shade := paint.darkened(.24)
	# Two fine tapered runs below one end of the sill, fading back into the paint.
	for dx in [0.0, .051]:
		var start := Vector3(dx, 0, .006)
		var tip := start + Vector3(.009, -length * (1.0 if dx == 0 else .44), 0)
		_tri(start, start + Vector3(.033 if dx == 0 else .016, 0, 0), tip, shade)
		cols[cols.size() - 1] = paint.darkened(.045)
	_flush()


func kerb_grass(at: Transform3D, seed_value: float) -> void:
	frame = at
	# A broken tuft along the rear seam of a raised pavement, tucked into the edge.
	for i in 9:
		var r := fposmod(seed_value + i * .618, 1.0)
		var base := Vector3((i - 4) * .026, -.018, r * .035)
		var tip := base + Vector3((r - .45) * .15, .076 + .126 * r, .02 - .04 * r)
		_tri(base, base + Vector3(.024, 0, .012), tip, Color("#6c7937") if r > .4 else Color("#98a04d"))
	_flush()


static func faded_board(paint: Color, letters: Color, exposure: float) -> Color:
	if exposure >= .35: return paint
	var faded := paint.lerp(Color("#d0c4aa"), .14 + exposure * .36)
	if absf(faded.get_luminance() - letters.get_luminance()) < .25: return paint
	return faded


# On instanced wooden fences, encode one replacement board in the unused alpha.
# The shader uses local X so both faces get the same paint without another mesh.
static func picket_colour(paint: Color, roll: float) -> Color:
	if roll >= .025: return paint
	return Color(paint, (1.0 + floorf(roll * 360.0)) / 10.0)


# How let go the fence is (generator.gd _shabby), in the same alpha: twice a whole number 0-8 on top of the board's.
static func neglected(paint: Color, much: float) -> Color:
	return Color(paint, paint.a + 2.0 * roundf(much * 8.0))


func _tri(a: Vector3, b: Vector3, c: Vector3, colour: Color) -> void:
	for point in [a, b, c]:
		verts.append(frame * point)
		cols.append(colour)


func _stripe(a: Vector2, b: Vector2, width: float, z: float, colour: Color) -> void:
	var n := (b - a).normalized().orthogonal() * width * .5
	var p := Vector3(a.x, a.y, z)
	var q := Vector3(b.x, b.y, z)
	var d := Vector3(n.x, n.y, 0)
	_tri(p - d, p + d, q + d, colour)
	_tri(p - d, q + d, q - d, colour)


func _streak(x: float, top: float, z: float, width: float, length: float) -> void:
	_tri(Vector3(x - width * .5, top, z), Vector3(x + width * .5, top, z),
		Vector3(x + width * .18, top - length, z), RUST)


func _tag(at: Vector2, z: float, scale: float, motif: int) -> void:
	var path: Array = TAG_PATHS[motif]
	for i in path.size() - 1:
		_stripe(at + path[i] * scale, at + path[i + 1] * scale, .016 * scale, z, INK)
	_stripe(at + Vector2(.03, -.045) * scale, at + Vector2(.30, -.01) * scale, .011 * scale, z, INK)


func _cabinet(wear: float, mark: float, motif: int) -> void:
	if wear < .32:
		var x := -.43 if wear < .16 else .43
		_streak(x, .745, .224, .035, .06 + .30 * wear)
		_streak(x + .026, .74, .224, .012, .038)
		_stripe(Vector2(x - .06, .171), Vector2(x + .05, .176), .029, .224, DUST)
	if mark < .07:
		_tag(Vector2(-.43 if mark < .035 else .07, .97 + mark * 3.0), .224, 1.0, motif)
	elif mark < .23:
		# Old paper sticker, one corner peeled. Keep it off the door seam and handle.
		var a := Vector3(-.34 if mark < .15 else .13, 1.04 + wear * .2, .224)
		var b := a + Vector3(.157, .012, 0)
		var c := b + Vector3(-.007, .096, 0)
		var d := a + Vector3(-.007, .096, 0)
		var e := d + Vector3(.04, .003, 0)
		var f := d + Vector3(.003, -.036, 0)
		var paper := Color("#d7ca9f")
		_tri(a, b, c, paper)
		_tri(a, c, e, paper)
		_tri(a, e, f, paper)
		_tri(e, f, f + Vector3(.034, .003, .014), Color("#aba084"))
		var pos := Vector2(a.x, a.y)
		_stripe(pos + Vector2(.012, .038), pos + Vector2(.139, .048), .028, .226,
			Color("#98432e") if mark < .15 else Color("#356267"))


# Flaked paint below the door seam on some weathered cabinets. Retain the sub-metre
# position and facing as a geometry key for cabinets in the same place-space cell.
func _cabinet_chip(area: String, place: Vector2, angle: float) -> void:
	var source := "%d,%d,%d" % [roundi(place.x * 100), roundi(place.y * 100), roundi(rad_to_deg(angle))]
	if Choice.sample(area, "cabinet_chip", place, source, "presence") % 3 != 0:
		return
	var side := 1.0 if Choice.sample(area, "cabinet_chip", place, source, "orientation") >= 0x80000000 else -1.0
	var tint := Color("#acaba0") if Choice.sample(area, "cabinet_chip", place, source, "tint") >= 0x80000000 else Color("#98998e")
	var centre := .26 * side
	_tri(Vector3(centre - .042, .50, .224), Vector3(centre + .042, .50 + .016 * side, .224),
		Vector3(centre, .514, .224), tint)


func _shelter(mark: float, motif: int) -> void:
	# Dirt kicked up against the back panel, under the seat. Leave the view out clear.
	for i in 12:
		var x := -1.32 + .22 * i
		var bottom := Vector3(x, .105, -.674)
		var left := Vector3(x, .13 + .065 * fposmod(mark + i * .618, 1.0), -.674)
		var right := Vector3(x + .22, .13 + .065 * fposmod(mark + (i + 1) * .618, 1.0), -.674)
		_tri(bottom, left, right, DUST)
		_tri(bottom, right, bottom + Vector3(.22, 0, 0), DUST)
	_streak(1.45, .21, .745, .061, .19)
	if mark < .55: _tag(Vector2(-1.28, .83), -.674, 1.24, motif)


func _receipt(ground: Callable, center: Vector2) -> void:
	# A folded paper scrap with one raised corner. Sample terrain at the paper itself.
	var q := frame * Vector3(center.x, 0, center.y)
	var y: float = ground.call(q.x, q.z) - frame.origin.y + .012
	var p := Vector3(center.x, y, center.y)
	var a := p + Vector3(-.092, .003, -.012)
	var b := p + Vector3(.045, 0, -.065)
	var c := p + Vector3(.090, .018, .035)
	var d := p + Vector3(-.048, 0, .074)
	_tri(a, b, d, Color("#c7c0a8"))
	_tri(b, c, d, Color("#a49f8c"))
