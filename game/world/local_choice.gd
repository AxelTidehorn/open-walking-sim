extends RefCounted
# Stateless choices for new details. Pass place-space metres (tile origin + local position).
# A stable source/geometry key distinguishes features sharing a metre cell.

static func sample(area: String, domain: String, place: Vector2, source: String, channel: String) -> int:
	# FNV-1a 32-bit over length-prefixed UTF-8 fields. Floor gives half-open metre
	# cells on both sides of zero. The product fits in a signed GDScript int.
	var value := 2166136261
	for field: String in [area, domain, str(floori(place.x)), str(floori(place.y)), source, channel]:
		var data := field.to_utf8_buffer()
		for shift in [0, 8, 16, 24]:
			value = ((value ^ ((data.size() >> shift) & 255)) * 16777619) & 0xffffffff
		for byte in data:
			value = ((value ^ byte) * 16777619) & 0xffffffff
	return value
