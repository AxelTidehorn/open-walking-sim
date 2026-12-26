class_name Pick
# Repeatable choices tied to a place and a feature, not to a random stream (#49, Experiment 2026-12-20).
# A draw from WorldGenerator.rnd() or a placement rng moves every later draw, so one new house or prop can shift trees, cars and
# props far away. A Pick depends only on what is passed in: the place (area name), the feature (domain), a world cell and a
# channel. Give presence, position, orientation and tint their own channels, so adding a tint never moves a placement.
#   var k := Pick.key("vrigstad", "fields")
#   var u := Pick.unit(k, Pick.cell(x, 150.0), Pick.cell(z, 150.0), CH_CROP)
# Inputs are world metres (a tile's local point plus its area.origin), so both sides of a tile seam agree. Cells round down,
# also for negative coordinates. Arithmetic stays within 32 bits (no float sin(), no String.hash(), no iteration order), and
# tests/test_pick.gd pins fixed output vectors, so the same inputs give the same choice on any machine and Godot version.
# Not an identity: a Pick does not name an object for creator edits (#2).

const M := 0xFFFFFFFF


static func key(area: String, domain: String) -> int:  # FNV-1a over "area/domain"
	var h := 0x811c9dc5
	for b in (area + "/" + domain).to_utf8_buffer():
		h = _mul(h ^ b, 0x01000193)
	return h


static func cell(x: float, size: float) -> int: return floori(x / size)


static func u32(k: int, ix: int, iz: int, channel: int) -> int:
	var h := _mix(k ^ _mix(ix & M))
	h = _mix(h ^ _mix((iz & M) ^ 0x9e3779b9))
	return _mix(h ^ _mix((channel & M) ^ 0x85ebca6b))


static func unit(k: int, ix: int, iz: int, channel: int) -> float:  # 0 <= u < 1
	return u32(k, ix, iz, channel) / 4294967296.0


static func at(k: int, p: Vector2, size: float, channel: int) -> float:  # unit() for the size-metre cell a world point lies in
	return unit(k, cell(p.x, size), cell(p.y, size), channel)


static func _mul(a: int, b: int) -> int:  # a * b mod 2^32 without passing 2^48
	return (a * (b & 0xFFFF) + (((a * (b >> 16)) & 0xFFFF) << 16)) & M


static func _mix(x: int) -> int:  # lowbias32 (Chris Wellons)
	x &= M
	x ^= x >> 16
	x = (x * 0x7feb352d) & M  # under 2^63
	x ^= x >> 15
	x = (x * 0xa68b + (((x * 0x846c) & 0xFFFF) << 16)) & M  # _mul, written out: this is asked millions of times
	x ^= x >> 16
	return x
