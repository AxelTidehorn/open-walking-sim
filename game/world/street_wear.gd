# A few signs of use on existing street furniture. Coordinates match StreetProps (+Z is the front).
# Build one near-only solid mesh per occupied cell, with no collision or changes to the world's RNG.
extends RefCounted

const CELL := 32.0
const RANGE := 48.0
const RUST := Color("#884727")
const DUST := Color("#514f44")
const INK := Color("#353245")
var verts := PackedVector3Array()
var cols := PackedColorArray()
var frame := Transform3D.IDENTITY


func build(items: Dictionary, ground: Callable, roll: Callable, solid: int) -> Array:
	var cells := {}
	for kind in ["cab", "shelter", "bench"]:
		for item in items[kind]:
			var x: float = item[0]
			var z: float = item[1]
			var wear: float = roll.call(x, z, 101)
			var mark: float = roll.call(x, z, 102)
			var paper: float = roll.call(x, z, 103)
			if kind == "cab" and wear >= .32 and mark >= .07: continue
			if kind == "bench" and wear >= .28 and paper >= .16: continue
			frame = Transform3D(Basis(Vector3.UP, item[2]), Vector3(x, ground.call(x, z), z))
			verts.clear()
			cols.clear()
			match kind:
				"cab": _cabinet(wear, mark)
				"shelter": _shelter(mark)
				"bench":
					if wear < .28:
						var side := -.72 if wear < .14 else .72
						_streak(side, .14, .364, .045, .12)
			if kind == "shelter" or (kind == "bench" and paper < .16):
				var side_sign := 1.0 if roll.call(x, z, 104) < .5 else -1.0
				var offset := Vector2(.88, .04) if kind == "shelter" else Vector2(.57, .41)
				_receipt(ground, Vector2(offset.x * side_sign, offset.y))
			if verts.is_empty(): continue
			var key := Vector2i(floori(x / CELL), floori(z / CELL))
			if not cells.has(key):
				cells[key] = {cls = solid, verts = PackedVector3Array(), cols = PackedColorArray(), near = RANGE}
			cells[key].verts.append_array(verts)
			cells[key].cols.append_array(cols)
	return cells.values()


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


func _tag(at: Vector2, z: float, scale: float, alternate: bool) -> void:
	# Two small, hand-drawn marker signatures. Each stays on one panel.
	var path := [Vector2(0, .13), Vector2(.12, .17), Vector2(.03, 0), Vector2(.20, .09),
		Vector2(.17, .01), Vector2(.27, .15), Vector2(.23, .02), Vector2(.32, .09)]
	if alternate:
		path = [Vector2(.02, 0), Vector2(.08, .18), Vector2(.14, .04), Vector2(.02, .10),
			Vector2(.25, .17), Vector2(.19, .02), Vector2(.32, .10)]
	for i in path.size() - 1:
		_stripe(at + path[i] * scale, at + path[i + 1] * scale, .016 * scale, z, INK)
	_stripe(at + Vector2(.03, -.045) * scale, at + Vector2(.30, -.01) * scale, .011 * scale, z, INK)


func _cabinet(wear: float, mark: float) -> void:
	if wear < .32:
		var x := -.43 if wear < .16 else .43
		_streak(x, .745, .224, .035, .06 + .30 * wear)
		_streak(x + .026, .74, .224, .012, .038)
		_stripe(Vector2(x - .06, .171), Vector2(x + .05, .176), .029, .224, DUST)
	if mark < .07:
		_tag(Vector2(-.43 if mark < .035 else .07, .97 + mark * 3.0), .224, 1.0, mark < .035)


func _shelter(mark: float) -> void:
	# Dirt kicked up against the back panel, under the seat. Leave the view out clear.
	for i in 12:
		var x := -1.32 + .22 * i
		var bottom := Vector3(x, .105, -.674)
		var left := Vector3(x, .13 + .065 * fposmod(mark + i * .618, 1.0), -.674)
		var right := Vector3(x + .22, .13 + .065 * fposmod(mark + (i + 1) * .618, 1.0), -.674)
		_tri(bottom, left, right, DUST)
		_tri(bottom, right, bottom + Vector3(.22, 0, 0), DUST)
	_streak(1.45, .21, .745, .061, .19)
	if mark < .55: _tag(Vector2(-1.28, .83), -.674, 1.24, mark < .25)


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
