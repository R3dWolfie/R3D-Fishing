extends Bot
## tools/test.sh seasons: seasons, weather and festivals, alone and with a guest.

const PORT := 24829
const POLL := 14.0

var sync := ""


func _ready() -> void:
	seed(311)
	var role := "solo"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	_calendar()
	_weather()
	_leanings()
	_colours()
	_showers()
	_words()
	await start()
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


## Morning of a day, or a part of it.
static func at_day(day: int, part := 0.1) -> float:
	return (day - 1 + part) * Clock.DAY


func _calendar() -> void:
	Clock.DAY = 840.0
	var same := true
	for day in range(1, 120):
		same = same and Seasons.of(day) == ((day - 1) / 7) % 4
	check(same, "seasons follow the islanders' wish seasons for 120 days")
	check(Seasons.of(1) == Seasons.SPRING and Seasons.of(8) == Seasons.SUMMER and Seasons.of(15) == Seasons.AUTUMN and Seasons.of(22) == Seasons.WINTER and Seasons.of(29) == Seasons.SPRING,
		"spring, summer, autumn, winter, then spring again")
	check(Seasons.festival(4) == Seasons.SPRING and Seasons.festival(11) == Seasons.SUMMER and Seasons.festival(18) == Seasons.AUTUMN
		and Seasons.festival(25) == Seasons.WINTER and Seasons.festival(5) == -1 and Seasons.festival(32) == Seasons.SPRING, "a festival on the fourth day of each season")
	check(Seasons.corner_text(9) == "Summer, Long light in 2 days" and Seasons.corner_text(18) == "Lantern night\nSoup by the fire at the pier"
		and Seasons.corner_text(17) == "Autumn, Lantern night tomorrow" and Seasons.corner_text(20) == "Autumn, day 6 of 7",
		"the corner line says the season and the next festival")
	var sums := true
	for i in 400:
		var w := Seasons.blend(i * 97.3)
		sums = sums and absf(w.x + w.y + w.z + w.w - 1.0) < 0.0001 and w.x >= 0.0 and w.w >= 0.0
	check(sums, "season colours always add up to one")
	check(Seasons.blend(at_day(1)) == Vector4(1, 0, 0, 0) and Seasons.blend(at_day(11, 0.5)) == Vector4(0, 1, 0, 0)
		and Seasons.blend(at_day(26)) == Vector4(0, 0, 0, 1), "a new world starts in spring; mid-season is all one season")
	var fade := Seasons.blend(at_day(15, 0.5))
	check(fade.y > 0.1 and fade.z > 0.1, "the first day of autumn fades in from summer (%.2f, %.2f)" % [fade.y, fade.z])


func _weather() -> void:
	Clock.DAY = 840.0
	Rules.reset()
	var snow_ok := true
	for day in range(1, 57):
		snow_ok = snow_ok and Seasons.snowing(at_day(day, 0.5)) == (Seasons.of(day) == Seasons.WINTER)
	check(snow_ok, "showers fall as snow in winter only")
	var white := 0.0
	var green := 0.0
	for day in range(1, 22):
		green = maxf(green, Seasons.snow_cover(at_day(day, 0.4)))
	for day in range(23, 28):
		white = minf(1.0, maxf(white, Seasons.snow_cover(at_day(day, 0.4))))
	check(green == 0.0 and white >= 0.32, "snow lies only in winter (%.2f)" % white)
	var fog_days := 0
	var noon_fog := 0.0
	var no_rule := 0.0
	for day in range(2, 60):
		if Seasons.fog_bank(at_day(day, 0.06), 1.0) > 0.3:
			fog_days += 1
		noon_fog = maxf(noon_fog, Seasons.fog_bank(at_day(day, 0.45), 1.0))
		no_rule = maxf(no_rule, Seasons.fog_bank(at_day(day, 0.06), 0.0))
	check(fog_days > 6 and fog_days < 40 and noon_fog == 0.0 and no_rule == 0.0, "fog banks on some mornings (%d of 58), never at noon or with weather off" % fog_days)
	var warm_lights := 0.0
	var cold_nights := 0
	var day_lights := 0.0
	for day in range(1, 57):
		var night := Seasons.aurora(at_day(day, 0.86))
		if Seasons.of(day) < Seasons.AUTUMN:
			warm_lights = maxf(warm_lights, night)
		elif night > 0.5:
			cold_nights += 1
		day_lights = maxf(day_lights, Seasons.aurora(at_day(day, 0.3)))
	check(warm_lights == 0.0 and day_lights == 0.0 and cold_nights >= 4, "northern lights on %d autumn and winter nights, never by day or in summer" % cold_nights)
	var summer := Wind.weather(at_day(12, 0.45), Clock.DAY).z
	var autumn := Wind.weather(at_day(19, 0.45), Clock.DAY).z
	check(absf(autumn / summer - 1.14) < 0.001, "autumn wind is a little stronger (%.3f)" % (autumn / summer))
	var flies := Seasons.fireflies(Vector4(0, 1, 0, 0), 26)
	check(flies == 26 and Seasons.fireflies(Vector4(0, 0, 0, 1), 26) == 0 and Seasons.fireflies(Vector4(1, 0, 0, 0), 26) < flies,
		"fireflies: summer has the most, winter none")


func _leanings() -> void:
	Clock.DAY = 840.0
	check(Seasons.fish_pull("sprat", 2) > 0.0 and Seasons.fish_pull("sprat", 9) == 0.0 and Seasons.fish_pull("moonjaw", 23) > 0.0,
		"each season has fish that come a little sooner")
	var least := 10.0
	for day in range(1, 29):
		for crop: String in Items.CROPS:
			for outside: bool in [true, false]:
				least = minf(least, Seasons.crop_pace(crop, outside, at_day(day, 0.5)))
	check(least >= 0.7, "no crop grows slower than %.2f of its pace" % least)
	check(Seasons.crop_pace("tomato", true, at_day(24)) < 1.0 and Seasons.crop_pace("tomato", false, at_day(24)) == 1.0
		and Seasons.crop_pace("tomato", true, at_day(10)) == 1.0 and Seasons.crop_pace("daisy", true, at_day(3)) > 1.0,
		"tomatoes are slower outside in winter, fine under a roof; spring flowers are quick")
	var bed := {"rich": 0, "plots": [Garden.plant("tomato"), Garden.plant("tomato")]}
	Clock.now = at_day(24)
	Garden._grow(bed, 60.0, 0.5, 1.0, false, false, true, true, Clock.now)
	Garden._grow(bed, 0.0, 0.5, 1.0, false, false, true, false, Clock.now)
	var cold: float = bed.plots[0].grown
	var snug := {"rich": 0, "plots": [Garden.plant("tomato")]}
	Garden._grow(snug, 60.0, 0.5, 1.0, false, false, true, false, Clock.now)
	check(cold > 0.0 and cold < float(snug.plots[0].grown), "a winter tomato outside still grows, just slower (%.4f < %.4f)" % [cold, snug.plots[0].grown])


## How far apart two colours are, roughly as the eye sees it (sRGB distance).
static func apart(a: Color, b: Color) -> float:
	var x := a.linear_to_srgb()
	var y := b.linear_to_srgb()
	return Vector3(x.r - y.r, x.g - y.g, x.b - y.b).length()


## The same for colours that are already in screen colour.
static func gap(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func one(season: int) -> Vector4:
	var w := Vector4.ZERO
	w[season] = 1.0
	return w


## Every season looks like itself: grass, leaves, sea, light and sky all differ
## by a clear amount, and spring and summer most of all where they used to match.
func _colours() -> void:
	var samples := {"grass": Color8(132, 158, 104), "palm leaf": Color8(92, 158, 72), "pine": Color8(63, 122, 82), "meadow blade": Color8(107, 168, 67)}
	for what: String in samples:
		var c: Color = samples[what].srgb_to_linear()
		var least := 10.0
		for a in 4:
			for b in range(a + 1, 4):
				least = minf(least, apart(Seasons.leaf(c, one(a)), Seasons.leaf(c, one(b))))
		var spring := Seasons.leaf(c, one(Seasons.SPRING)).linear_to_srgb()
		var summer := Seasons.leaf(c, one(Seasons.SUMMER)).linear_to_srgb()
		check(least > 0.12 and spring.get_luminance() > summer.get_luminance() + 0.08 and summer.s > spring.s - 0.02,
			"%s: every season its own colour (closest pair %.2f), spring light, summer deep" % [what, least])
	var mid := Seasons.leaf(samples.grass.srgb_to_linear(), Vector4(0.5, 0.5, 0, 0))
	check(apart(mid, Seasons.leaf(samples.grass.srgb_to_linear(), one(0))) > 0.04 and apart(mid, Seasons.leaf(samples.grass.srgb_to_linear(), one(1))) > 0.04,
		"the first day of summer fades in from spring")
	var flowers := Color8(220, 90, 120).srgb_to_linear()
	check(Seasons.leaf(flowers, one(Seasons.AUTUMN)) == flowers, "flowers and painted things keep their colours")
	var seas := []
	var tints := []
	var skies := []
	for season in 4:
		seas.append(Seasons.sea(one(season))[0])
		tints.append(Seasons.light_tint(one(season)))
		skies.append(Seasons.sky(one(season)))
	var sea_gap := 10.0
	var tint_gap := 10.0
	var sky_gap := 10.0
	for a in 4:
		for b in range(a + 1, 4):
			sea_gap = minf(sea_gap, apart(seas[a].srgb_to_linear(), seas[b].srgb_to_linear()))
			tint_gap = minf(tint_gap, apart(tints[a].srgb_to_linear(), tints[b].srgb_to_linear()))
			sky_gap = minf(sky_gap, apart(skies[a][0].srgb_to_linear(), skies[b][0].srgb_to_linear()) + apart(skies[a][1].srgb_to_linear(), skies[b][1].srgb_to_linear()))
	check(sea_gap > 0.08 and tint_gap > 0.05 and sky_gap > 0.15, "sea (%.2f), sunlight (%.2f) and sky (%.2f) differ between every two seasons" % [sea_gap, tint_gap, sky_gap])
	var summer_sea: Color = seas[Seasons.SUMMER]
	check(summer_sea.b - summer_sea.r > 0.5 and summer_sea.r < seas[Seasons.SPRING].r - 0.2, "the summer sea is the most turquoise")
	check(tints[Seasons.SUMMER].b < tints[Seasons.SPRING].b - 0.1 and Seasons.sun_arc(one(Seasons.SUMMER)) > Seasons.sun_arc(one(Seasons.SPRING)) + 10.0,
		"summer light is golden and the sun climbs higher than in spring")
	Clock.DAY = 840.0
	var spring_morning := Seasons.haze(one(Seasons.SPRING), at_day(2, 0.05))
	check(spring_morning > Seasons.haze(one(Seasons.SPRING), at_day(2, 0.4)) and spring_morning > 0.8 and Seasons.haze(one(Seasons.SUMMER), at_day(9, 0.05)) < 0.0,
		"spring mornings are hazy, summer air is clear")
	check(Seasons.evening(one(Seasons.SUMMER)) > 0.1 and Seasons.evening(one(Seasons.WINTER)) == 0.0, "summer evenings stay light longer")


## More light showers in spring; summer evenings stay dry.
func _showers() -> void:
	Rules.reset()
	var wet := [0, 0, 0, 0]
	var late_summer := 0
	var light := true
	for day in range(1, 28 * 12):
		var season := Seasons.of(day + 1)
		var showers := 0
		for second in 2:
			var q := Weather._shower(day, 840.0, second, 1.0)
			if q.z <= 0.0:
				continue
			showers += 1
			if season == Seasons.SUMMER and q.x > 840.0 * (day + 0.5):
				late_summer += 1
			if Weather._roll(day, 1) >= 0.5:
				light = light and q.z <= 0.56
		wet[season] += int(showers > 0)
	check(wet[Seasons.SPRING] > wet[Seasons.SUMMER] + 8 and wet[Seasons.SPRING] > wet[Seasons.AUTUMN] and late_summer == 0 and light,
		"spring has the most rainy days (%s), the extra ones light; no summer evening showers" % [wet])


func _words() -> void:
	var all: Array = []
	for group: Array in [SeasonWords.ISLANDERS, SeasonWords.NEIGHBOURS, SeasonWords.SEASON]:
		for lines: Array in group:
			all.append_array(lines)
	all.append_array(Seasons.FESTIVALS + Seasons.ABOUT)
	var plain := all.all(func(line: String) -> bool: return not ("!" in line or "—" in line or "–" in line))
	check(plain and SeasonWords.ISLANDERS.all(func(lines: Array) -> bool: return lines.size() == 5), "%d festival and season lines, warm and plain" % all.size())


func _quiet() -> void:
	world.lurker.mode = Lurker.Mode.LEAVE
	world.lurker._timer = 9999.0
	Net.set_rule("scary", false)


func _set_time(at: float) -> void:
	world.clock._set_now.rpc(at)
	world.festivals._tick = 0.0
	world.seasons._left = 0.0
	await wait(0.2)


func _solo() -> void:
	Net.play_solo()
	await wait(0.35)
	_quiet()
	await _looks()
	await _festival_days()
	await _soup_and_gifts()
	await _lantern_boats()
	await _flower_show()
	await _star_fish()
	_old_worlds()
	_cost()


func _looks() -> void:
	await _set_time(at_day(26, 0.3))
	check(SeasonSky.weights == Vector4(0, 0, 0, 1) and SeasonSky.snow >= 0.32, "winter tells the shaders (snow %.2f)" % SeasonSky.snow)
	check(world.mood.season_arc < 50.0, "the winter sun stays low (%.0f degrees)" % world.mood.season_arc)
	await _set_time(at_day(11, 0.3))
	check(SeasonSky.weights == Vector4(0, 1, 0, 0) and SeasonSky.snow == 0.0 and world.mood.season_arc > 65.0, "summer is high and green, no snow")
	var sea: Color = world.ocean.mat.get_shader_parameter("shallow")
	check(sea.is_equal_approx(Seasons.sea(Vector4(0, 1, 0, 0))[0]), "the sea takes the summer colour")
	_sun_goes_down()
	# The same morning in spring and in summer, looking out over the sea.
	var looks := []
	for day: int in [2, 9]:
		await _set_time(at_day(day, 0.08))
		Net.set_rule("rain", 0)
		world.seasons._tick()
		world.mood.fog_bank = 0.0
		world.mood.apply(Vector3(0, 4, -60))
		looks.append([world.mood.env.fog_density, world.mood.env.fog_light_color, world.mood.sun.light_color, world.mood.env.ambient_light_color])
	Net.set_rule("rain", 1)
	var gaps := [gap(looks[0][1], looks[1][1]), gap(looks[0][2], looks[1][2]), gap(looks[0][3], looks[1][3])]
	check(looks[0][0] > looks[1][0] * 2.0 and gaps.min() > 0.04,
		"a spring morning is soft and hazy, a summer one clear and golden (fog %.4f and %.4f; haze, sun and shade %.2f %.2f %.2f apart)"
		% [looks[0][0], looks[1][0], gaps[0], gaps[1], gaps[2]])


## The sun one sees goes down into the sea, though the light for the shadows never gets that low.
func _sun_goes_down() -> void:
	var arc := world.mood.season_arc
	var last := INF
	var falls := true
	for i in 41:
		var s := 1.0 - 1.1 * i / 40.0                      # from noon until just after it's gone
		var up := SunDisc.high(s, lerpf(12.0, arc, maxf(s, 0.0)))
		falls = falls and up < last
		last = up
	check(falls and is_equal_approx(SunDisc.high(1.0, arc), arc), "the sun stands where the light comes from at noon and only sinks from there")
	check(SunDisc.high(0.0, 12.0) < -1.0, "and at the end of the day it's under the horizon (%.1f degrees)" % SunDisc.high(0.0, 12.0))
	var was := Clock.now
	Clock.now = at_day(11, 0.3)
	world.mood.apply(Vector3(0, 4, -60))
	var noon := world.mood.disc.visible
	Clock.now = at_day(11, 0.85)
	world.mood.apply(Vector3(0, 4, -60))
	check(noon and not world.mood.disc.visible, "there's a sun by day and none at night")
	check(world.mood.sun.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY, "the moon is still the sky's own")
	Clock.now = at_day(11, 0.3)
	world.mood.apply(Vector3(0, -6, -60))
	check(not world.mood.disc.visible, "under water there's no disc")
	Clock.now = was
	world.mood.apply(Vector3(0, 4, -60))


func _festival_days() -> void:
	for fest in 4:
		var day := 4 + fest * 7
		await _set_time(at_day(day, 0.2))
		var dressed := world.festivals.showing == fest and world.festivals._decor != null and world.festivals._decor.get_child_count() > 2
		check(dressed, "%s is dressed on day %d (%d things)" % [Seasons.FESTIVALS[fest], day, world.festivals._decor.get_child_count() if world.festivals._decor != null else 0])
		check(Seasons.corner_text(Clock.day()) == "%s\n%s" % [Seasons.FESTIVALS[fest], Seasons.TODAY[fest]], "the corner names %s" % Seasons.FESTIVALS[fest])
		var note: Node3D = world.festivals._note
		check(note != null and is_instance_valid(note) and str(note.get_node("Words").text).begins_with(Seasons.FESTIVALS[fest]), "the notice board has a note for %s" % Seasons.FESTIVALS[fest])
		if fest == Seasons.SPRING:
			var crowns := 0
			for site: IsleSite in world.isles.sites.values():
				if site.actor.critter != null and site.actor.critter.head.get_node_or_null("FestivalCrown") != null:
					crowns += 1
			check(crowns == world.isles.sites.size() and crowns > 0, "every islander wears a flower crown (%d)" % crowns)
			check(world.contest.card.kind == FishingContest.FLOWERS, "the board holds a flower show instead of fishing")
			var line := SeasonWords.islander(1, {})
			check(not line.is_empty() and not "!" in line and line in SeasonWords.ISLANDERS[fest], "islanders have a festival line")
		if fest == Seasons.SUMMER:
			check(world.racing.courses.has(Festivals.SWIM) and world.racing.courses[Festivals.SWIM].gates.size() == 5, "a swim race is ready at the pier")
			var wet := true
			for gate: Dictionary in world.racing.courses[Festivals.SWIM].gates:
				wet = wet and world.terrain.height(gate.at.x, gate.at.z) < -1.2
			check(wet and world.terrain.height(Festivals.SWIM_START.x, Festivals.SWIM_START.z) < -0.8, "the swim buoys are all in open water")
	await _set_time(at_day(5, 0.2))
	var crowned := false
	for site: IsleSite in world.isles.sites.values():
		crowned = crowned or (site.actor.critter != null and site.actor.critter.head.get_node_or_null("FestivalCrown") != null)
	check(world.festivals.showing == -1 and world.festivals._decor == null and not crowned and not world.racing.courses.has(Festivals.SWIM),
		"the day after, everything is put away")
	check(SeasonWords.neighbour("fig", 0).is_empty(), "neighbours only say festival lines on festival days")


func _face(at: Vector3, from: Vector3) -> void:
	me().teleport(from)
	await wait(0.15)
	face(at)


func _soup_and_gifts() -> void:
	await _set_time(at_day(18, 0.3))
	var fire := world.festivals._ground(Festivals.FIRE_AT, 0.8)
	await _face(fire, fire + Vector3(0, 0, 2.2) - Vector3.UP * 0.8)
	var prompt := world.festivals.hands(me())
	check(prompt == "E  Take a bowl of soup", "looking at the pot offers soup (%s)" % prompt)
	var before := Save.count("lantern_soup")
	world.festivals._ask.rpc_id(1, "soup")
	await wait(0.9)
	world.festivals._ask.rpc_id(1, "soup")
	await wait(0.2)
	check(Save.count("lantern_soup") == before + 1, "one bowl of soup each, however often you ask")
	await _set_time(at_day(25, 0.3))
	var tree := world.festivals._ground(Festivals.TREE_AT, 0.6)
	await _face(tree, tree + Vector3(0.5, 0, 2.4) - Vector3.UP * 0.6)
	before = Save.count("kettle_mint")
	world.festivals._ask.rpc_id(1, "gift")
	await wait(0.9)
	world.festivals._ask.rpc_id(1, "gift")
	await wait(0.2)
	check(Save.count("kettle_mint") == before + 1, "one gift from the islanders each")
	await _set_time(at_day(32 + 14, 0.3))
	await _face(fire, fire + Vector3(0, 0, 2.2) - Vector3.UP * 0.8)
	check(world.festivals.showing == Seasons.AUTUMN, "the next autumn has Lantern night again")
	await wait(0.6)
	before = Save.count("lantern_soup")
	world.festivals._ask.rpc_id(1, "soup")
	await wait(0.3)
	check(Save.count("lantern_soup") == before + 1, "a new Lantern night brings a new bowl")


func _lantern_boats() -> void:
	await _set_time(at_day(11, 0.67))
	var basket := Festivals.BASKET_AT + Vector3.UP * 0.4
	await _face(basket, Festivals.BASKET_AT + Vector3(0.4, 0, 2.2))
	check(world.festivals.hands(me()) == "E  Light a paper lantern and let it float", "at dusk the basket offers a lantern")
	for i in 5:
		world.festivals._ask.rpc_id(1, "lantern")
		await wait(0.75)
	check(world.festivals.lanterns.size() == Festivals.LANTERNS_EACH, "three lanterns each (%d)" % world.festivals.lanterns.size())
	var first: Array = world.festivals.lanterns[0]
	var start := Festivals.float_at(first, float(first[2]))
	var later := Festivals.float_at(first, float(first[2]) + 60.0)
	check(later.z < start.z - 10.0 and absf(later.y - Ocean.height(later.x, later.z)) < 0.05, "lanterns float out to sea on the waves")
	check(world.festivals._islander_lanterns().size() == Festivals.ISLANDER_LANTERNS, "the islanders send theirs out too")
	await _set_time(at_day(12, 0.2))
	check(world.festivals.lanterns.is_empty(), "the lanterns are gone in the morning")


func _flower_show() -> void:
	await _set_time(at_day(4, 0.3))
	var board := world.contest.board.global_position
	await _face(board + Vector3.UP * 1.6, board + Vector3(2.2, 0.1, 0))
	Save.give({"daisy": 2, "poppy": 1})
	me().held = "item"
	me().held_item = "daisy"
	check(world.festivals.hands(me()) == "LMB  Show your daisy at the flower show", "holding a daisy at the board offers the show")
	world.festivals._ask_flower.rpc_id(1, "daisy")
	await wait(0.7)
	world.festivals._ask_flower.rpc_id(1, "daisy")
	await wait(0.7)
	world.festivals._ask_flower.rpc_id(1, "poppy")
	await wait(0.3)
	var entry: Dictionary = world.contest.entries.get(FishingContest.token(1), {})
	check(Save.count("daisy") == 1 and Save.count("poppy") == 0 and entry.get("kinds", {}).size() == 2, "each kind of flower enters once; a refused one stays in the pack")
	check(FishingContest.result(FishingContest.FLOWERS, {"score": 2.0, "weight": 0.0}) == "2 kinds", "the board counts kinds of flower")
	me().held = ""
	me().held_item = ""


func _star_fish() -> void:
	var species := FishDB.ids().find(FestivalLooks.STAR_FISH_ID)
	check(species >= 0 and FishDB.get_species(species).count == 0, "star minnows are in the fish book but not in the bay")
	await _set_time(at_day(24, 0.8))
	check(_count(species) == 0, "no star minnows the night before")
	await _set_time(at_day(25, 0.3))
	check(_count(species) == 0, "none in the daytime either")
	await _set_time(at_day(25, 0.8))
	check(_count(species) == Festivals.STAR_FISH, "on Star fishing night the bay has %d star minnows" % _count(species))
	world.shoal._take(world.shoal.fish.values().filter(func(f: Shoal.Fish) -> bool: return f.species == species)[0])
	await _set_time(at_day(26, 0.1))
	await wait(0.2)
	check(_count(species) == 0 and world.shoal._respawns.all(func(r: Dictionary) -> bool: return r.species != species), "they are gone by morning and don't come back")


func _count(species: int) -> int:
	return world.shoal.fish.values().filter(func(f: Shoal.Fish) -> bool: return f.species == species).size()


func _old_worlds() -> void:
	var f := Festivals.new()
	f.load_state({})
	check(f.taken.is_empty(), "a world from before the seasons loads with no festival records")
	f.load_state({"taken": {"18 soup abc": 1, "bad": "x", 4: 2}})
	check(f.taken.size() == 1 and f.taken["18 soup abc"] == 1, "festival records load and odd ones are dropped")
	f.free()
	var day := Clock.day()
	world.save_world()
	check(Clock.day() == day and world.festivals.save_state().has("taken"), "saving keeps the day number and festival records")


func _cost() -> void:
	await_cost()


func await_cost() -> void:
	var start := Time.get_ticks_usec()
	for i in 200:
		world.seasons._tick()
	var tick := float(Time.get_ticks_usec() - start) / 200.0
	start = Time.get_ticks_usec()
	for i in 200:
		world.festivals._check()
	var check_cost := float(Time.get_ticks_usec() - start) / 200.0
	start = Time.get_ticks_usec()
	for i in 1000:
		world.seasons._process(0.0)
		world.festivals._process(0.0)
	var frame := float(Time.get_ticks_usec() - start) / 1000.0
	print("NOTE  season tick %.1f us (4 a second), festival check %.1f us (once a second), per frame %.2f us" % [tick, check_cost, frame])
	check(tick < 400.0 and check_cost < 1500.0 and frame < 40.0, "seasons cost little: %.0f us a tick, %.1f us a frame" % [tick, frame])


# ------------------------------------------------------------------ two players

func _signal(label: String, text := "") -> void:
	var f := FileAccess.open(sync.path_join(label), FileAccess.WRITE)
	f.store_string(text)


func _seen(label: String) -> bool:
	return FileAccess.file_exists(sync.path_join(label))


func _read(label: String) -> String:
	return FileAccess.get_file_as_string(sync.path_join(label))


func _state() -> String:
	var sea: Color = world.ocean.mat.get_shader_parameter("shallow")
	return "%d %s %.2f %d %.2f %.2f %s %s %s %.2f" % [Clock.day(), SeasonSky.weights, SeasonSky.snow, world.festivals.showing, SeasonSky.fog, SeasonSky.lights,
		sea.to_html(false), world.mood.season_tint.to_html(false), SeasonSky.look[0].to_html(), SeasonSky.haze]


func _host() -> void:
	var fail := Net.host({"port": coop_port(PORT)})
	check(fail.is_empty(), "host opens a world")
	_quiet()
	await _set_time(at_day(11, 0.66))
	_signal("ready")
	var joined := await until(func() -> bool: return world.players.size() == 2 and _seen("lantern"), POLL + 6.0)
	check(joined, "the guest joins on Long light")
	if not joined:
		return
	var guest: int = multiplayer.get_peers()[0]
	check(await until(func() -> bool: return world.festivals.lanterns.size() == 1, POLL), "the guest's lantern floats on the host's sea")
	check(world.festivals.taken.get("%d lantern %s" % [Clock.day(), FishingContest.token(guest)], 0) == 1, "the host counts the guest's lantern")
	await _set_time(at_day(18, 0.3))
	_signal("autumn")
	var souped := await until(func() -> bool: return _seen("soup"), POLL)
	check(souped and world.festivals.taken.get("%d soup %s" % [Clock.day(), FishingContest.token(guest)], 0) == 1, "the host gave the guest one bowl")
	Net.set_rule("rain", 0)
	await _set_time(at_day(25, 0.9))
	await wait(0.3)
	world.seasons._tick()
	_signal("winter", _state())
	var compared := await until(func() -> bool: return _seen("guest_state"), POLL)
	check(compared and _read("guest_state") == _state(), "host and guest see the same season, snow, fog and lights (%s)" % _state())
	await until(func() -> bool: return _seen("done"), POLL)


func _guest() -> void:
	var ready := await until(func() -> bool: return _seen("ready"), POLL)
	check(ready, "the host is ready")
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	var joined := await until(func() -> bool: return me() != null and world.players.size() == 2 and world.festivals.showing == Seasons.SUMMER, POLL)
	check(joined, "the guest sees Long light decorations (%d)" % world.festivals.showing)
	if not joined:
		return
	_quiet()
	check(world.racing.courses.has(Festivals.SWIM), "the guest has the swim course too")
	var basket := Festivals.BASKET_AT + Vector3.UP * 0.4
	await _face(basket, Festivals.BASKET_AT + Vector3(0.4, 0, 2.2))
	await wait(0.4)
	check(world.festivals.hands(me()) == "E  Light a paper lantern and let it float", "the guest can light a lantern")
	world.festivals._ask.rpc_id(1, "lantern")
	var floated := await until(func() -> bool: return world.festivals.lanterns.size() == 1, POLL)
	check(floated, "the guest sees its lantern on the water")
	_signal("lantern")
	var autumn := await until(func() -> bool: return _seen("autumn") and world.festivals.showing == Seasons.AUTUMN, POLL)
	check(autumn, "the guest follows the host to Lantern night")
	var fire := world.festivals._ground(Festivals.FIRE_AT, 0.8)
	await _face(fire, fire + Vector3(0, 0, 2.2) - Vector3.UP * 0.8)
	await wait(0.4)
	var before := Save.count("lantern_soup")
	world.festivals._ask.rpc_id(1, "soup")
	await wait(1.0)
	world.festivals._ask.rpc_id(1, "soup")
	await wait(1.0)
	check(Save.count("lantern_soup") == before + 1, "the guest gets one bowl of soup, not two")
	_signal("soup")
	var winter := await until(func() -> bool: return _seen("winter") and world.festivals.showing == Seasons.WINTER and Clock.is_night(), POLL)
	world.seasons._tick()
	check(winter and _read("winter") == _state(), "the guest's winter night matches the host's (%s)" % _state())
	_signal("guest_state", _state())
	_signal("done")
