extends "res://tests/table.gd"
## The dinner show, part of tools/test.sh scoop: a stage in a restaurant, somebody who plays on it,
## guests who listen, stay, clap and tip, friends who join in, a neighbour who gets up by himself and
## a party that's played for. With --coop a host and a guest play for the same table.

const SHOW_PORT := 24967
const SHOWS := ["stage", "show", "band", "stays", "act", "broken", "played", "show_words"]

var show: CafeShow
var stage: Base.Piece


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			_sync = arg.trim_prefix("--sync=")
		elif arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	await start()
	cafe = world.cafe
	base = world.base
	show = cafe.show
	base.said.connect(func(words: String) -> void: said.append(words))
	cafe.told.connect(func(words: String) -> void: said.append(words))
	cafe.spoke.connect(func(_visit: int, words: String) -> void: spoken.append(words))
	Settings.now.pause = 0
	Save.player_name = "Hazel"
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	if Net.dedicated:
		await _server()
		finish()
		return
	match _role:
		"host":
			await _show_host()
		"guest":
			await _show_guest()
		_:
			Net.play_solo()
			for part: String in SHOWS + ["econ_show"]:
				if _part == part or _part.is_empty() and part in SHOWS:
					print("-- ", part)
					await call("_s_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


# ------------------------------------------------------------------ helpers

## The first free bit of floor near the tables, its front to the middle of the room.
func _place_stage() -> void:
	var middle := Vector3.ZERO
	var s := cafe.site(at.sign)
	for row: Dictionary in s.places:
		middle += row.rest / s.places.size()
	var best := Vector3.INF
	for x in range(0, 50):
		for z in range(0, 50):
			var spot := Vector3(-2.0 + x * 0.5, 1.3, -52.0 + z * 0.5)
			if (not best.is_finite() or spot.distance_to(middle) < best.distance_to(middle)) and base._why_not_free(CafeShow.KIND, spot, 0.0).is_empty() and cafe.site(at.sign).sign_piece.pos.distance_to(spot) < 14.0:
				best = spot
	check(best.is_finite(), "there's room for a stage")
	if not best.is_finite():
		return
	var to := middle - best
	base._add(base._next_id, CafeShow.KIND, Vector3i.ZERO, 0, best, atan2(to.x, to.z), {}, true)
	stage = base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == CafeShow.KIND)[0]
	await wait(0.3)


## On the stage with an instrument, looking at the room.
func _climb_up(item := PlayThings.GUITAR) -> void:
	Save.give({item: 1})
	me().teleport(stage.pos + Vector3.UP * (ShowLooks.HIGH + 0.05))
	face(stage.node.to_global(Vector3(0, 1.4, 4.0)))
	me().hold_item(item)
	await wait(0.4)


func _sits(who: String, n: int, dish := "crab_cakes") -> Dictionary:
	return _sit(who, n, dish)


## Up from the table. These guests never came by boat, so some don't know the way home.
func _off(v: Dictionary) -> bool:
	return v.phase in ["going", "riding"] or not cafe.visits.has(v.id)


func _feed(v: Dictionary) -> void:
	cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")


# ------------------------------------------------------------------ the parts

func _s_stage() -> void:
	await _hut(0.3)
	var rec := _rec()
	rec.hearts = 0.0
	check(base.why_not(CafeShow.KIND, Vector3i.ZERO, 0, Vector3(6, 1.3, -40)) == "A restaurant with 2 shells earns this", "a stage is earned")
	rec.hearts = 21.0
	check(not base.why_not(CafeShow.KIND, Vector3i.ZERO, 0, Vector3(6, 1.3, -40)).contains("earns"), "with two shells the hammer has it")
	check(Pieces.sample(CafeShow.KIND).get_aabb().size.y > 2.2 and Pieces.sample(CafeShow.KIND).get_aabb().size.y < 2.5, "it has a shape, and fits under a roof")
	check(Cabin.allowed(CafeShow.KIND) == CafeShow.ABOARD, "it's too wide for a ship: %s" % Cabin.allowed(CafeShow.KIND))
	await _place_stage()
	if stage == null:
		return
	check(cafe.show.stage_of(at.sign) == stage, "it belongs to the restaurant around it")
	# Up from the floor on our own feet, through the curtain.
	var front := stage.node.to_global(Vector3(0, 0, 2.3))
	me().teleport(front + Vector3.UP * 0.05)
	face(stage.pos + Vector3.UP * 1.0)
	await wait(0.3)
	_empty_hands()
	face(stage.pos + Vector3.UP * 0.2)
	await wait(0.15)
	check(me().hands.prompt == CafeShow.FIRST_FLUTE, "it says what to do: %s" % me().hands.prompt)
	face(stage.pos + Vector3.UP * 1.0)
	press("forward")
	await until(func() -> bool: return CafeShow._flat(me().global_position, stage.pos) < 0.5, 3.0)
	press("forward", false)
	await wait(0.3)
	check(CafeShow._over(stage, me().global_position) and me().global_position.y > stage.pos.y + 0.15, "a step up, and you're on it (%.2f)" % (me().global_position.y - stage.pos.y))
	check(show._open.get(stage.id, {}).get("wants", 0.0) > 0.3, "the curtain parts for whoever comes")
	await _climb_up()
	me().teleport(stage.node.to_global(Vector3(0, 0.05, 1.75)))
	face(stage.pos + Vector3.UP * 0.2)
	await wait(0.2)
	check(me().hands.prompt == CafeShow.HOW, me().hands.prompt)


func _empty_hands() -> void:
	for i in Hotbar.SIZE:
		if Save.hotbar[i] == "":
			me().pick(i)
			return


## One plays, two listen: curtain, lamps, a darker room, heads that turn, a tip, a clap.
func _s_show() -> void:
	await _hut(0.42)
	_rec().hearts = 30.0
	await _place_stage()
	var a := _sits("gus", 0)
	var b := _sits("juno", 1)
	_feed(a)
	await _climb_up()
	var row: Dictionary = show._open[stage.id]
	check(show.players_on(stage).is_empty() and row.lit == 0.0, "nothing happens until somebody plays")
	press("reel")
	check(await until(func() -> bool: return show.players_on(stage).size() == 1, 2.0), "we play")
	check(await until(func() -> bool: return row.open >= 0.99 and row.lit >= 0.99, 4.0), "the curtain opens and the lamps come up")
	check(await until(func() -> bool: return show._dim > 0.1, 3.0), "the room gets a little darker (%.2f)" % show._dim)
	check(await until(func() -> bool: return show._turned.has(a.id) and show._turned.has(b.id) and show._turned[a.id].on > 0.99 and show._turned[b.id].on > 0.9, 3.0), "both turn their heads")
	check(await until(func() -> bool: return not spoken.is_empty() and spoken.any(func(l: String) -> bool: return l in CafeShow.STARTS), 6.0), "one of them says something: %s" % str(spoken.slice(-1)))
	# Gus finishes his plate and pays while we play. Juno has no plate yet: she only listens.
	var had := Cafe.in_till(_rec())
	var bill := int(a.bill.pay)
	check(await until(func() -> bool: return bool(show.heard.get(a.id, {}).get("paid", false)), 80.0), "Gus puts something in the hat")
	var hat: Dictionary = stage.data.get("hat", {})
	check(int(hat.get("sum", 0)) == clampi(roundi(bill * CafeShow.SHARE), 1, CafeShow.TIP_MOST), "$%d of his $%d, once" % [hat.get("sum", 0), bill])
	check(Cafe.in_till(_rec()) == had + int(hat.sum) and int(_rec().share.get(Cafe.my_key(), 0)) >= int(hat.sum), "and it's in the till, for whoever played")
	press("reel", false)
	await wait(0.2)
	check(await until(func() -> bool: return show._clapping.has(b.id), 4.0), "we stop, and Juno claps")
	check(await until(func() -> bool: return show._clapping.is_empty(), 6.0) and await until(func() -> bool: return row.lit <= 0.0 and show._dim <= 0.0, 5.0), "then the lamps go down")
	me().teleport(Vector3(7.6, 1.35, -36.4))
	check(await until(func() -> bool: return row.open <= 0.01, 6.0), "and the curtain closes")
	# A few notes are no show.
	spoken.clear()
	show._claps.clear()
	await _climb_up()
	press("reel")
	await wait(2.0)
	press("reel", false)
	await wait(2.6)
	check(show._claps.is_empty(), "nobody claps for two seconds")


## Friends below and on the stage: lamps take turns, lanterns, paper stars, and a bigger tip.
func _s_band() -> void:
	await _hut(0.42)
	_rec().hearts = 30.0
	await _place_stage()
	var a := _sits("gus", 0)
	await _climb_up(PlayThings.GUITAR)
	press("reel")
	await until(func() -> bool: return show.players_on(stage).size() == 1, 2.0)
	var mine: Band.Player_ = world.play.band.on[1]
	var row: Dictionary = show._open[stage.id]
	var spots := [Vector3(0.5, 0.3, 0.2), Vector3(2.2, 0.0, 1.4), Vector3(-2.2, 0.0, 1.4)]
	for i in 3:
		var id := 20 + i
		Net.roster[id] = {"name": ["Moss", "Clover", "Moss"][i], "color": 3, "look": {"character": Wardrobe.of_animal("fox"), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[id] = {"token": str(id).sha256_text()}
		Net.roster_changed.emit()
		var p: Player = world.players[id]
		var spot := stage.node.to_global(spots[i])
		p.net_position = spot
		p.global_position = spot
		p.held = "item"
		p.held_item = [PlayThings.FLUTE, PlayThings.DRUM, PlayThings.RATTLE][i]
		world.play.band._plays(id, p.held_item, mine.song, mine.since, Band.NONE)
		await wait(1.3)
		check(CafeShow.level_of(show.players_on(stage)) == i + 2 and absf(row.level - (i + 2)) < 0.1, "%d instruments (%.1f)" % [i + 2, row.level])
	check(is_instance_valid(row.lanterns) and is_instance_valid(row.stars), "lanterns along the rail, and paper stars")
	_feed(a)
	a.bill.pay = 100
	check(await until(func() -> bool: return bool(show.heard.get(a.id, {}).get("paid", false)), 90.0), "Gus tips the band")
	check(int(stage.data.hat.sum) >= CafeShow.TIP_MOST and int(stage.data.hat.sum) <= CafeShow.TIP_MOST + 3, "never more than $%d a guest, shared by all ($%d)" % [CafeShow.TIP_MOST, stage.data.hat.sum])
	check(_rec().share.size() >= 4, "all four have a part of it")
	press("reel", false)
	for id: int in [20, 21, 22]:
		Net.roster.erase(id)
	Net.roster_changed.emit()
	await wait(1.0)


## Whoever has eaten stays for the music, but not on the last chair.
func _s_stays() -> void:
	await _hut(0.42)
	_rec().hearts = 30.0
	await _place_stage()
	var a := _sits("gus", 0)
	_feed(a)
	await _climb_up()
	press("reel")
	check(await until(func() -> bool: return a.phase == "listening", 40.0), "Gus has eaten and stays")
	var since := Clock.now
	await until(func() -> bool: return _off(a), 90.0)
	check(Clock.now - since > 30.0 and Clock.now - since < 60.0, "a while longer (%.0f s), then he goes home" % (Clock.now - since))
	check(bool(show.heard.get(a.id, {}).get("paid", false)) and not cafe.left.is_empty(), "his coins are on the table and in the hat")
	# A full house: nobody keeps a chair from the next one.
	await _hut(0.42)
	_rec().hearts = 30.0
	await _place_stage()
	var list: Array = []
	var who := ["gus", "juno", "tilly", "pip", "oskar", "ida", "rolo", "cosmo", "fern", "birdie", "barnaby", "minnow"]
	for n in mini(cafe.site(at.sign).places.size(), who.size()):
		list.append(_sits(who[n], n))
	_feed(list[0])
	await _climb_up()
	press("reel")
	check(await until(func() -> bool: return list[0].phase == "enjoying", 40.0) and await until(func() -> bool: return list[0].phase != "enjoying", 8.0) and _off(list[0]), "with every chair taken (%d) they pay and go" % list.size())
	press("reel", false)


## In the evening, every third day, somebody who lives here takes a turn.
func _s_act() -> void:
	await _hut(0.49, 7.0, true)
	_rec().hearts = 30.0
	await _place_stage()
	var nb := world.neighbours
	var mat: int = at.homes[0].mat
	nb.rooms.index()
	nb._arrive(mat, "kip", nb.rooms.inspect(base.pieces[mat], true))
	nb.homes[mat].phase = "seat"
	nb.homes[mat].plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	nb.publish(mat)
	_sits("gus", 0)
	var b := _sits("juno", 1)
	me().teleport(Vector3(7.6, 1.35, -43.6))
	var day := Clock.day()
	while posmod(day + at.sign, CafeShow.ACT_DAYS) != 0:
		day += 1
	Clock.now = Clock.DAY * (day - 1 + CafeShow.ACT_FROM + 0.004)
	for v: Dictionary in cafe.visits.values():
		v.wait = -900.0
	check(await until(func() -> bool: return not show.act.is_empty(), 4.0), "Kip gets up")
	if show.act.is_empty():
		return
	check(await until(func() -> bool: return Clock.now > float(show.act.since) + 1.0, 60.0) and CafeShow._over(stage, NeighbourPose.read(nb.homes[mat].plan).at), "walks over and stands on the stage")
	check(show.players_on(stage).size() == 1 and world.play.band.on.has(Pastimes.HOME - mat), "with a rattle")
	check(await until(func() -> bool: return show._open[stage.id].lit > 0.9, 3.0), "the lamps are for him too")
	check(await until(func() -> bool: return show.act.is_empty(), 60.0), "something short")
	check(await until(func() -> bool: return show._clapping.has(b.id), 5.0), "and they clap")
	check(await until(func() -> bool: return not CafeShow._over(stage, NeighbourPose.read(nb.homes[mat].plan).at), 8.0), "he climbs down again")
	await wait(6.0)
	check(show.act.is_empty(), "once an evening is enough")


## The stage goes, or the restaurant does, in the middle of a song.
func _s_broken() -> void:
	await _hut(0.42)
	_rec().hearts = 30.0
	await _place_stage()
	var a := _sits("gus", 0)
	_feed(a)
	await _climb_up()
	press("reel")
	check(await until(func() -> bool: return a.phase == "listening", 40.0), "somebody listens")
	base._remove(stage.id)
	await wait(1.0)
	check(_off(a) and show._open.is_empty(), "the stage is taken away under our feet: he pays and goes")
	check(world.play.band.on.has(1), "and we just play on")
	await _hut(0.42)
	_rec().hearts = 30.0
	await _place_stage()
	a = _sits("gus", 0)
	_feed(a)
	await _climb_up()
	await until(func() -> bool: return a.phase == "listening", 40.0)
	var had := int(_rec().share.get(Cafe.my_key(), 0))
	_rec().open = false
	cafe.guests.closing(at.sign)
	check(await until(func() -> bool: return _off(a), 5.0) and int(_rec().share.get(Cafe.my_key(), 0)) >= had, "the place closes: he goes home, and has paid")
	press("reel", false)
	# Without a restaurant a stage is still a stage.
	base._remove(at.sign)
	await wait(0.6)
	await _climb_up()
	press("reel")
	check(await until(func() -> bool: return show._open[stage.id].lit > 0.9, 4.0), "without a restaurant the curtain opens all the same")
	press("reel", false)
	await wait(0.5)


## A party has a stage in the room: they ask, and when somebody plays they leave more.
func _s_played() -> void:
	Save.pictures = []
	await _book("gus", 6, 0.40)
	await _place_stage()
	var party := cafe.party
	check(await until(func() -> bool: return party.on(at.sign), 40.0), "the party is here")
	check(await _until_step("mains", 80.0), "everybody sits down")
	_serve_mains()
	check(await _until_step("toast", 40.0), "they've eaten")
	CafePass.put(_piece("pass_"), Baking.item("honey_cake", 3), -1, Cafe.my_key(), "Hazel")
	check(await _until_step("treat", 40.0), "a toast")
	spoken.clear()
	check(await _until_step("song", 60.0), "time for a song")
	check(await until(func() -> bool: return CafeShow.PARTY_ASK in spoken, 3.0), "%s" % str(spoken))
	await _climb_up()
	press("reel")
	check(await until(func() -> bool: return CafeShow.PARTY_LIVE in spoken and show.played_for(), 4.0), "we play for them")
	await wait(12.0)
	check(party.run.step == "song" and not party.run.get("hum", false), "nobody hums over it")
	press("reel", false)
	check(await until(func() -> bool: return party.run.step == "photo", 12.0), "they clap, then the picture")
	said.clear()
	var before := Cafe.in_till(_rec())
	check(await _until_step("bye", 20.0), "and good night")
	check(Cafe.in_till(_rec()) - before > 260 and not show.played_for(), "$%d on top" % (Cafe.in_till(_rec()) - before))


func _s_show_words() -> void:
	var long: Array = []
	for line: String in CafeShow.all_lines():
		for who: String in ["oskar", "juno", "barnaby", "minnow", "pip"]:
			if Talk.phrase(line, CafePeople.look(who)).skimmed:
				long.append(line)
				break
		if line.contains("!") or line.contains("\u2014"):
			long.append(line)
	check(long.is_empty(), "%d lines fit in one breath %s" % [CafeShow.all_lines().size(), str(long)])


## Not a test: a whole day with two shells, with a song of 40 seconds every other minute and without one.
func _s_econ_show() -> void:
	for plan: Array in [["nobody plays", 0], ["one plays", 1], ["two play", 2]]:
		await _hut(0.04, 8.0)
		await _place_stage()
		var rec := _rec()
		rec.hearts = 50.0
		rec.menu = ["salt_sprat", "crab_cakes", "tide_skewers", "grump_hash"].map(func(dish: String) -> Dictionary: return {"dish": dish, "name": "", "price": 1})
		rec.wait = 1.0
		rec.owner = Cafe.my_key()
		me().teleport(Vector3(7.6, 1.35, -43.6))
		var band := world.play.band
		for i in int(plan[1]):
			var id := 20 + i
			Net.roster[id] = {"name": "Moss", "color": 3, "look": {"character": Wardrobe.of_animal("fox"), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
			Net.people[id] = {"token": str(id).sha256_text()}
			Net.roster_changed.emit()
			var p: Player = world.players[id]
			p.net_position = stage.pos + Vector3(0.4 * i, ShowLooks.HIGH, 0)
			p.global_position = p.net_position
			p.held = "item"
			p.held_item = [PlayThings.GUITAR, PlayThings.FLUTE][i]
		var worth := [0, 0.0]
		var stop := Clock.DAY * 8.79
		await until(func() -> bool:
			var on := fposmod(Clock.now, 120.0) < 40.0
			for i in int(plan[1]):
				if on and not band.on.has(20 + i):
					band._plays(20 + i, [PlayThings.GUITAR, PlayThings.FLUTE][i], 1, floorf(Clock.now / 120.0) * 120.0, Band.NONE)
				elif not on and band.on.has(20 + i):
					band._stops(20 + i)
			for v: Dictionary in cafe.visits.values():
				if v.phase == "waiting" and v.wait > 14.0:
					worth[0] += CafeMenu.worth(v.dish)
					cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
			for id: int in cafe.left.keys():
				if cafe.left[id].t > 6.0:
					cafe.settle(id)
			return Clock.now > stop, 900.0)
		var t: Dictionary = rec.today
		print("  ECON %s: %d guests, $%d in, $%d tips, $%d in the hat, $%d of ingredients, $%.0f a minute of the day" % [plan[0], t.guests, t["in"], t.tips, stage.data.get("hat", {}).get("sum", 0), worth[0], (int(t["in"]) + int(t.tips)) / 14.0])
		for i in int(plan[1]):
			band.on.erase(20 + i)
			Net.roster.erase(20 + i)
		Net.roster_changed.emit()
		await wait(0.3)


## A server with nobody at it: a counter, a stage, a swimmer and a neighbour who plays, and no window
## to draw any of it in.
func _server() -> void:
	check(main.hud == null and me() == null, "a server without anybody at it")
	Clock.now = Clock.DAY * 7.49
	var f := Fixture.new()
	at = f.hut(true)
	base.load_state(f.rows)
	await wait(0.5)
	_rec().open = true
	_rec().hearts = 30.0
	_rec().wait = 9999.0
	await _place_stage()
	var nb := world.neighbours
	var mat: int = at.homes[0].mat
	nb.rooms.index()
	nb._arrive(mat, "kip", nb.rooms.inspect(base.pieces[mat], true))
	nb.homes[mat].phase = "seat"
	nb.homes[mat].plan = NeighbourPose.still(base.pieces[mat].pos + Vector3(0.4, 0, 0), NeighbourPose.WAIT)
	var a := _sits("gus", 0)
	a.wait = -900.0
	check(show.send_up(stage, mat), "Kip gets up")
	check(await until(func() -> bool: return not show.players_on(stage).is_empty(), 40.0), "and plays, by the server's own clock")
	check(await until(func() -> bool: return show.heard.has(a.id), 4.0), "it knows who listens")
	check(await until(func() -> bool: return show.act.is_empty() and show.players_on(stage).is_empty(), 60.0), "until he has finished")
	var id := base._next_id
	base._add(id, ScoopData.BAR, Vector3i.ZERO, 0, Vector3(6.0, world.terrain.height(6.0, -21.0), -21.0), PI, {"tubs": [{"id": "honey", "n": 6}, {"id": "", "n": 0}]}, true)
	Clock.now = Clock.DAY * 8.2
	var w := world.scoop.way(base.pieces[id])
	check(w.why.is_empty() and world.scoop._set_out(base.pieces[id], w, 0), "somebody swims to the counter")
	check(await until(func() -> bool: return world.scoop.swimmers.values().any(func(v: Dictionary) -> bool: return v.phase == "queue" and not String(v.want).is_empty()), 50.0), "and knows what they'd like")
	check(world.scoop.view.actors.is_empty() and show._open.is_empty(), "nothing is drawn here")


# ------------------------------------------------------------------ with a friend

## Hazel plays, Moss joins in, two guests listen. Then Moss leaves and comes back in the middle of a song.
func _show_host() -> void:
	Net.profile_folder = _sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(SHOW_PORT)
	var error := Net.host({"port": port, "keep_packs": "server"})
	check(error.is_empty(), "opened a world")
	if not error.is_empty():
		_signal("failed")
		return
	await _hut(0.42)
	_rec().hearts = 30.0
	_rec().name = "Two Paws"
	await _place_stage()
	cafe.tell(at.sign)
	var a := _sits("gus", 0)
	var b := _sits("juno", 1)
	a.wait = -900.0
	b.wait = -900.0
	_signal("ids", JSON.stringify({"sign": at.sign, "stage": stage.id, "gus": a.id, "juno": b.id}))
	_signal("port", str(port))
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "a friend joined")
	check(await _await_signal("ready", 40.0), "and is there")
	await _climb_up()
	press("reel")
	check(await until(func() -> bool: return show.players_on(stage).size() == 1, 3.0), "I play")
	_signal("playing")
	check(await _await_signal("along", 40.0), "Moss takes a rattle")
	check(await until(func() -> bool: return show.players_on(stage).size() == 2 and CafeShow.level_of(show.players_on(stage)) == 2, 10.0), "two instruments in one song")
	_feed(a)
	a.bill.pay = 60
	check(await until(func() -> bool: return bool(show.heard.get(a.id, {}).get("paid", false)), 90.0), "Gus puts something in the hat")
	check(_rec().share.size() == 2 and int(stage.data.hat.sum) == 10, "for both of us: %s" % str(_rec().share.values()))
	_signal("tipped")
	check(await _await_signal("left", 60.0) and await until(func() -> bool: return world.players.size() == 1, 15.0), "Moss leaves, I play on")
	check(await _await_signal("back", 60.0), "and comes back")
	press("reel", false)
	check(await until(func() -> bool: return show._clapping.has(b.id), 6.0), "Juno claps")
	_signal("clapped")
	await _await_signal("guest_done", 30.0)
	_signal("done")


func _show_guest() -> void:
	Save.player_name = "Moss"
	if not await _await_signal("port", 120.0):
		check(false, "the host never opened")
		return
	var ids: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_sync.path_join("ids")))
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(_sync.path_join("port"))
	check(Net.join(address).is_empty(), "joining")
	var here := func() -> bool: return is_instance_valid(me()) and base.kitchen._next > 0 and base.pieces.has(int(ids.stage)) and cafe.visits.has(int(ids.juno))
	check(await until(here, 60.0), "the stage and two guests")
	Controls.set_menu_open(false)
	stage = base.pieces[int(ids.stage)]
	await wait(0.5)
	check(show._open.has(stage.id) and show._open[stage.id].lit == 0.0, "the curtain is closed")
	_signal("ready")
	await _await_signal("playing", 40.0)
	check(await until(func() -> bool: return show._open[stage.id].lit > 0.9, 8.0), "Hazel plays, and the curtain opens here too")
	check(await until(func() -> bool: return show._turned.has(int(ids.juno)), 4.0), "Juno turns her head")
	Save.give({PlayThings.RATTLE: 1})
	me().teleport(stage.node.to_global(Vector3(2.4, 0.05, 1.6)))
	face(stage.pos + Vector3.UP)
	me().hold_item(PlayThings.RATTLE)
	await wait(0.8)
	press("reel")
	check(await until(func() -> bool: return CafeShow.level_of(show.players_on(stage)) == 2, 6.0), "I play along from below")
	_signal("along")
	check(await until(func() -> bool: return show._open[stage.id].level > 1.9, 4.0), "the lamps take turns")
	check(await _await_signal("tipped", 120.0), "Gus tips")
	check(await until(func() -> bool: return int(stage.data.get("hat", {}).get("sum", 0)) == 10, 4.0), "I see $10 in the hat")
	press("reel", false)
	await wait(0.5)
	Net.leave()
	await wait(1.0)
	_signal("left")
	await wait(2.0)
	check(Net.join(address).is_empty(), "back again")
	check(await until(here, 60.0), "everything is there")
	stage = base.pieces[int(ids.stage)]
	check(await until(func() -> bool: return show._open.has(stage.id) and show._open[stage.id].lit > 0.9, 8.0), "in the middle of the song: the curtain is open and the lamps are on")
	_signal("back")
	check(await until(func() -> bool: return show._clapping.has(int(ids.juno)), 12.0), "and I see them clap")
	await _await_signal("clapped", 20.0)
	_signal("guest_done")
	await _await_signal("done", 20.0)
