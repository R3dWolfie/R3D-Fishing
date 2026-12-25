extends Bot
## tools/test.sh waves: the sea of every day. The same sum in the shader and in Ocean, quiet at
## home and round houses, rolling further out, and everything that floats stays where it belongs.

const FAR_OUT := Vector3(-230, 0, -360)


func _ready() -> void:
	await start()
	Net.play_solo()
	await get_tree().process_frame
	for rule: Array in [["scary", false], ["hunger", 0.0], ["thirst", 0.0], ["free_building", true]]:
		Net.set_rule(rule[0], rule[1])
	world.lurker.set_physics_process(false)
	await wait(0.3)
	_same_sum()
	_names_apart()
	_quiet_and_open()
	_floats()
	await _houses()
	await _moored()
	await _swims()
	await _nuts()
	_rings()
	_storm_is_day()
	_quick()
	finish()


## A moment of a day with or without a storm.
func _moment(storm: bool, part := 0.42) -> float:
	for day in range(2, 600):
		var now := Clock.DAY * (day + part)
		var wet := Weather.intensity(now)
		if wet > 0.92 if storm else wet <= 0.0:
			return now
	return 0.0


## One statement out of a shader, worked out by Godot itself.
func _sum(text: String, names: PackedStringArray, values: Array) -> float:
	var e := Expression.new()
	if e.parse(text, names) != OK:
		check(false, "can't read: %s (%s)" % [text, e.get_error_text()])
		return NAN
	return float(e.execute(values))


## A name in the shared shader code that's also a uniform of a shader that uses it: the graphics
## card would quietly take the uniform. Nothing without a screen would tell us.
func _names_apart() -> void:
	var locals := RegEx.create_from_string("\\b(?:float|int|bool|vec[234]|ivec[234]|mat[34])\\s+(\\w+)\\s*(?==|;|,|\\)|\\[)")
	var uniforms := RegEx.create_from_string("(?m)^\\s*(?:instance |global )?uniform\\s+\\w+\\s+(\\w+)")
	var shared := {}
	for file: String in ["sea_level", "sea_light", "sea_rain", "great_water", "calm_patch", "calm_mirror"]:
		var text := FileAccess.get_file_as_string("res://shaders/%s.gdshaderinc" % file)
		var own := {}
		for m in uniforms.search_all(text):
			own[m.get_string(1)] = true
		shared[file] = []
		for line in text.split("\n"):
			for m in locals.search_all(line.get_slice("//", 0)):
				if not own.has(m.get_string(1)) and not line.begins_with("const"):
					shared[file].append(m.get_string(1))
	var bad := []
	var seen := 0
	for dir: String in ["res://shaders", "res://src/races"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gdshader"):
				continue
			var text := FileAccess.get_file_as_string(dir.path_join(f))
			for file: String in shared:
				if not text.contains(file + ".gdshaderinc"):
					continue
				seen += 1
				for m in uniforms.search_all(text):
					if m.get_string(1) in shared[file]:
						bad.append("%s: %s" % [f, m.get_string(1)])
	check(seen > 20 and bad.is_empty(), "no shader has a uniform with a name out of the shared code (%d looked at)  %s" % [seen, ", ".join(bad)])


func _between(text: String, from: String, to: String) -> String:
	var a := text.find(from)
	if a < 0:
		return ""
	a += from.length()
	return text.substr(a, text.find(to, a) - a).strip_edges()


func _same_sum() -> void:
	var text := FileAccess.get_file_as_string("res://shaders/sea_level.gdshaderinc")
	var rows := _between(text, "const vec3 SEA_ROWS[8] = {", "};").split("vec3(", false)
	var same := rows.size() == 8
	for i in mini(rows.size(), 8):
		var three := rows[i].replace(")", "").split(",", false)
		same = same and Vector3(three[0].to_float(), three[1].to_float(), three[2].to_float()).is_equal_approx(Ocean.ROWS[i])
	check(same, "the shader has the same eight waves")
	var small := _between(text, "float sea_small(vec2 p) {\n\treturn ", ";").replace("p.x", "px").replace("p.y", "py").replace("\n", " ").replace("\t", " ")
	var turn := _between(_between(text, "float sea_roll(", "\n}"), "float c = ", ";").replace("dot(p, row.xy)", "(px * rx + py * ry)").replace("row.z", "rz").replace("now_.y", "swing")
	var sharp := _between(text, "float sharp = ", ";").replace("row.z", "rz").replace("now_.x", "tall")
	var one := _between(_between(text, "float sea_roll(", "\n}"), "sum += ", ";").replace("now_.x", "tall")
	check(small.begins_with("0.16") and turn.begins_with("cos") and sharp.begins_with("min") and one.begins_with("tall"), "the sums can be read")
	var worst := 0.0
	var most := 0.0
	var keep := Ocean.clock
	for t: float in [_moment(true), _moment(false), _moment(true) + 7.3, 123456.7]:
		Ocean.stir(t)
		for spot: Vector2 in [Vector2(0, -61), Vector2(-230, -360), Vector2(310, -290), Vector2(-420, 300), Vector2(140, -110), Vector2(-95, -140)]:
			var sum := _sum(small, ["px", "py", "wave_time"], [spot.x, spot.y, t])
			var quiet := SeaBed.quiet_at(spot.x, spot.y)
			for i in 8:
				var row: Vector3 = Ocean.ROWS[i]
				var c := _sum(turn, ["px", "py", "rx", "ry", "rz", "swing"], [spot.x, spot.y, row.x, row.y, row.z, Ocean._where[i]])
				var q := _sum(sharp, ["rz", "tall"], [row.z, Ocean._high[i]])
				sum += quiet * _sum(one, ["tall", "seen", "c", "sharp"], [Ocean._high[i], 1.0, c, q])
			worst = maxf(worst, absf(sum - Ocean.height(spot.x, spot.y)))
			most = maxf(most, absf(sum))
	check(worst < 0.0005 and most > 0.4, "and says the same as Ocean at many places and times (off by %.5f, as high as %.2f)" % [worst, most])
	Ocean.stir(keep)


func _highest(at: Vector2, from: float, seconds := 40.0) -> float:
	var top := 0.0
	var t := from
	while t < from + seconds:
		Ocean.stir(t)
		top = maxf(top, absf(Ocean.height(at.x, at.y)))
		t += 0.23
	return top


func _quiet_and_open() -> void:
	SeaBed.settle(world, 0.0, true)
	var keep := Ocean.clock
	var storm := _moment(true)
	var home := 0.0
	for i in 16:
		for far: float in [40.0, 62.0, 94.0]:
			var at := SeaBed.HOME + Vector2.from_angle(TAU * i / 16.0) * far
			home = maxf(home, _highest(at, storm, 20.0))
	check(home <= 0.345, "60 m round home it never stands higher than it always did, not in a storm (%.3f)" % home)
	var pier := _highest(Vector2(0, -61.5), storm)
	check(pier <= 0.345, "nor at the end of the pier (%.3f)" % pier)
	var out := _highest(Vector2(FAR_OUT.x, FAR_OUT.z), storm)
	var fair := _highest(Vector2(FAR_OUT.x, FAR_OUT.z), _moment(false))
	var dawn := _highest(Vector2(FAR_OUT.x, FAR_OUT.z), _moment(false, 0.005))
	check(out > 0.95 and out < 2.4, "far out it rolls in a storm (%.2f m)" % out)
	check(fair < out * 0.8 and fair > 0.40, "less in a fresh wind (%.2f m)" % fair)
	check(dawn < fair and dawn < 0.62, "and in the morning it's calm (%.2f m)" % dawn)
	var beach := 0.0
	for spot: Vector2 in [Vector2(-262, -48), Vector2(100, 88), Vector2(-150, 58)]:
		if world.terrain.height(spot.x, spot.y) > -2.5:
			beach = maxf(beach, SeaBed.quiet_at(spot.x, spot.y))
	check(beach < 0.35, "at other beaches little of it is left (%.2f)" % beach)
	Ocean.stir(storm)
	var slope := Ocean.slope(FAR_OUT.x, FAR_OUT.z)
	var by_hand := (Ocean.height(FAR_OUT.x + 0.3, FAR_OUT.z) - Ocean.height(FAR_OUT.x - 0.3, FAR_OUT.z)) / 0.6
	check(absf(slope.x - by_hand) < 0.05, "the slope is that of the water (%.3f, %.3f)" % [slope.x, by_hand])
	Ocean.stir(keep)


## A boat on the waves leans with them, swings, and stays on the water.
func _floats() -> void:
	var keep := Ocean.clock
	var t := _moment(true)
	var light := SeaFloat.new()
	var heavy := SeaFloat.new()
	var lean := [0.0, 0.0]
	var off := 0.0
	var far := [0.0, 0.0]
	for i in 1800:
		t += 1.0 / 60.0
		Ocean.stir(t)
		light.step(FAR_OUT, Basis.IDENTITY, 1.3, 0.8, 4.6, 0.36, 1.0 / 60.0)
		heavy.step(FAR_OUT, Basis.IDENTITY, 3.0, 1.8, 1.9, 0.62, 1.0 / 60.0)
		lean[0] = maxf(lean[0], light.lean.length())
		lean[1] = maxf(lean[1], heavy.lean.length())
		off = maxf(off, absf(light.rise(FAR_OUT)))
		far[0] += absf(light.lean.x)
		far[1] += absf(heavy.lean.x)
	check(lean[0] > 0.08 and lean[0] < 0.75, "a nutshell leans with the waves (%.2f)" % lean[0])
	check(far[1] < far[0], "a houseboat less (%.3f, %.3f a moment)" % [far[1] / 1800.0, far[0] / 1800.0])
	check(off < 0.45, "and lies on the water (%.2f m off at most)" % off)
	Ocean.stir(keep)


## What was built just above the water far out stays dry.
func _houses() -> void:
	var at := Vector3(-228, Pieces.level_y(0), -357)
	var before := SeaBed.quiet_at(at.x, at.z)
	var rows := []
	for i in 3:
		rows.append([900 + i, "floor", Pieces.cell_of(Vector3(at.x + i * 3.0, 0.1, at.z)), 0, Vector3.ZERO, 0.0, {}])
	world.base.load_state(rows)
	await wait(0.2)
	check(world.base.pieces.size() >= 3, "three floors far out (%d)" % world.base.pieces.size())
	SeaBed.settle(world, 0.0, true)
	var keep := Ocean.clock
	var p: Base.Piece = world.base.pieces.values()[0]
	var top := _highest(Vector2(p.pos.x, p.pos.z), _moment(true))
	check(before > 0.5 and top <= 0.345, "no wave gets to them (%.2f of the sea before, %.3f m now)" % [before, top])
	Ocean.stir(keep)
	world.base.load_state([])
	SeaBed.settle(world, 0.0, true)
	check(SeaBed.quiet_at(at.x, at.z) > 0.5, "gone, and it rolls again")


## Boats at home stay where they were moored.
func _moored() -> void:
	var keep := Clock.now
	Clock.now = _moment(true)
	var off := 0.0
	var tip := 0.0
	for i in 240:
		await get_tree().process_frame
		off = maxf(off, world.scenery._moored.position.distance_to(Scenery.BOAT_AT))
		tip = maxf(tip, world.scenery._moored.basis.get_euler().z)
	check(off < 1.1 and tip < 0.35, "the boat at the pier tugs at its rope and stays (%.2f m)" % off)
	Clock.now = keep


## Somebody floats far out in a storm: the sea lifts them, and their nose stays in the air.
func _swims() -> void:
	var keep := Clock.now
	Clock.now = _moment(true)
	await get_tree().process_frame
	me().teleport(FAR_OUT + Vector3.UP * (Ocean.height(FAR_OUT.x, FAR_OUT.z) - Player.FLOAT_AT))
	await wait(1.5)
	var under := 0.0
	var low := INF
	var high := -INF
	for i in 480:
		await get_tree().physics_frame
		under += float(me().under) / 480.0
		low = minf(low, me().global_position.y)
		high = maxf(high, me().global_position.y)
	check(me().swimming and high - low > 0.5, "a swimmer goes up and down with the waves (%.2f m)" % (high - low))
	check(under < 0.06, "and breathes (%.0f %% of the time under water)" % (under * 100.0))
	me().teleport(Scenery.SPAWN)
	Clock.now = keep
	await get_tree().process_frame


## A nut that floats far out in a storm stays at the surface while the sea goes up and down under it.
func _nuts() -> void:
	var keep := Clock.now
	Clock.now = _moment(true)
	await get_tree().process_frame
	var yard := world.shipyard
	var ship := yard._new_ship(61, FAR_OUT + Vector3.UP * (Ocean.height(FAR_OUT.x, FAR_OUT.z) - Ship.FLOAT_SET), 0.4, Ship.WALNUT)
	await wait(1.0)
	var worst := 0.0
	var low := INF
	var high := -INF
	var up := 0
	for i in 420:
		await get_tree().physics_frame
		ship.float_idle(1.0 / 60.0) if not ship.is_physics_processing() else null
		var sea := Ocean.height(ship.global_position.x, ship.global_position.z)
		worst = maxf(worst, absf(sea - Ship.FLOAT_SET - ship.global_position.y))
		low = minf(low, ship.global_position.y)
		high = maxf(high, ship.global_position.y)
		up += int(ship.at_surface())
	check(high - low > 0.6, "a nut goes up and down with the sea (%.2f m)" % (high - low))
	check(worst < 0.42 and up > 410, "and stays at the surface (%.2f m off at most, %d of 420)" % [worst, up])
	yard.ships.erase(61)
	ship.queue_free()
	Clock.now = keep
	await get_tree().process_frame


## The rings on the water are only for the eye.
func _rings() -> void:
	check(SeaRipples.now == null and world.ocean.get_node_or_null("Ripples") == null, "without a screen there are no rings to draw")
	SeaRipples.touch(Vector3(0, 0, -60), 0.5, 5.0)
	SeaRipples.heard("splash", Vector3(0, 0, -60), 0.0)
	var it := SeaRipples.new()
	var was: Variant = Settings.now.distance
	Settings.now.distance = 1.0
	check(it._wanted(), "with one there are")
	Settings.now.distance = Settings.LOOKS.Light.distance
	check(not it._wanted(), "but not with a light picture")
	Settings.now.distance = was
	Settings.now.ripples = false
	check(not it._wanted(), "nor for somebody who turns them off")
	Settings.now.ripples = true
	var steps := 0
	var sum := 0.0
	for i in 1000:
		var due := it._due(0.001)
		steps += int(due > 0.0)
		sum += due
	check(steps <= 200 and absf(sum - 1.0) < 0.006, "a very fast computer doesn't make them run (%d steps, %.3f s)" % [steps, sum])
	check(is_equal_approx(it._due(0.0166), 0.0166 + 1.0 - sum), "and at sixty pictures a second each has its step")
	it.free()


## By night the water looks another way than by day. A storm at noon is still by day.
func _storm_is_day() -> void:
	var keep := Clock.now
	var mood := world.mood
	for row: Array in [[0.36, 0.0, 1.0, "a clear noon is day for the water"], [0.36, 1.0, 1.0, "so is a storm at noon"], [0.86, 0.0, 0.0, "night is night"], [0.86, 1.0, 0.0, "in a storm too"]]:
		Clock.now = Clock.DAY * (40.0 + row[0])
		mood.apply(Vector3(-150, 4, -250), true, 0.0, false, row[1])
		var day := Ocean.daytime(mood)
		check(absf(day - row[2]) < 0.12, "%s (%.2f, sun %.2f)" % [row[3], day, mood.sun.light_energy])
	Clock.now = keep
	mood.apply(Vector3(-150, 4, -250))


func _quick() -> void:
	Ocean.stir(_moment(true))
	var from := Time.get_ticks_usec()
	var sum := 0.0
	for i in 4000:
		sum += Ocean.height(-230.0 + i * 0.01, -360.0)
	var each := (Time.get_ticks_usec() - from) / 4000.0
	check(each < 12.0, "asking for the height is quick (%.1f us)" % each)
	from = Time.get_ticks_usec()
	for i in 200:
		Ocean.stir(5000.0 + i)
	each = (Time.get_ticks_usec() - from) / 200.0
	check(each < 90.0, "and so is the sea of a moment (%.0f us)" % each)
	SeaBed.settle(world, 0.0, true)
	from = Time.get_ticks_usec()
	for i in 200:
		world.ocean._process(1.0 / 60.0)
	each = (Time.get_ticks_usec() - from) / 200.0
	check(each < 200.0, "all the sea does in a frame (%.0f us)" % each)
	var it := SeaRipples.new()
	it.ocean = world.ocean
	it._paints = [ShaderMaterial.new(), ShaderMaterial.new()]
	it._middles = [Vector2(0, -55), Vector2(0, -55)]
	from = Time.get_ticks_usec()
	for i in 200:
		it._gather(world, 1.0 / 60.0)
		it._find_posts(world, Vector2(0, -55))
		it._touches.clear()
		it._more.clear()
	each = (Time.get_ticks_usec() - from) / 200.0
	check(each < 100.0, "and looking for who touches it (%.0f us)" % each)
	it.free()
