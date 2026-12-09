extends SceneTree
# The weather and the midges: U steps through all eight weathers, and a long winter has both snowfall and dry spells. godot --headless --path game -s tests/test_weather.gd

func _init() -> void:
	var st := {hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, season = 5}
	var at = load("res://atmosphere.gd").new(st, null, null)
	var ok := true
	var names := []
	for i in 8:
		at.set_weather_now()
		names.append(at.weather_name())
	print("U steps: ", names)
	ok = ok and names == ["Molnigt", "Mulet", "Snöfall", "Snöfall, klart", "Snöfall, halvklart", "Dimma", "Klart", "Halvklart"]
	st.season = 0
	at.set_weather_now(); at.set_weather_now(); at.set_weather_now()  # Halvklart -> Molnigt -> Mulet -> the fifth weather
	print("summer's fifth weather: ", at.weather_name())
	ok = ok and at.weather_name() == "Regn"
	st.season = 5
	st.precip = 0.0; st.fog = 0.0; at.precip_to = 0.0; at.fog_to = 0.0
	at.wrng.seed = 7
	var snowing := 0.0
	var steps := 0
	for k in 20000:  # about 23 game days in 100 s steps
		at.step(100.0)
		steps += 1
		if st.precip > .5: snowing += 1
	print("winter: snowing %.0f %% of the time" % (100.0 * snowing / steps))
	ok = ok and snowing > 0 and snowing < steps * .6
	# midges: thick on a still July evening in the fjäll, thin in Moheda unless by water, none in winter, gone in wind or rain
	var fj := Swarm.amount(195, 21.0, 1.0, 0.0, 68.0, 0.0)
	var mo := Swarm.amount(195, 21.0, 1.0, 0.0, 57.0, 0.0)
	var mw := Swarm.amount(195, 21.0, 1.0, 0.0, 57.0, 1.0)
	print("midges: fjäll %.2f, Moheda %.2f, by water %.2f" % [fj, mo, mw])
	ok = ok and fj > .9 and mo < .3 and mw > mo and Swarm.amount(20, 21.0, 1.0, 0.0, 68.0, 0.0) == 0.0
	ok = ok and Swarm.amount(195, 21.0, 9.0, 0.0, 68.0, 0.0) == 0.0 and Swarm.amount(195, 21.0, 1.0, 1.0, 68.0, 0.0) == 0.0
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
