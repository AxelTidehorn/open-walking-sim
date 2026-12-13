extends SceneTree
# map.gd's contours: marching squares over a cone 100 m high, 6 m grid, every 20 m. Each segment lies on its level's circle, and every
# level crosses. godot --headless --script tests/test_map.gd (project imported once)


func _initialize() -> void:
	var n := 101
	var h := PackedFloat32Array()
	for j in n:
		for i in n: h.append(100.0 - Vector2(i - 50, j - 50).length() * 6.0 / 3.0)  # falls 1 m in 3: radius = (100 - level) * 3
	var c := Map.contours(h, n, -300.0, 6.0, 0.0, 20.0, 300.0)
	var segs: PackedVector2Array = c[0]
	var lv: PackedFloat32Array = c[1]
	var worst := 0.0
	var seen := {}
	for s in lv.size():
		seen[lv[s]] = true
		for q in [segs[s * 2], segs[s * 2 + 1]]: worst = maxf(worst, absf(q.length() - (100.0 - lv[s]) * 3.0))
	print("%d segments, worst off the circle %.2f m, levels %s" % [lv.size(), worst, seen.keys()])
	var ok := lv.size() > 100 and worst < 1.0 and seen.has(20.0) and seen.has(80.0) and segs.size() == lv.size() * 2
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
