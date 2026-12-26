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
		if b_data.b[i][2] != Fixture.data().b[i][2]:
			print("FAIL inference overwrote map observation: ", i); fail += 1
		if b_data.b[i][2] > 0 and not is_equal_approx(w1.solid_h[i][1], w2.solid_h[i][1]):
			print("FAIL mapped wall heights altered: ", i); fail += 1
		if b_data.b[i][2] == 0 and (not rows[i].inferred_levels_applied or
				not is_equal_approx(w2.solid_h[i][1], float(rows[i].suggested_levels) * WorldGenerator.FH)):
			print("FAIL inferred height was not applied: ", i); fail += 1
	if not is_equal_approx(w1.solid_h[8][1], w2.solid_h[8][1]):
		print("FAIL independent house height changed"); fail += 1
	if w2.meshes.is_empty(): print("FAIL missing geometry"); fail += 1
	print("Fixture: ", w2.solids.size(), " buildings, ", a.plots.size(), " -> ", b.plots.size(), " plots; ",
		rows.size(), " frontage candidates")
	print("PASS" if fail == 0 else "FAILED")
	quit(fail)
