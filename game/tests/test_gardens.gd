extends SceneTree
# Rådhusparken (gardens.gd): every tree of the map is planted and no other in the park, the flowers keep to their beds, the hedges and the fountain stand, and the water follows the season.

func _init() -> void:
	var fail := 0
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/jonkoping.json"))
	var g := WorldGenerator.new()
	g.terrain = Terrain.new(D.height)
	g.gardens = D.gardens
	g.landmarks = WorldGenerator.Landmarks.new(g, D)
	g._index_roads(D.r)
	g.roads = D.r
	var G: Dictionary = D.gardens[0]
	g._place_trees({forest = [], area = D.area})
	var shape := WorldGenerator.pts(G.shape)
	var stand := []
	for kind in g.trees: for t in kind: if WorldGenerator.in_poly(Vector2(t[0], t[1]), shape): stand.append(t)
	print("%d of %d trees, sizes %.2f to %.2f" % [stand.size(), G.trees.size(), stand.map(func(t: Array) -> float: return t[2]).min(), stand.map(func(t: Array) -> float: return t[2]).max()])
	if stand.size() != G.trees.size(): print("FAIL trees"); fail += 1
	var before := 0
	for k in g.trees: before += k.size()
	g._plant(g.trees, G.trees[0][0] + 4.0, G.trees[0][1], 1.0, WorldGenerator.LEAFY)
	var after := 0
	for k in g.trees: after += k.size()
	if after != before: print("FAIL a stray tree in the park"); fail += 1
	var square := WorldGenerator.pts(D.gardens[1].shape).slice(0, -1)  # paved ground is street to everything but what belongs on it
	var r := Rect2(square[0], Vector2.ZERO)
	for q in square: r = r.expand(q)
	g.squares = [square]
	for c in g._cells(r): g.corner_grid[c] = [square]
	Gardens.draw(g)
	var beds := 0
	for i in g.out.inst:
		if i.cls != WorldGenerator.BED: continue
		beds += 1
		var out: Array = i.xforms.filter(func(t: Transform3D) -> bool: return not G.beds.any(func(b: Array) -> bool: return WorldGenerator.in_poly(Vector2(t.origin.x, t.origin.z), WorldGenerator.pts(b))))
		print(i.xforms.size(), " plants, ", out.size(), " outside")
		if out.size() or i.xforms.size() < 500: print("FAIL flowers"); fail += 1
	if beds != 2: print("FAIL beds ", beds); fail += 1
	if not g.out.inst.any(func(i: Dictionary) -> bool: return i.cls == WorldGenerator.LEAF and i.xforms.size() > 50): print("FAIL hedges"); fail += 1
	if g.fountains.size() != 1: print("FAIL fountains"); fail += 1
	else:
		var f := g.fountains[0]
		var top := -INF
		for v: Vector3 in g.geo[WorldGenerator.SOLID][0]: if Vector2(v.x - f.x, v.z - f.z).length() < 3.0: top = maxf(top, v.y - f.y)
		if absf(top - 5.86) > .05: print("FAIL the fountain is %.2f m" % top); fail += 1
		if Fountain.sound(f, Vector2(f.x + 5, f.z), 200) < .5 or Fountain.sound(f, Vector2(f.x + 5, f.z), 20) or Fountain.sound(f, Vector2(f.x + 60, f.z), 200) or Fountain.sound(Vector3.INF, Vector2.ZERO, 200): print("FAIL its sound"); fail += 1
	var lamps := Gardens.lamps(g, G)
	print(lamps.size(), " lamps")
	if lamps.size() < 15 or lamps.size() > 45 or g.out.signs.size() != lamps.size() + D.gardens[1].masts.size() or lamps.any(func(q: Vector2) -> bool: return g.in_street(q, .3)): print("FAIL lamps"); fail += 1
	var limes: Array = g.out.inst.filter(func(i: Dictionary) -> bool: return i.cls == WorldGenerator.LEAF and i.xforms[0].origin.y - g.height(i.xforms[0].origin.x, i.xforms[0].origin.z) > 2.0)
	var stood: int = limes.map(func(i: Dictionary) -> int: return i.xforms.size()).reduce(func(a: int, b: int) -> int: return a + b, 0)
	print(stood, " clipped limes on Hovrättstorget")
	if stood < 10: print("FAIL limes"); fail += 1
	print("PASS" if fail == 0 else "FAIL")
	quit(fail)
