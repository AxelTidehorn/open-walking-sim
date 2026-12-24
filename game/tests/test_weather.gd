extends SceneTree
# The weather and the midges: U steps through all twelve weathers (four kinds of rain or snow, and a hot or bitter high), and a long winter has both snowfall and dry spells. godot --headless --path game -s tests/test_weather.gd

func _init() -> void:
	var st := {hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, season = 5}
	var at = load("res://atmosphere.gd").new(st, null, null)
	var ok := true
	var names := []
	for i in 12:
		at.set_weather_now()
		names.append(at.weather_name())
	print("U steps: ", names)
	ok = ok and names == ["Molnigt", "Mulet", "Lätt snöfall", "Snöfall", "Snöbyar", "Yrsnö", "Snöfall, klart", "Snöfall, halvklart", "Dimma", "Bitande kallt", "Klart", "Halvklart"]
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
	ok = _temperature() and _showers() and _steam() and _light() and _thunder() and _calendar() and _phases() and _wind() and _aurora() and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _check(good: bool, what: String) -> bool:
	if not good: print("FAIL ", what)
	return good


func _calendar() -> bool:  # #80: midnight is the next day, the look follows the date, rest crosses midnight with the weather going on
	var A = load("res://atmosphere.gd")
	var ok := true
	for high in [false, true]:
		for i in A.SEASONS.size(): ok = _check(A.season_on(A.day_of(i, high), high) == i, "season %d is not its own day's" % i) and ok
		var turns := 0
		for d in range(1, 366): turns += int(A.season_on(d, high) != A.season_on(d % 365 + 1, high))
		ok = _check(turns == A.SEASONS.size(), "the seasons change %d times a year" % turns) and ok
		for i in A.SEASONS.size():  # its own day is that look alone
			var own: Dictionary = A.season_look(A.day_of(i, high), high)
			ok = _check(own.get("ramps", []) == A.SEASONS[i].get("ramps", []) and own.heat == A.SEASONS[i].heat and own.name == A.SEASONS[i].name, "season %d on its own day" % i) and ok
		for d in range(1, 366):  # and between them nothing leaps
			var one: Dictionary = A.season_look(d, high)
			var two: Dictionary = A.season_look(d % 365 + 1, high)
			for k in ["snow", "gm", "lm", "bare", "leaf", "litter", "heat", "wet", "dirt", "hot"]:
				ok = _check(absf(one.get(k, 0.0) - two.get(k, 0.0)) < .12, "day %d: %s goes from %s to %s" % [d, k, one.get(k, 0.0), two.get(k, 0.0)]) and ok
	var st := {hour = 23.9, cover = .3, precip = 0.0, fog = 0.0, season = 0}
	var a = A.new(st, null, null)
	ok = _check(a.today() == 186, "no day of its own is not the season's") and ok
	a.step(720.0)
	ok = _check(st.day == 187 and absf(st.hour - .1) < .001 and st.season == 0, "midnight: %s" % st) and ok
	a.rest(12.0)
	ok = _check(st.day == 187 and st.hour == 12.0, "rest the same day: %s" % st) and ok
	a.rest(4.0)
	ok = _check(st.day == 188 and st.hour == 4.0, "rest over midnight: %s" % st) and ok
	a.rest(4.0)
	ok = _check(st.day == 189 and st.hour == 4.0, "resting until the hour it is did not take a day") and ok
	for i in 29: a.rest(12.0); a.rest(4.0)
	ok = _check(st.day == 218 and st.season == 1, "a month on it is not late summer: %s" % st) and ok
	st.day = 365; st.season = A.season_on(365)
	a.rest(12.0); a.rest(4.0)
	ok = _check(st.day == 1 and st.season == 5, "New Year: %s" % st) and ok
	var dawn: float = A.sun_at(186, -4.5, true)
	var dusk: float = A.sun_at(186, -4.5, false)
	ok = _check(dawn > 1.0 and dawn < 5.0 and dusk > 21.0 and dusk < 24.0, "dawn %.2f, dusk %.2f in Småland in July" % [dawn, dusk]) and ok
	var lat: float = A.lat
	A.lat = 68.0
	ok = _check(is_nan(A.sun_at(172, -4.5, true)) and is_nan(A.sun_at(172, -4.5, false)), "a blue hour under the midnight sun") and ok
	A.lat = lat
	return ok


func _temperature() -> bool:  # build 40: ordinary days are ordinary, a lasting high is not, and it goes with the clouds
	var A = load("res://atmosphere.gd")
	var lat: float = A.lat
	A.lat = 57.0
	var st := {hour = 14.0, cover = .05, precip = 0.0, fog = 0.0, moist = 0.0, odd = 0.0, season = 0, day = 200}
	var a = A.new(st, null, null)
	var got := []
	for d in [[200, 0], [25, 5], [115, 7]]:  # July, January, April
		st.day = d[0]; st.season = d[1]
		for odd in [0.0, a.high_odd()]:
			st.odd = odd
			got.append([roundi(a.temp()), snappedf(a.dusty(), .01), snappedf(a.bitter(), .01)])
	print("degrees, dusty, bitter; July, January and April, ordinary and in a long high: ", got)
	var ok: bool = got[0][1] < .2 and got[1][1] > .8 and got[2][2] < .2 and got[3][2] > .6 and got[4] == got[5] and got.all(func(g: Array) -> bool: return g[1] * g[2] == 0.0)
	st.day = 25; st.season = 5; st.odd = 0.0; a.phase = 0; a.left = 1e9
	for k in 48: st.day = 25; a.step(3600.0)
	ok = _check(st.odd < -9.0, "two days of winter high bring the cold (%.1f)" % st.odd) and ok
	a.phase = 2; a.left = 1e9
	for k in 48: st.day = 25; a.step(3600.0)
	ok = _check(st.odd > -2.0, "the front takes it away (%.1f)" % st.odd) and ok
	st.precip = .8
	ok = _check(a.temp() <= 1.0, "snow falls in the cold") and ok
	st.day = 200; st.season = 0; st.odd = 9.0; st.cover = .9
	ok = _check(a.dusty() == 0.0, "no dust in the rain") and ok
	A.lat = lat
	return _check(ok, "temperature")


func _showers() -> bool:  # build 41: a shower towers up before it falls, draws off after it, and the cloud never jumps from one side to the other
	var A = load("res://atmosphere.gd")
	var st := {hour = 12.0, cover = .05, precip = 0.0, fog = 0.0, moist = 0.0, season = 0, day = 200}
	var a = A.new(st, null, null)
	a.wrng.seed = 3
	st.cover = .05; a.settle(); st.odd = 0.0
	var names := []
	for i in 13:
		a.set_weather_now()
		names.append(a.weather_name())
		if names[-1] == "Åskluft": break
	var ok := _check(names[-1] == "Åskluft" and a.bank == 1.0 and st.precip == 0.0, "U does not come to a shower on its way: %s" % [names])
	a.next = 1e9
	var wet_at := -1
	var gone_at := -1
	var was: float = a.bank
	var leap := 0.0
	for k in 1200:  # ten hours in half minutes
		a.step(30.0)
		if k * 30 == 1800: a.spell = 0.0; a.precip_to = 0.0  # one shower is enough
		if wet_at < 0 and st.precip > .5: wet_at = k * 30
		if gone_at < 0 and a.bank < -.5: gone_at = k * 30
		leap = maxf(leap, absf(a.bank - was))
		was = a.bank
	print("a shower: rain after %d s, drawn off after %d s, largest step %.2f" % [wet_at, gone_at, leap])
	ok = _check(wet_at > 600 and gone_at > wet_at and leap < .4 and absf(a.bank) < .01, "the shower's course") and ok
	return _check(a.washed() == 0.0, "the air is still washed ten hours later") and ok


func _steam() -> bool:  # build 42: only sun on a warm road still wet, and only near the walker does the map say road
	var A = load("res://atmosphere.gd")
	var at := func(change: Dictionary) -> float:
		var st := {hour = 14.0, cover = .2, precip = 0.0, fog = 0.0, moist = .7, season = 0, day = 200}
		st.merge(change, true)
		return A.new(st, null, null).steam()
	var ok := _check(at.call({}) > .8, "no steam after a summer shower: %.2f" % at.call({}))
	for no in [{moist = 0.0}, {precip = .8}, {cover = .95}, {hour = 23.5}, {day = 25, season = 5}, {day = 300, season = 3}]:
		ok = _check(at.call(no) < .05, "steam %s" % no) and ok
	return ok


func _light() -> bool:  # build 43: of the daylight little is only grey, never for long at a time, and a real cold or heat comes by itself but seldom
	var A = load("res://atmosphere.gd")
	var ok := true
	for d in [15, 105, 200, 285]:  # January, April, July, October
		var st := {hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, moist = 0.0, odd = 0.0, parch = 0.0, rain_kind = 1, day = d, season = A.season_on(d)}
		var a = A.new(st, null, null)
		a.wrng.seed = 5
		a.settle()
		var light := 0
		var flat := 0
		var run := 0
		var longest := 0
		var extreme := 0
		for q in 4 * 24 * 90:  # ninety days in quarters of an hour
			for k in 6: a.step(150.0)
			if q % 96 == 0: st.day = d; st.season = A.season_on(d)
			if A.sun_pos(d, st.hour).x < -4.0: continue
			light += 1
			var grey: bool = a.open_cover() > .65 and st.precip < .2 and st.fog < .4 and absf(a.bank) < .4
			flat += int(grey)
			run = run + 1 if grey else 0
			longest = maxi(longest, run)
			extreme += int(a.dusty() > .5 or a.bitter() > .5)
		print("light on day %d: %d %% only grey, at most %.1f h on end, %d %% hot or bitter" % [d, 100 * flat / light, longest / 4.0, 100 * extreme / light])
		ok = _check(100 * flat / light < 16 and longest / 4.0 < 10.0, "too much grey on day %d" % d) and ok
		ok = _check(100 * extreme / light < 25 and (extreme > 0 or d in [105, 285]), "heat or cold on day %d" % d) and ok
	return ok


func _thunder() -> bool:  # build 44: lightning only by a warm shower, one flash at a time with time between, the sound after it and later the farther off
	var A = load("res://atmosphere.gd")
	var ok := true
	for c in [[200, 0, 1.0, true, 5.0], [200, 0, 1.0, false, -3.0], [200, 0, 0.0, false, 5.0], [25, 5, 1.0, false, 5.0]]:  # day, season, bank, thunder, degrees over normal
		var a = A.new({hour = 15.0, cover = .5, precip = 0.0, fog = 0.0, moist = 0.0, odd = c[4], rain_kind = 2, day = c[0], season = c[1]}, null, null)
		a.lrng.seed = 2
		a.bank = c[2]
		var last := -99.0
		var least := 99.0
		var heard := 0
		var was := 0.0
		for i in 6000:  # ten minutes
			a.blow(.1)
			if a.flash > was + .1:
				least = minf(least, i * .1 - last)
				last = i * .1
			was = a.flash
			while a.rumbles.size() and a.rumbles[0][0] <= 0.0:
				a.rumbles.pop_front()
				heard += 1
				ok = _check(i * .1 - last > 1.9, "thunder %.1f s after the flash" % (i * .1 - last)) and ok
		ok = _check((heard > 8) == c[3] and (heard == 0 or least > 20.0), "day %d, bank %.0f: %d claps, %.0f s between" % [c[0], c[2], heard, least]) and ok
	return ok


func _phases() -> bool:  # D-017: the weather comes in a course over days: rain out of gathered cloud, fog in the morning only, and it is taken up again where it was
	var A = load("res://atmosphere.gd")
	var ok := true
	for s in [[0, 186, 5, 20], [2, 274, 8, 28], [5, 20, 12, 40]]:  # season, day, the share of wet hours in % at least and at most
		var st := {hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, moist = 0.0, season = s[0]}
		var a = A.new(st, null, null)
		a.wrng.seed = 7
		var covers := []
		var wet := 0
		var fog := 0
		var spells := 0
		var sudden := 0
		var late := 0
		var was := false
		for h in 24 * 100:
			for k in 30: a.step(120.0)
			st.season = s[0]; st.day = s[1]  # the same day over and over
			var rains: bool = st.precip > .2
			wet += int(rains)
			if rains and not was:
				spells += 1
				if covers.slice(-3).max() < .5: sudden += 1
			was = rains
			covers.append(st.cover)
			fog += int(st.fog > .5)
			late += int(st.fog > .5 and (st.hour > 10.5 or st.hour < 1.0))
		ok = _check(wet >= 24 * s[2] and wet <= 24 * s[3], "%s: wet %d %% of the time" % [A.SEASONS[s[0]].name, wet / 24]) and ok
		ok = _check(fog > 0 and late == 0, "%s: fog %d h, %d of them at the wrong time of day" % [A.SEASONS[s[0]].name, fog, late]) and ok
		if s[0] != 5: ok = _check(spells > 20 and sudden <= spells / 20, "%s: %d of %d rains out of a clear sky" % [A.SEASONS[s[0]].name, sudden, spells]) and ok  # light snow may
	var st := {hour = 12.0, cover = .95, precip = .8, rain_kind = 1, fog = 0.0, season = 0}
	var a = A.new(st, null, null)
	a.phase = 2; a.kind = 3; a.left = 7200.0; a.dry = 0.0
	var b = A.new(st, null, null)
	b.settle(JSON.parse_string(JSON.stringify(a.coming())))
	ok = _check(b.phase == 2 and b.kind == 3 and b.left == 7200.0 and b.dry == 0.0, "the course was not taken up again: %s" % b.coming()) and ok
	b.settle({target = .2, phase = 99.0, kind = -4.0, left = 1e30, dry = -1.0})
	ok = _check(b.phase == A.PHASES.size() - 1 and b.kind == 0 and b.left <= 4e5 and b.dry == 0.0, "a damaged course: %s" % b.coming()) and ok
	b.settle({target = .9})
	ok = _check(b.phase == 2 and b.left > 0.0, "a save from before phases, in rain: %s" % b.coming()) and ok
	return ok


func _wind() -> bool:  # #56: one wind for all; what it carries follows it at any frame rate, stands still in a pause and never jumps when it turns
	var A = load("res://atmosphere.gd")
	var ok := true
	var ends := []
	for hz in [30, 60]:
		var a = A.new({hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, season = 0}, null, null)
		a.wind = Vector2(4, -3); a.wind_to = a.wind
		for i in 10 * hz: a.blow(1.0 / hz)
		ends.append([Vector2(a.drift_x, a.drift_z), a.sway, a.gust])
	ok = _check((ends[0][0] - Vector2(40, A.DRIFT_WRAP - 30)).length() < .1 and (ends[0][0] - ends[1][0]).length() < .1 and absf(ends[0][1] - ends[1][1]) < .01 and absf(ends[0][2] - ends[1][2]) < .01, "drift at 30 and 60 Hz: %s" % [ends]) and ok
	var b = A.new({hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, season = 0}, null, null)
	b.blow(5.0)
	var held := [b.drift_x, b.sway, b.gust]
	b.blow(0.0)
	ok = _check(held == [b.drift_x, b.sway, b.gust], "the wind blows in a pause") and ok
	b.wind = Vector2(8, 0); b.wind_to = Vector2(-8, 0); b.next = 1e9  # a full turn about, at the game clock's 20x and 60 Hz
	b.drift_x = 5000.0
	var worst := 0.0
	var before: float = b.drift_x
	for i in 60 * 120:
		b.step(20.0 / 60.0); b.blow(1.0 / 60.0)
		worst = maxf(worst, absf(b.drift_x - before))
		before = b.drift_x
	ok = _check(worst < 8.1 / 60.0 and b.wind.x < -7.9 and b.wind.is_finite(), "turning about: worst step %.3f m, wind %s" % [worst, b.wind]) and ok
	b.wind = Vector2.ZERO; b.wind_to = Vector2.ZERO
	var still: float = b.drift_x
	b.blow(10.0)
	ok = _check(b.drift_x == still, "a calm carries things") and ok
	for box in [[32.0, .1], [32.0, .3], [32.0, .12], [32.0, .5], [26.0, .1], [12.0, .15]]:  # snow.gdshader, leaves, motes: the wrap is whole boxes at their share
		var n: float = A.DRIFT_WRAP * box[1] / box[0]
		ok = _check(absf(n - roundf(n)) < 1e-6, "the wrap jumps in a box of %s m" % box[0]) and ok
	var was: bool = A.fjall
	A.fjall = false
	ok = _check(A.wind_sound(1.0) < A.wind_sound(6.0) and A.wind_sound(6.0) < A.wind_sound(11.0) and A.wind_sound(11.0) < 1.0, "the sound does not follow the wind") and ok
	A.fjall = was
	return ok


func _aurora() -> bool:  # northern lights: only in the north, in the dark, without fog; now and then, and the weather's own dice do not notice
	var A = load("res://atmosphere.gd")
	var ok := true
	var was: float = A.lat
	A.lat = 67.9
	ok = _check(A.aurora_seen(-20.0, 0.0) == 1.0 and A.aurora_seen(-3.0, 0.0) == 0.0 and A.aurora_seen(-20.0, 1.0) == 0.0, "Sälka's sky") and ok
	A.lat = 57.0
	ok = _check(A.aurora_seen(-20.0, 0.0) == 0.0, "northern lights in Småland") and ok
	A.lat = was
	var a = A.new({hour = 12.0, cover = .3, precip = 0.0, fog = 0.0, season = 5}, null, null)
	a.arng.seed = 3
	var share := 0.0
	var jump := 0.0
	var before := 0.0
	for i in 40000:
		a.step(60.0)
		if a.aurora > .3: share += 1.0 / 40000
		jump = maxf(jump, absf(a.aurora - before))
		before = a.aurora
	print("northern lights: %.0f %% of the dark" % (100 * share))
	return _check(share > .05 and share < .3 and jump < .07, "share %.2f, jump %.2f" % [share, jump]) and ok
