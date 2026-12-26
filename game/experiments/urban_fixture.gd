extends RefCounted
# Completely invented metre-scale geometry, not a reconstruction of Växjö.
# Same input for the legacy and opt-in city passes; no network or new place.
const DISTRICT := Rect2(-90, -70, 180, 140)

static func rect(x: float, z: float, w: float, d: float) -> Array:
	return [[x,z], [x+w,z], [x+w,z+d], [x,z+d], [x,z]]

static func data() -> Dictionary:
	var height: Array = []
	height.resize(49 * 49)
	height.fill(0)
	var b := []
	for i in 4:
		b.append(["yes", rect(-55 + i * 13, 5, 12, 12), [4, 0, 0, 3][i]])
		b.append(["yes", rect(-55 + i * 13, -17, 12, 12), [3, 0, 0, 4][i]])
	# Independent suburban control, clearly mapped as a detached house.
	b.append(["detached", rect(-20, 36, 10, 10), 1])
	return {
		area = {name = "urban_fixture", origin = [0,0], lat = 56.8777, lon = 14.8091},
		height = {x0 = -120, step = 5, n = 49, dm = height, base_masl = 0},
		b = b,
		r = [["pedestrian", [[-100,0],[100,0]], "paved", "", "Testgatan"],
			["footway", [[-78,-30],[-78,40]], "paved", "", ""]],
		areas = [["sett_square", rect(-62,-5,115,10)], ["sett_square", rect(0,-22,30,44)],
			["park", rect(-40,25,70,25)]],
		water = [], river = [], stream = [], rail = [], platform = [], forest = [],
		signals = [], towers = [], poi = [], ctl = [], stops = [], bus_lines = [],
		bus_lines_source = "", bus_network = "", cover = {}
	}
