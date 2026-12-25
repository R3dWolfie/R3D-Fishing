extends Bot
## tools/test.sh dawn: how a new world begins, part by part, alone. With --coop a host with one and
## with three friends, a friend who comes in the middle, a host who leaves, and a server.

const PORT := 24988

var sync := ""
var part := ""
var who := ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
		if arg.begins_with("--who="):
			who = arg.trim_prefix("--who=")
	await start()
	Settings.now.pause = 0
	world.lurker.set_physics_process(false)
	Dawn.asked = 1
	if who:
		Save.player_name = who
	await call("_" + part)
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	await get_tree().process_frame
	_all_as_usual("after leaving")
	finish()


func _mark(name_: String, text := "") -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_string(text + "x")


func _until_mark(name_: String, seconds := 60.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)


func dawn() -> Dawn:
	return world.dawn


func _at_step(step: Dawn.Step, t := 0.0, seconds := 90.0) -> bool:
	return await until(func() -> bool: return dawn().step > step or dawn().step == step and dawn().at() >= t, seconds)


func _over(seconds := 160.0) -> bool:
	return await until(func() -> bool: return not dawn().running(), seconds)


## Nothing of the evening is left behind anywhere.
func _all_as_usual(when: String) -> void:
	check(not dawn().running() and dawn().boat == null and CalmPatch.place.w == 0.0 and CalmPatch.near == 0.0 and CalmPatch.windless == 0.0 and Mood.night_held == 0.0 and Clock.DAY == Rules.much("day_minutes") * 60.0, "sea, wind, night and clock are as usual " + when)


## Awake on the beach of day one, with what a new player has always had.
func _on_the_beach(money := 0, tools := ["rod"]) -> void:
	check(await until(func() -> bool: return dawn().beach.waking, 20.0), "we wake up on the beach")
	check(me().asleep and Vector2(me().global_position.x, me().global_position.z).distance_to(DawnBeach.SPOTS[dawn().beach.lying[me().id].spot]) < 0.6 and me().boat() == null, "lying in the sand, out of the boat")
	check(me().held == "hand" and not me().swimming and me().global_position.y > Ocean.height(me().global_position.x, me().global_position.z) + 0.1, "with empty paws, and dry ground under us")
	var props: Dictionary = dawn().beach._props[me().id]
	check(props.sack.global_position.distance_to(me().global_position) < 3.5 and absf(props.hat.global_position.y - Ocean.height(props.hat.global_position.x, props.hat.global_position.z)) < 0.1, "the bundle lies beside us, the hat floats")
	check(Clock.day() == 1 and absf(Clock.part() - 0.08) < 0.03, "it's the morning of the first day (%.3f)" % Clock.part())
	check(Save.money == money and Save.tools == tools and Save.food > 80.0 and Save.drink > 80.0, "money, tools, food and water as always")
	check(dawn().beach.shut() > 0.5 or dawn().beach._t > DawnBeach.OPEN * 0.5, "eyes shut at first")
	await until(func() -> bool: return dawn().beach._t > DawnBeach.OPEN, 8.0)
	check(dawn().beach.shut() < 0.02, "then open")
	press("forward")
	check(await until(func() -> bool: return not dawn().beach.waking, 6.0), "a step and we're up")
	press("forward", false)
	await wait(0.2)
	check(not me().asleep and not dawn().bare and me().held == "rod", "on our feet, rod in paw")


# ------------------------------------------------------------------ alone

func _alone() -> void:
	var money := Save.money
	Net.play_solo()
	await wait(0.5)
	var boat := dawn().boat
	check(dawn().step == Dawn.Step.ROW and boat != null and boat.rider(1) == 0 and me().boat() == boat, "a new world begins at sea, with us at the stick")
	check(dawn().bare and not main.hud._hotbar.visible and not main.hud._corner.visible, "nothing on the screen but the line of words")
	check(dawn().view._said.contains(Controls.key("forward")) and dawn().view._said.length() < 70, "which says how to steer: %s" % dawn().view._said)
	check(Clock.day() == 1 and Clock.sun() > 0.0 and Clock.part() > 0.62, "it's evening, and still day one")
	check(world.weather.amount == 0.0, "no rain")
	var far := INF
	for x in range(-60, 61, 10):
		for z in range(-60, 61, 10):
			far = minf(far, -world.terrain.height(boat.position.x + x, boat.position.z + z))
	check(far > 14.0, "deep water all round (%.0f m)" % far)
	var from := boat.global_position
	var yaw := boat.rotation.y
	press("forward")
	await wait(4.0)
	check(from.distance_to(boat.global_position) > 4.0 and boat.motion.length() > 1.5 and boat.motion.length() < 3.4, "it goes ahead, not fast (%.1f m/s)" % boat.motion.length())
	press("right")
	await wait(1.5)
	press("right", false)
	press("forward", false)
	check(angle_difference(yaw, boat.rotation.y) < -0.4, "and to the right")
	var seen := me().camera.global_position
	check(absf(seen.x - boat.global_position.x) < 1.2 and seen.y > Ocean.height(seen.x, seen.z) + 0.8, "our eyes are in the boat, over the water")
	await tap("log")
	await tap("map")
	check(main.hud.panels.kind.is_empty(), "no windows out here")
	await tap("interact")
	check(me().boat() == boat and dawn().running(), "and nobody falls out of it")
	await until(func() -> bool: return me().angler.state in [Angler.State.IDLE, Angler.State.WAIT], 4.0)
	if me().angler.state == Angler.State.WAIT:
		await tap("reel")                    # with one button for everything that was a cast
	check(await _at_step(Dawn.Step.FISH, 0.2, 40.0), "then a fish jumps beside us")
	check(dawn().view._fish != null and dawn().view._fish.visible and dawn().view._said.contains("float"), "and the line says how to cast")
	await wait(1.0)
	var before := Clock.now
	me().yaw = boat.rotation.y - 0.8
	me().pitch = -0.05
	check(await cast_to(0.5, 3.0), "cast from the boat")
	check(await until(func() -> bool: return me().line == Player.Line.BITE, 12.0), "a bite, and soon (%.1f s)" % (Clock.now - before))
	var hooked := world.me.angler.weight
	await tap("reel")
	var got := [false]
	world.shoal.caught.connect(func(_s: int, _w: float) -> void: got[0] = true, CONNECT_ONE_SHOT)
	await play_fish(func() -> bool: return not got[0])
	await wait(0.2)
	check(got[0] and Save.bag.size() == 1 and FishDB.get_species(Save.bag[0].species).id == Dawn.EASY and hooked < 0.4, "a small easy one, and it's ours")
	check(not Save.log_book.is_empty(), "catching one is learned")
	check(me().hands.prompt.contains("Put it back"), "we may put it back")
	await wait(3.0)
	check(Save.bag.size() == 1, "or keep it, that's fine too")
	check(await _at_step(Dawn.Step.AFTER, 0.0, 30.0), "on it goes after that")
	check(await _at_step(Dawn.Step.HUSH, 0.0, 30.0), "it gets dark")
	check(Mood.night_held > 0.5 and world.mood.star_glow > 1.5, "with stars")
	await _at_step(Dawn.Step.HUSH, 3.8)
	check(CalmPatch.windless > 0.95 and world.wind.air.z < 0.05 and boat.wind < 0.05, "the wind is gone")
	check(CalmPatch.place.w == 0.0, "the waves not yet")
	await _at_step(Dawn.Step.HUSH, Dawn.DART + 1.0)
	check(dawn().view._dart != null and dawn().view._dart.visible, "all the fish are off")
	await _at_step(Dawn.Step.HUSH, Dawn.LIE_DOWN + 1.0)
	var near := 0
	for f: Shoal.Fish in world.shoal.fish.values():
		if f.pos.distance_to(boat.global_position) < 12.0:
			near += 1
	check(near == 0, "the real ones as well")
	await _at_step(Dawn.Step.STILL)
	var most := 0.0
	var rocks := 0.0
	for i in 40:
		await get_tree().physics_frame
		var at := boat.global_position + Vector3(cos(i * 0.9), 0, sin(i * 0.9)) * i * 6.0
		most = maxf(most, absf(Ocean.height(at.x, at.z)))
		rocks = maxf(rocks, absf(boat._body.rotation.z))
	check(most < 0.002 and rocks < 0.03, "the sea lies still, as far as one can see, and so do we")
	check(boat.lit < 0.01, "the lamp is out")
	press("forward")
	var lies := boat.global_position
	await wait(2.0)
	press("forward", false)
	check(boat.motion.length() < 0.6 and lies.distance_to(boat.global_position) < 1.6, "no rowing any more")
	check(world.calm.now.low.w == 0.0 and is_finite(world.calm.now.glim), "the rest of it is there")
	await _at_step(Dawn.Step.STILL, Dawn.HUM + 3.0)
	check(boat.stir > 0.7, "the thermos rattles")
	check(await _at_step(Dawn.Step.DARK, 2.8), "and it gets dark")
	check(dawn().view._dark > 0.8, "all of it")
	await _on_the_beach(money)
	_all_as_usual("on the beach")
	check(Save.bag.size() == 1, "our fish is still with us")
	var steps: Variant = main.hud.get("steps")
	check(steps == null or not main.hud.free_for_tip() or steps._wait > 2.0, "no tip before we've had a look round")
	await wait(0.4)
	check(main.hud._hotbar.visible and main.hud._corner.visible, "the screen is as always")
	await _what_lies_there()
	# And once more, from its file: the bow is there, nothing else.
	check(world.save_world(), "saved")
	await wait(0.6)
	var stood := me().global_position
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(0.9)
	check(not dawn().running() and not dawn().beach.waking and me().boat() == null and Vector2(me().global_position.x - stood.x, me().global_position.z - stood.z).length() < 1.0, "the next time we stand where we left (%s, %s)" % [me().global_position, stood])
	check(dawn().beach.bow != null and dawn().whose == Save.player_name, "and our boat still sticks in the sand")


func _what_lies_there() -> void:
	var beach := dawn().beach
	for what: Array in [["sack", "Take your bundle"], ["hat", "Fish out your hat"]]:
		var node: Node3D = beach._props[1][what[0]]
		me().teleport(node.global_position + Vector3(0.9, 0.4, 0.9))
		await wait(0.3)
		face(node.global_position + Vector3.UP * 0.12)
		await wait(0.2)
		check(me().hands.prompt.contains(what[1]), "look at it: %s" % me().hands.prompt)
		await tap("interact")
		await wait(0.1)
		check(not beach._props[1].has(what[0]), "and it's ours")
	var bow := beach.bow
	check(bow != null, "the bow sticks out of the sand")
	me().teleport(bow.global_position + Vector3(-1.6, 1.0, 1.4))
	await wait(0.4)
	face(bow.global_position + Vector3.UP * 0.75)
	await wait(0.2)
	check(me().hands.prompt.contains("Sit on your boat"), "it has room for one: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(me().sitting and me().global_position.distance_to(beach.bow_seat().origin) < 0.1, "so we sit there")
	await tap("interact")
	await wait(0.4)
	check(not me().sitting and me().global_position.y > world.terrain.height(me().global_position.x, me().global_position.z) - 0.1, "and get up again")


## Holding a key skips it, and only a tap of Escape opens the pause screen.
func _skipped() -> void:
	Net.play_solo()
	await wait(2.0)
	press("up")
	await wait(0.4)
	check(dawn().ring() > 0.2 and dawn().view._ring.visible, "a ring fills")
	press("up", false)
	await wait(0.6)
	check(dawn().running() and dawn().step == Dawn.Step.ROW and dawn().ring() < 0.0, "let go too soon and it goes on")
	var esc := InputEventAction.new()
	esc.action = "menu"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait(0.12)
	esc = esc.duplicate()
	esc.pressed = false
	Input.parse_input_event(esc)
	await wait(0.2)
	check(main.menu._page == "pause" and dawn().running(), "Escape still opens the pause screen")
	main.menu.close()
	await wait(0.2)
	esc = esc.duplicate()
	esc.pressed = true
	Input.parse_input_event(esc)
	check(await until(func() -> bool: return dawn().step == Dawn.Step.DARK, 3.0), "Escape held down skips it")
	esc = esc.duplicate()
	esc.pressed = false
	Input.parse_input_event(esc)
	await _on_the_beach()
	check(main.menu._page.is_empty(), "and no pause screen after it")
	check(Save.log_book.is_empty(), "who skipped gets all the tips")
	check(dawn().beach.bow != null, "and has the bow on the beach")


## Somebody who does nothing at all.
func _idle() -> void:
	Net.play_solo()
	await wait(0.5)
	var from := Clock.now
	check(await _at_step(Dawn.Step.FISH, Dawn.IDLE + 3.0, 80.0) and dawn().more.has("hop"), "a fish jumps into the boat by itself")
	await wait(0.6)
	check(me().hands.prompt.contains("Put it back") and Save.bag.is_empty(), "it isn't in the box, and we could help it")
	check(await _at_step(Dawn.Step.AFTER, 0.0, 30.0), "it gets out by itself")
	check(await _over(), "and it all goes on to the end")
	check(Clock.now > 0.0 and Save.log_book.is_empty(), "nothing counts as learned")
	check(await until(func() -> bool: return dawn().beach.waking, 5.0), "on the beach")
	check(await until(func() -> bool: return not dawn().beach.waking, 20.0), "even there we get up by ourselves")
	print("NOTE  from %.0f to the end" % from)


## Somebody who does everything wrong: rows out of the map, casts into nothing, changes what's in
## their paws, lets every fish go, opens every window.
func _wrong() -> void:
	Net.play_solo()
	await wait(0.5)
	var boat := dawn().boat
	boat.global_position = Vector3(-150.0, 0, -425.0)
	boat.rotation.y = 0.3
	boat.target = boat.global_position
	press("forward")
	press("sprint")
	for i in 14:
		await tap(["slot2", "slot5", "lamp", "call", "log", "map", "bait", "last_tool", "pick_piece", "take_down", "turn", "point", "put_away", "interact"][i])
		await wait(0.4)
	check(me().boat() == boat and me().held == "rod" and main.hud.panels.kind.is_empty(), "no key gets us out of the boat or the rod out of our paw")
	await wait(12.0)
	press("sprint", false)
	press("forward", false)
	var out := Vector2(boat.global_position.x, boat.global_position.z).length()
	check(out < SeaMap.EDGE - 10.0, "the sea keeps us inside the map (%.0f m out)" % out)
	check(await _at_step(Dawn.Step.FISH, 1.0, 60.0), "it goes on wherever we are")
	# In and out again, and rowing with the line out.
	await cast_to(0.4, 2.0)
	press("forward")
	check(await until(func() -> bool: return me().angler.state == Angler.State.IDLE, 3.0), "rowing takes the line in")
	press("forward", false)
	await wait(0.3)
	var lost := 0
	for n in 2:
		if me().angler.state == Angler.State.WAIT:
			await tap("reel")
			await wait(0.2)
		await cast_to(0.4, 2.0)
		if await until(func() -> bool: return me().line == Player.Line.BITE, 14.0):
			await until(func() -> bool: return me().line != Player.Line.BITE, 8.0)       # and we don't do a thing
			lost += 1
	check(lost == 2, "another one bites when we let one go")
	if me().angler.state == Angler.State.WAIT:
		await tap("reel")
	check(await _at_step(Dawn.Step.HUSH, 0.0, 120.0), "at some point it's night anyway")
	await cast_to(0.6, 4.0)                        # a line in the still water
	check(await _over(), "to the end")
	check(me().angler.state == Angler.State.IDLE and me().line == Player.Line.NONE, "the line is in")
	await _on_the_beach()


## The game is closed in the middle. The next time we're on the beach, with everything.
func _closed() -> void:
	Net.play_solo()
	await wait(1.0)
	await _at_step(Dawn.Step.FISH, 1.0, 60.0)
	Save.money = 7
	Net.leave()
	await wait(0.3)
	_all_as_usual("after closing it in the middle")
	check(not World.peek(1).is_empty() and World.peek(1).day == 1, "the world is there, on day one")
	Net.play_solo()
	await _on_the_beach(7)
	check(dawn().beach.bow != null, "the bow is there")
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await wait(1.0)
	check(not dawn().beach.waking and not dawn().running(), "and only once")


## Worlds from before, and the switch for tests and --quick.
func _old() -> void:
	Dawn.asked = -1
	check(not Dawn.wanted(), "tests start on the pier by themselves")
	Net.play_solo()
	await wait(0.5)
	check(not dawn().running() and me().global_position.distance_to(Scenery.SPAWN) < 4.0 and absf(Clock.part() - 0.08) < 0.01 and dawn().beach.bow == null, "as they always did")
	Net.leave()
	await wait(0.2)
	# The same file without a word about any of this is an older world.
	var path := World.world_path(1)
	var data: Dictionary = FileAccess.open(path, FileAccess.READ).get_var()
	check(data.has("dawn"), "a word about it is in the file")
	data.erase("dawn")
	FileAccess.open(path, FileAccess.WRITE).store_var(data)
	Dawn.asked = 1
	Net.play_solo()
	await wait(1.0)
	check(not dawn().running() and not dawn().beach.waking and dawn().beach.bow == null and me().boat() == null, "an old world never has it")
	Net.leave()
	await wait(0.2)
	Net.play_solo()
	await wait(1.0)
	check(not dawn().running() and not dawn().beach.waking, "also not the time after")
	Net.leave()
	await wait(0.2)
	# A world that can't be read is no reason to lose anything, and another slot is a new world.
	Save.world_slot = 2
	Net.play_solo()
	await wait(0.6)
	check(dawn().running(), "the next new world has it")


## From the menu once more, and nothing of ours is touched.
func _again() -> void:
	Dawn.asked = 0
	Save.money = 123
	Save.give({"wood": 5})
	Net.play_solo()
	await wait(0.5)
	Net.leave()
	await wait(0.2)
	var tally := Save.tally.duplicate(true)
	var there := FileAccess.get_file_as_bytes(World.world_path(1))
	Save.tally["dawn"] = 1
	main.menu._play()
	await wait(0.2)
	var button: Button
	for b: Node in main.menu._root.find_children("*", "Button", true, false):
		if (b as Button).text == "See the beginning again":
			button = b
	check(button != null, "the menu offers it")
	if button == null:
		return
	check(button.get_global_rect().end.y < 600.0 + (main.menu._root.size.y - 600.0) * 0.5, "and it fits on the page")
	button.pressed.emit()
	await wait(1.0)
	check(dawn().running() and Save.money == 0 and Save.guest and Save.pack.is_empty(), "the same evening, with a new player's pack")
	press("up")
	await until(func() -> bool: return dawn().beach.waking, 6.0)
	press("up", false)
	check(await until(func() -> bool: return not Net.active, 40.0), "after the beach we're back at the title")
	await wait(0.4)
	check(Save.money == 123 and Save.count("wood") == 5 and not Save.guest and World.custom_path.is_empty() and not Dawn.once_more, "our pack is ours again")
	check(FileAccess.get_file_as_bytes(World.world_path(1)) == there, "our world wasn't touched")
	check(not FileAccess.file_exists(Save.path.get_basename() + "_beginning.sav"), "and nothing is left over")
	tally["dawn"] = 1
	tally["money"] = Save.tally.get("money")
	check(Save.tally.hash() == tally.hash() or str(Save.tally) == str(tally), "nor counted")


## With the other set of keys, where one button means whatever the line on the screen says.
func _keys() -> void:
	if not Settings.now.has("key_set"):
		print("NOTE  this version has only one set of keys")
		Dawn.asked = 0
		Net.play_solo()
		await wait(0.2)
		return
	Settings.put("key_set", "block")
	Settings.now.fishing = 0
	Net.play_solo()
	await wait(0.6)
	check(dawn().view._said.contains(Controls.key("forward")), "it says how to steer: %s" % dawn().view._said)
	press("forward")
	await wait(3.0)
	press("forward", false)
	check(dawn().boat.motion.length() > 1.0, "and it goes")
	await _at_step(Dawn.Step.FISH, 0.5, 60.0)
	check(dawn().view._said.contains(Controls.key("reel")) and not dawn().view._said.contains("LMB"), "it says how to cast: %s" % dawn().view._said)
	me().yaw = dawn().boat.rotation.y - 0.9
	press("use")
	await until(func() -> bool: return me().angler.power > 0.5, 4.0)
	press("use", false)
	check(await until(func() -> bool: return me().angler.state == Angler.State.WAIT, 5.0), "that button casts")
	check(await until(func() -> bool: return me().line == Player.Line.BITE, 14.0), "a bite")
	await wait(0.2)
	press("use")
	check(await until(func() -> bool: return Save.bag.size() == 1, 60.0), "and held down it brings the fish in")
	press("use", false)
	await wait(0.4)
	check(me().hands.prompt.contains("Put it back") and main.hud._prompt.text.contains(Controls.key("use")), "the line has the right button: %s" % main.hud._prompt.text)
	await tap("use")
	await wait(0.2)
	check(Save.bag.is_empty() and not Save.log_book.is_empty(), "and back it goes")
	press("up")
	await until(func() -> bool: return dawn().beach.waking, 8.0)
	press("up", false)
	await wait(5.0)
	await tap("use")
	check(await until(func() -> bool: return not dawn().beach.waking, 4.0), "it gets us up, too")
	await wait(0.3)
	var sack: Node3D = dawn().beach._props[1].sack
	me().teleport(sack.global_position + Vector3(0.9, 0.4, 0.9))
	await wait(0.3)
	face(sack.global_position + Vector3.UP * 0.12)
	await wait(0.2)
	await tap("use")
	await wait(0.2)
	check(not dawn().beach._props[1].has("sack"), "and picks up the bundle")


## The still water by itself, anywhere.
func _still() -> void:
	Dawn.asked = 0
	Net.play_solo()
	await wait(0.5)
	Clock.now = Clock.DAY * 0.4
	await wait(0.2)
	var at := Vector2(30.0, -345.0)
	var away := at + Vector2(150.0, 0.0)
	var usual := 0.0
	for i in 40:
		usual = maxf(usual, absf(Ocean.height(at.x + i, at.y)))
	check(usual > 0.1, "the open sea rolls (%.2f m)" % usual)
	world.calm.lay(at, 60.0, 2.0)
	await wait(2.4)
	var most := 0.0
	var outside := 0.0
	for i in 30:
		await get_tree().physics_frame
		most = maxf(most, absf(Ocean.height(at.x + 18.0, at.y - 15.0)))
		outside = maxf(outside, absf(Ocean.height(away.x + i, away.y)))
	check(most < 0.001 and outside > 0.05, "still inside, as always outside")
	var last := CalmPatch.rough(at.x, at.y)
	var steps := 0.0
	for i in 200:
		var now := CalmPatch.rough(at.x + i * 0.5, at.y)
		steps = maxf(steps, absf(now - last))
		last = now
	check(steps < 0.06 and last == 1.0, "its edge is soft (%.3f)" % steps)
	check(world.wind_at(Vector3(at.x, 2, at.y)).length() >= 0.0 and CalmPatch.near == 0.0, "far from it we notice nothing")
	me().teleport(Vector3(at.x, 0.0, at.y))
	await wait(0.4)
	check(CalmPatch.near > 0.9 and world.wind.air.z < 0.1, "in it there's no wind")
	world.calm.lift(1.0)
	await wait(1.4)
	check(CalmPatch.place.w == 0.0 and not world.calm.there(), "and it goes away again")
	world.calm.lay(at, 60.0, 0.1)
	await wait(0.4)


# ------------------------------------------------------------------ together

func _host_world(most := 4) -> void:
	var why := Net.host({"port": coop_port(PORT), "max_players": most})
	check(why.is_empty(), "open to friends %s" % why)


func _join() -> bool:
	for n in 20:
		Net.join("127.0.0.1:%d" % coop_port(PORT))
		if await until(func() -> bool: return Net.active, 5.0):
			return true
		await wait(0.5)
	return false


## Two: one begins, one comes in the middle, takes the stick, and both wake up side by side. Then
## a third one comes, and one who has been there comes back.
func _host() -> void:
	_host_world()
	await wait(1.0)
	check(dawn().step == Dawn.Step.ROW, "we're out at sea and it begins")
	_mark("open")
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "a friend comes")
	var boat := dawn().boat
	var pal: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(await until(func() -> bool: return boat.rider(pal.id) > 0, 10.0), "and climbs in, on another place than ours")
	await wait(1.5)
	check(pal.global_position.distance_to(boat.global_position) < 1.8, "sitting in the same boat")
	check(await until(func() -> bool: return boat.rider(pal.id) == 0, 25.0) and boat.rider(1) > 0, "they take the stick, and we have their place")
	var from := boat.global_position
	Engine.max_fps = 5                           # a host whose computer can't keep up mustn't hold them back
	var far := [0.0]
	var along := await until(func() -> bool:
		far[0] = maxf(far[0], boat.global_position.distance_to(from))
		return far[0] > 10.0, 25.0)
	Engine.max_fps = 0
	check(along, "they row, we go along, also when our computer is slow (%.1f m)" % far[0])
	await _at_step(Dawn.Step.FISH, 1.0, 60.0)
	me().yaw = boat.rotation.y - 1.2
	await cast_to(0.5, 3.0)
	var got := await fish_once(25.0)
	check(got == "caught", "we catch one: %s" % got)
	_mark("host_fish")
	check(await until(func() -> bool: return dawn()._got.size() == 2 or dawn().step > Dawn.Step.FISH, 60.0), "so do they (%d)" % dawn()._got.size())
	await _at_step(Dawn.Step.STILL, 2.0, 90.0)
	_mark("still", "%.3f" % Ocean.height(boat.global_position.x + 30.0, boat.global_position.z))
	# One of two holding the key isn't enough when it isn't their world.
	await _until_mark("guest_held", 20.0)
	check(dawn().step == Dawn.Step.STILL, "a friend alone can't skip it")
	check(await _over(60.0), "to the end")
	await wait(0.6)
	check(pal.asleep and pal.global_position.distance_to(me().global_position) < 4.0 and pal.global_position.distance_to(me().global_position) > 0.6, "they lie beside us in the sand")
	await _on_the_beach()
	check(await until(func() -> bool: return not pal.asleep, 20.0), "they get up, too")
	_mark("late")
	check(await until(func() -> bool: return world.players.size() == 3, 60.0), "somebody comes later")
	var late: Player = world.players.values().back()
	check(await until(func() -> bool: return late.asleep and dawn().beach.lying.has(late.id), 10.0), "and lies there as we did")
	check(await until(func() -> bool: return not late.asleep, 25.0), "until they get up")
	check(await until(func() -> bool: return world.players.size() == 1, 60.0), "both leave")
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "one comes back")
	await wait(2.0)
	var back: Player = world.players.values().back()
	check(not back.asleep and not dawn().beach.lying.has(back.id), "and isn't washed up a second time")
	_mark("done")
	await until(func() -> bool: return world.players.size() == 1, 30.0)


func _guest() -> void:
	await _until_mark("open")
	check(await _join(), "in")
	check(await until(func() -> bool: return me() != null and me().boat() is DawnBoat, 15.0), "we climb into the small boat")
	var boat := dawn().boat
	check(dawn().step == Dawn.Step.ROW and dawn().bare and dawn().view._climbing.has(me().id), "out of the water, over the side")
	check(dawn().whose == Net.name_of(1) and boat.parts.names[0].text == Net.name_of(1).left(12), "it's their boat, their name is on it")
	await wait(2.5)
	check(dawn().view._said.contains(Controls.key("interact")), "our line says how to get at the stick: %s" % dawn().view._said)
	var seat := boat.rider(me().id)
	face(boat.grip())
	check(await until(func() -> bool:
		face(boat.grip())
		return me().hands.prompt.contains("Steer"), 6.0), "look at the stick: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return boat.rider(me().id) == 0 and boat.rider(1) == seat, 5.0), "now we steer")
	await wait(0.5)
	press("forward")
	for i in 240:                                 # so many strokes, however busy this computer is
		await get_tree().physics_frame
	press("forward", false)
	check(boat.motion.length() > 1.0, "and it goes (%.1f m/s)" % boat.motion.length())
	await _until_mark("host_fish", 90.0)
	if dawn().step == Dawn.Step.FISH:
		me().yaw = boat.rotation.y + 1.2
		await cast_to(0.5, 3.0)
		var got := await fish_once(25.0)
		check(got == "caught", "ours: %s" % got)
	check(await _at_step(Dawn.Step.STILL, 1.0, 90.0), "it goes still for us, too")
	await _until_mark("still")
	check(absf(Ocean.height(boat.global_position.x + 30.0, boat.global_position.z)) < 0.002, "the same sea")
	press("up")
	await wait(1.6)
	check(dawn().step == Dawn.Step.STILL, "one of two can't skip it")
	press("up", false)
	_mark("guest_held")
	await _over(60.0)
	await _on_the_beach()
	_all_as_usual("on the beach")
	check(dawn().beach.bow != null and dawn().whose == Net.name_of(1), "their bow in the sand")
	await _until_mark("both_out", 90.0)
	Net.leave()
	await wait(1.0)
	_mark("guest_out")
	check(await _join(), "back again")
	await wait(2.5)
	check(not dawn().beach.waking and not me().asleep, "and we just stand there")
	await _until_mark("done")


func _late() -> void:
	await _until_mark("late", 300.0)
	check(await _join(), "in")
	check(await until(func() -> bool: return dawn().beach.waking, 15.0), "we wake up on the beach")
	check(me().boat() == null and dawn().beach.bow != null, "no boat, only its bow")
	check(await until(func() -> bool: return not dawn().beach.waking, 25.0), "and get up")
	_mark("both_out")
	Net.leave()
	await wait(0.5)


## Four in one boat, the fourth comes when it's nearly over. All hold the key: it's skipped.
func _four_host() -> void:
	_host_world(8)
	await wait(0.5)
	_mark("open")
	check(await until(func() -> bool: return world.players.size() == 4 and dawn().boat != null and Array(dawn().boat.crew).count(0) == 4, 80.0), "four in one boat")
	var places := {}
	for peer: int in dawn().boat.crew:
		if peer > 0:
			places[world.players[peer].global_position.snappedf(0.3)] = true
	await wait(1.0)
	var close := INF
	var all: Array = world.players.values()
	for i in all.size():
		for j in i:
			close = minf(close, all[i].global_position.distance_to(all[j].global_position))
	check(close > 0.55, "each on a place of their own (%.2f m apart)" % close)
	check(dawn().boat.second == null, "one boat is enough")
	# A fifth: there isn't one in this test, so a place in the second boat by hand.
	var fifth := all.back() as Player
	dawn().boat.crew[dawn().boat.rider(fifth.id)] = 0
	dawn().boat.crew[4] = fifth.id
	dawn().boat.share()
	await wait(1.5)
	check(dawn().boat.second != null and fifth.global_position.distance_to(dawn().boat.second.global_position) < 1.7, "more of them sit in a second one")
	press("forward")
	await wait(5.0)
	press("forward", false)
	var apart := dawn().boat.second.global_position.distance_to(dawn().boat.global_position)
	check(apart > 2.8 and apart < 5.5, "which comes along on a rope (%.1f m)" % apart)
	_mark("hold")
	check(await until(func() -> bool: return dawn()._votes.size() == 3, 20.0) and dawn().running(), "three hold the key, and it waits for the fourth")
	press("up")
	check(await until(func() -> bool: return dawn().beach.waking, 10.0), "all four, and it's skipped")
	press("up", false)
	await wait(1.0)
	var spots := {}
	for who_: int in dawn().beach.lying:
		spots[dawn().beach.lying[who_].spot] = true
	check(spots.size() == 4, "four places in the sand")
	_mark("four_done")
	check(await until(func() -> bool: return world.players.size() == 1, 40.0), "they leave")
	await until(func() -> bool: return dawn().beach.lying.size() == 1, 8.0)
	check(dawn().beach.lying.size() == 1, "and take their things with them")


func _four_guest() -> void:
	await _until_mark("open")
	check(await _join(), "in")
	check(await until(func() -> bool: return me() != null and me().boat() is DawnBoat, 15.0), "aboard")
	await _until_mark("hold", 90.0)
	press("up")
	check(await until(func() -> bool: return dawn().beach.waking, 40.0), "on the beach with the others")
	press("up", false)
	await _until_mark("four_done", 60.0)
	check(me().boat() == null and not dawn().running(), "out of the boat")


## The host goes in the middle of it.
func _leaves_host() -> void:
	_host_world()
	_mark("open")
	check(await until(func() -> bool: return world.players.size() == 2 and dawn().boat.rider(world.players.keys().back()) > 0, 60.0), "two of us")
	await wait(3.0)
	dawn()._go(Dawn.Step.HUSH, {"way": 1.0})
	await _at_step(Dawn.Step.STILL, 1.0, 40.0)
	_mark("goes")
	Net.leave()
	await wait(0.3)
	check(not World.peek(1).is_empty(), "the world is kept")


func _leaves_guest() -> void:
	await _until_mark("open")
	check(await _join(), "in")
	check(await until(func() -> bool: return me() != null and me().boat() is DawnBoat, 15.0), "aboard")
	await _until_mark("goes", 90.0)
	check(await until(func() -> bool: return not Net.active, 40.0), "the host is gone")
	await wait(0.5)
	_all_as_usual("when the host has gone")
	check(main.menu._page == "title" and main.menu._status != "", "we're at the title and read why")
	# And our own new world begins as it should.
	Net.play_solo()
	await wait(0.6)
	check(dawn().step == Dawn.Step.ROW and me().boat() is DawnBoat, "our own world starts afresh")


## A server with nobody at it: nobody goes to sea, whoever is new is washed up, and others see it.
func _server() -> void:
	check(not dawn().running() and Net.dedicated, "a server never sets out")
	_mark("open")
	check(await until(func() -> bool: return world.players.size() == 2, 90.0), "two came")
	check(await until(func() -> bool: return dawn().seen.size() == 2, 20.0), "it knows them now")
	check(await _until_mark("server_done", 120.0), "they've seen it")
	check(dawn().save_state().seen.size() == 2 and dawn().save_state().whose == "", "it remembers who, and there's no bow")


func _server_one() -> void:
	await _until_mark("open")
	check(await _join(), "in")
	check(await until(func() -> bool: return dawn().beach.waking, 15.0) and not dawn().running(), "somebody new wakes up on the beach")
	var began := Clock.now
	check(await until(func() -> bool: return not dawn().beach.waking, 40.0), "and gets up")
	check(Clock.now - began < 30.0, "within half a minute (%.0f s)" % (Clock.now - began))
	_mark("one_up")
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "another one comes")
	var other: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(await until(func() -> bool: return other.asleep, 10.0), "we see them lie there")
	check(not me().asleep and not dawn().bare, "and nothing happens to us")
	await _until_mark("two_up", 60.0)
	Net.leave()
	await wait(1.0)
	check(await _join(), "back again")
	await wait(2.0)
	check(not dawn().beach.waking, "who is known isn't washed up")
	_mark("server_done")


func _server_two() -> void:
	await _until_mark("one_up", 120.0)
	check(await _join(), "in")
	check(await until(func() -> bool: return dawn().beach.waking, 15.0), "washed up")
	check(await until(func() -> bool: return not dawn().beach.waking, 40.0), "up")
	_mark("two_up")
	await _until_mark("server_done", 60.0)
