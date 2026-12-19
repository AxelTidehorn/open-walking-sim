extends SceneTree
# The weather and the midges: U steps through all eleven weathers (four kinds of rain or snow), and a long winter has both snowfall and dry spells. godot --headless --path game -s tests/test_weather.gd

func _init() -> void:
	var st := {hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, season = 5}
	var at = load("res://atmosphere.gd").new(st, null, null)
	var ok := true
	var names := []
	for i in 11:
		at.set_weather_now()
		names.append(at.weather_name())
	print("U steps: ", names)
	ok = ok and names == ["Molnigt", "Mulet", "Lätt snöfall", "Snöfall", "Snöbyar", "Yrsnö", "Snöfall, klart", "Snöfall, halvklart", "Dimma", "Klart", "Halvklart"]
	st.season = 0
	at.set_weather_now(); at.set_weather_now()  # Halvklart -> Molnigt -> Mulet, then summer's four rains
	var rains := []
	for i in 4:
		at.set_weather_now()
		rains.append(at.weather_name())
	print("summer's rains: ", rains)
	ok = ok and rains == ["Duggregn", "Regn", "Regnskurar", "Skyfall"]
	# the ground after rain: wet within the hour of rain, still damp an hour after, dry a day later; the same at any step length
	var wet := []
	for dt in [10.0, 300.0]:
		st.hour = 12.0; st.moist = 0.0; st.precip = .8; st.cover = .95; at.precip_to = .8; at.target = .95; at.spell = .8; at.next = 1e9
		for i in int(3600 / dt): at.step(dt)
		var soaked: float = st.moist
		st.precip = 0.0; at.precip_to = 0.0; at.spell = 0.0
		for i in int(3600 / dt): at.step(dt)
		var after: float = st.moist
		for i in int(23 * 3600 / dt): at.step(dt)
		wet.append([soaked, after, st.moist])
	print("moist: soaked, an hour after, a day after (10 s, 300 s steps): ", wet)
	for w in wet: ok = ok and w[0] > .7 and w[1] > .3 and w[1] < w[0] and w[2] < .1
	ok = ok and absf(wet[0][1] - wet[1][1]) < .03
	st.season = 5; at.next = 0.0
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
