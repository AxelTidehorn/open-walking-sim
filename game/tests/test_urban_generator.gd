extends SceneTree
# Real generator, same synthetic compact world, only opt-in district differs.
const Fixture := preload("res://experiments/urban_fixture.gd")
func _init() -> void:
	var a := WorldGenerator.new()
	var a_data := Fixture.data()
	var w1 := a.build(a_data)
	var b := WorldGenerator.new()
	b.urban_district = Fixture.DISTRICT
	var b_data := Fixture.data()
	var w2 := b.build(b_data)
	var fail := 0
	if a.urban_report != {}: print("FAIL default opt-in"); fail += 1
	if w1.solids != w2.solids or w2.solids.size() != 9:
		print("FAIL footprints changed or missing"); fail += 1
	var rows: Dictionary = b.urban_report.get("rows", {})
	if rows.size() != 8 or b.urban_report.get("groups", []).size() != 2:
		print("FAIL expected two urban rows of four: ", b.urban_report); fail += 1
	if a.plots.size() <= b.plots.size() or not b.plots.has(8) or b.plots.size() != 1:
		print("FAIL suburban plot not preserved, or urban plots remain: ", a.plots.size(), " -> ", b.plots.size()); fail += 1
	for i in rows:
		if not rows[i].get("applied", false) or not rows[i].get("plot_suppressed", false):
			print("FAIL candidate was not applied: ", i); fail += 1
		if rows[i].get("facade_recipe", "") not in ["brick", "plaster"] or rows[i].get("street_bands", 0) != 1 or rows[i].get("shallow_entries", 0) != 1:
			print("FAIL urban facade treatment: ", rows[i]); fail += 1
		if b_data.b[i][2] != Fixture.data().b[i][2]:
			print("FAIL inference overwrote map observation: ", i); fail += 1
		if b_data.b[i][2] > 0 and not is_equal_approx(w1.solid_h[i][1], w2.solid_h[i][1]):
			print("FAIL mapped wall heights altered: ", i); fail += 1
		if b_data.b[i][2] == 0 and (not rows[i].inferred_levels_applied or
				not is_equal_approx(w2.solid_h[i][1], float(rows[i].suggested_levels) * WorldGenerator.FH)):
			print("FAIL inferred height was not applied: ", i); fail += 1
	if not is_equal_approx(w1.solid_h[8][1], w2.solid_h[8][1]):
		print("FAIL independent house height changed"); fail += 1
	# Explicit mapped plaza surfaces, no generated paving across the control park.
	var ground := Fixture.data()
	ground.b[0].append("flats")  # an explicitly recorded use must not get a fallback facade
	ground.poi.append(["cafe", "Fixture cafe", -36.0, -11.0])  # named POI on row 3
	ground.areas.append(["asphalt", Fixture.rect(47, 10, 15, 15)])
	ground.areas.append(["gravel", Fixture.rect(47, -35, 15, 15)])
	var c := WorldGenerator.new()
	c.urban_district = Fixture.DISTRICT
	c.build(ground)
	for i in [0, 3]:
		var row: Dictionary = c.urban_report.rows.get(i, {})
		if not row.get("applied", false) or row.has("facade_recipe") or row.has("shallow_entries"):
			print("FAIL known-use/POI facade precedence: ", row); fail += 1
	if c.urban_report.rows.get(3, {}).get("inferred_levels_applied", false):
		print("FAIL named POI inferred levels"); fail += 1
	for q in [Vector2(54, 17), Vector2(54, -27)]:
		if c.ground_kind(q.x, q.y) != "road" or not c.in_street(q, 0.0):
			print("FAIL mapped plaza ground/clearance: ", q); fail += 1
	if c.ground_kind(10, 45) != "grass": print("FAIL park ground paved"); fail += 1
	if w2.meshes.is_empty(): print("FAIL missing geometry"); fail += 1
	print("Fixture: ", w2.solids.size(), " buildings, ", a.plots.size(), " -> ", b.plots.size(), " plots; ",
		rows.size(), " frontage candidates")
	print("PASS" if fail == 0 else "FAILED")
	quit(fail)
