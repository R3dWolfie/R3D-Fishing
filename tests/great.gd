extends Bot
## The bell at the pier's end and the night that begins with it: tools/test.sh great [--coop]

const T := preload("res://src/great/great_times.gd")
const PORT := 24767
const RAFT := Vector3(34, 0, -64)

var role := ""
var great: Great


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	great = world.great
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _alone()
	finish()


func _night() -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 0.72)


func _at_bell() -> void:
	me().teleport(Vector3(-0.4, Scenery.DECK + 0.1, -59.6))
	await wait(0.4)
	face(Great.BELL + Vector3(0, 1.45, 0))
	await wait(0.3)


## Runs until that second of the night. The clock goes by itself.
func _until(t: float) -> void:
	while great.showing() and great.t < t:
		await get_tree().process_frame


func _hop(t: float) -> void:
	great._state.rpc(Clock.now - t, false, true)
	await wait(0.3)


## Three of them by their raft, so many good days old.
func _raise(days := [35, 35, 35]) -> void:
	var l := world.little
	l.reset()
	l.stage = 3
	if l.raft() == null:
		world.base._add(world.base._next_id, LittleCare.RAFT, Vector3i.ZERO, 0, RAFT, 0.0, {}, false)
	l.find_nests()
	l.sea_home = RAFT
	for i in 3:
		var one := LittleOne.new(l, i, LittleOne.fresh(8))
		one.record.days = days[i]
		one.record.good = 36.0
		one.record.name = ["Bean", "Pip", ""][i]
		one.record.hat = ["", "pet_party", ""][i]
		one.resize()
		one.at = RAFT + Vector3(9, -3, 0).rotated(Vector3.UP, i * 2.1)
		one.wet = true
		l.ones.append(one)


## The bodies of the three there are to see, and never one more.
func _seen() -> Array:
	return world.little.get_children().filter(func(n: Node) -> bool: return n is LittleBody and n.visible)


func _by_the_raft() -> bool:
	return world.little.ones.size() == 3 and world.little.ones.all(func(one: LittleOne) -> bool: return one.doing != LittleOne.Do.OUT and Vector2(one.at.x - RAFT.x, one.at.z - RAFT.z).length() < 45.0)


func _alone() -> void:
	Net.play_solo()
	await wait(0.4)
	world.lurker.set_physics_process(false)
	for rule: Array in [["hunger", 0.0], ["thirst", 0.0], ["rain", 0.0]]:
		Net.set_rule(rule[0], rule[1])
	await _bell()
	await _the_night()
	_home_again()
	await _again()
	await _in_the_middle()
	_old_saves()
	await _cheap()


func _bell() -> void:
	await wait(1.2)
	await _at_bell()
	check(not great._hangs and great._bell == null and not great.ready(), "a new world has no bell")
	# The whole of it out of a saved world: two grown and one nearly, and the lighthouse dark.
	_raise([35, 35, 34])
	world.save_world()
	Net.leave()
	await wait(0.4)
	Net.play_solo()
	await wait(0.6)
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0.0)
	check(world.little.ones.size() == 3 and world.little.grown() == 2 and int(great.grown.call()) == 2, "two of three are grown in this world")
	world.goal.burning = true
	await wait(1.3)
	check(not great.ready() and not great._hangs, "with the lighthouse burning two aren't enough")
	world.goal.burning = false
	world.little._morning()
	await wait(1.3)
	check(world.little.grown() == 3 and not great.ready() and not great._hangs, "the third one grows overnight, and three alone aren't enough")
	world.goal.burning = true
	world.save_world()
	Net.leave()
	await wait(0.4)
	Net.play_solo()
	await wait(0.6)
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0.0)
	check(world.goal.burning and world.little.grown() == 3 and great.ready(), "three and the lighthouse are")
	await _at_bell()
	Clock.now = Clock.DAY * (float(Clock.day()) - 1.0 + 0.3)
	await wait(1.3)
	check(great._hangs and great._bell != null, "then a bell hangs at the end of the pier")
	check(me().hands.prompt.contains("for the night"), "by day it says it's for the night: %s" % me().hands.prompt.c_escape())
	await tap("interact")
	await wait(0.3)
	check(not great.showing(), "and doesn't start anything")
	_night()
	await wait(0.3)
	check(me().hands.prompt == "An old bell\nE  Ring it", "at night: %s" % me().hands.prompt.c_escape())
	great._known["somebody"] = ["Moss", Clock.day() - 2]
	great._known["longago"] = ["Clover", Clock.day() - 60]
	await tap("interact")
	await wait(0.3)
	check(not great.showing() and me().hands.prompt.contains("Is everybody here? Moss isn't here tonight") and not me().hands.prompt.contains("Clover"), "it asks once, and says who's missing: %s" % me().hands.prompt.c_escape())
	face(Vector3(10, 2, -40))
	await wait(4.5)
	face(Great.BELL + Vector3(0, 1.45, 0))
	await wait(0.2)
	check(not me().hands.prompt.contains("everybody"), "looking away takes the question back")
	await tap("interact")
	await wait(0.5)
	await tap("interact")
	await wait(0.3)
	check(great.showing() and great.t < 2.0, "the second time it begins")


## Every part of the body that's under water is in open water, at any moment.
func _in_rock() -> String:
	var big := great.show_node.big
	if not big.visible:
		return ""
	for i in range(1, GreatBody.BONES - 2):
		var p := big.bone(i)
		var share := float(i - 1) / (GreatBody.BONES - 4)
		var r := GreatMeshes.radius(share, big.kind.thick) * float(big.kind.unit)
		if absf(p.x) > 498.0 or absf(p.z) > 498.0:
			continue
		for off: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			var ground := world.terrain.height(p.x + off.x, p.z + off.y)
			var low := p.y - (r if off == Vector2.ZERO else 0.0)
			if low < ground - 1.0:
				return "point %d at %s, ground %.0f" % [i, p, ground]
	return ""


func _the_night() -> void:
	var stood := me().global_position
	var lamps := {}
	for lamp: OmniLight3D in world.find_children("*", "OmniLight3D", true, false):
		lamps[lamp] = lamp.light_cull_mask
	check(await until(func() -> bool: return great.show_node != null and great.show_node.big.made, 60.0), "everything is made in the background")
	var rock := ""
	var lowest := INF
	var highest := -INF
	var nearest := INF
	var whiskers: PackedVector3Array = GreatMeshes.all(GreatBody.BIG.long, GreatBody.BIG.thick, false)[4].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var face := Vector3(0, Scenery.DECK + Player.EYE, Scenery.PIER_END + 0.3)
	var close := INF
	var low_at := ""
	var next := 0.0
	var marks := {}
	var most := 0
	var apart := 0.0
	while great.showing() and great.t < T.OVER - 0.5:
		await get_tree().process_frame
		if great.t < next or great.show_node == null:
			continue
		next += 0.5
		most = maxi(most, _seen().size())
		if great.t > T.SMALL_PURR + 3.0 and great.t < T.LAMPS:
			for one in world.little.ones:
				apart = maxf(apart, one.body.global_position.distance_to(LittleWay.PLACES[one.n]) if one.body.visible else INF)
		var found := _in_rock()
		if found and rock.is_empty():
			rock = "%.1f s: %s" % [great.t, found]
		var water := Ocean.height(0.0, Scenery.PIER_END)
		lowest = minf(lowest, water)
		highest = maxf(highest, water)
		if great.show_node.big.visible and great.t > T.RISE:
			var h := great.show_node.big.head.global_transform
			if great.t > T.LEAN:
				for i in range(0, whiskers.size(), 35):
					var w := h * whiskers[i]
					close = minf(close, Vector3(w.x, maxf(w.y, 3.0), w.z).distance_to(face))
			for spot: Vector3 in [Vector3(0, 0, -7.3), Vector3(0, -2.6, 0), Vector3(0, -1.6, -5)]:
				var p := h * spot
				if rock.is_empty() and absf(p.x) < 498.0 and absf(p.z) < 498.0 and p.y < world.terrain.height(p.x, p.z):
					rock = "%.1f s: the head at %s" % [great.t, p.round()]
				if Vector2(p.x, p.z).length() < 440.0 and p.y < nearest:
					nearest = p.y
					low_at = "%.0f s at %s" % [great.t, p.round()]
		for row: Array in [["hush", T.HUSH + 2.0], ["dark", T.DARK + 8.0], ["fan", T.FAN + 9.0]]:
			if great.t > row[1] and not marks.has(row[0]):
				marks[row[0]] = {"scare": Great.scare, "words": Great.words, "calm": Great.calm, "dark": great._dark.size(), "beam": world.scenery.beam.visible, "far": get_viewport().get_camera_3d().far,
					"fold": great.show_node.big.fold, "sleep": world.base._check_sleep, "hud": main.hud._root.modulate.a}
	check(most == 3 and apart < 1.2, "the three from the raft lie out there all the while, and nobody twice (%d, %.2f m off)" % [most, apart])
	check(world.little.ones[1].body.get_node_or_null("PetHat") != null and world.little.ones[0].title() == "Bean", "with their hats and names")
	check(rock.is_empty(), "no part of it is ever in rock  %s" % rock)
	check(nearest > 10.0, "over the bay nothing of the head comes lower than %.0f m (%s)" % [nearest, low_at])
	check(close > 20.0, "no whisker comes nearer than %.0f m to somebody at the end of the pier" % close)
	check(lowest < -0.30 and lowest > -0.8, "the water at the pier sinks by a hand (lowest %.2f)" % lowest)
	check(highest > Scenery.DECK - 0.15 and highest < Scenery.DECK + 0.6, "one wave comes up to the planks (%.2f, they're at %.2f)" % [highest, Scenery.DECK])
	check(marks.hush.scare == 1.0 and marks.hush.calm > 0.95 and marks.hush.words < 0.05 and marks.hush.hud < 0.05, "fish go, the wind drops, the writing fades")
	check(marks.dark.dark > 0 and not marks.dark.beam, "%d lamps are dark, and the lighthouse" % marks.dark.dark)
	check(marks.fan.far >= 1900.0 and marks.fan.fold < 0.05, "one sees far enough, and the mane is open")
	check(me().global_position.distance_to(stood) < 0.3 and not me().frozen, "nobody was moved (%.2f m)" % me().global_position.distance_to(stood))
	await until(func() -> bool: return not great.showing(), 5.0)
	await wait(0.5)
	var same := true
	for lamp: Variant in lamps:
		same = same and (not is_instance_valid(lamp) or lamp.light_cull_mask == lamps[lamp])
	check(same and great._dark.is_empty() and world.scenery.beam.visible, "every lamp is as it was")
	_as_usual()
	check(great.done, "it's done, once and for all")


func _home_again() -> void:
	check(not world.little.way.on and _by_the_raft() and _seen().size() == 3, "and all three are back at the raft")


func _as_usual() -> void:
	check(Great.calm == 0.0 and Great.scare == 0.0 and Great.words == 1.0 and Mood.night_held == 0.0 and Ocean.level.x == 0.0 and Ocean.level.z == 0.0 and great.show_node == null, "sea, wind, night and writing are as usual")
	check(me().camera.far == 900.0 and world.mood.stars.scale == Vector3.ONE and get_tree().get_nodes_in_group("clouds").all(func(c: GeometryInstance3D) -> bool: return c.visible and c.transparency == 0.0), "sky and eyes too")


func _again() -> void:
	_night()
	await _at_bell()
	check(me().hands.prompt == "E  Ring", "the bell stays: %s" % me().hands.prompt.c_escape())
	await tap("interact")
	await wait(0.5)
	check(not great.showing() and great._swing < 1.0, "it rings, and that's all")
	great.start()
	await wait(0.2)
	check(not great.showing(), "it can't happen twice")
	world.save_world()
	var path := World.world_path(Save.world_slot)
	var data: Dictionary = FileAccess.open(path, FileAccess.READ).get_var()
	check(data.great.done == true and data.great.known.has("somebody"), "the world remembers")


func _in_the_middle() -> void:
	great.done = false
	great.start()
	await _hop(T.LEAN + 2.0)
	check(great.showing() and absf(great.t - T.LEAN - 2.0) < 1.0, "somebody who comes late is in the middle of it (%.1f s)" % great.t)
	await wait(1.0)
	# Asleep in the middle: the night doesn't go by.
	var day := Clock.day()
	world.base.sleepers[1] = 1
	world.base._check_sleep()
	check(Clock.day() == day and world.base.sleepers.is_empty(), "nobody sleeps through it")
	# A fish isn't bothered by a hook while they're gone.
	me().line = Player.Line.OUT
	me().hook = Vector3(0, -6, -70)
	world.shoal._waits.clear()
	for i in 12:
		world.shoal._lure(me())
	check(world.shoal._waits.is_empty(), "and nothing bites")
	me().line = Player.Line.NONE
	Rules.now.scary = true
	world.lurker.mode = Lurker.Mode.CHARGE
	await wait(0.2)
	check(world.lurker.mode == Lurker.Mode.LEAVE, "with the scary rule on nobody is hunted that night either")
	Rules.now.scary = false
	world.save_world()
	var data: Dictionary = FileAccess.open(World.world_path(Save.world_slot), FileAccess.READ).get_var()
	check(data.great.done == false, "saved in the middle it can be rung again")
	check(world.little.way.on and data.little.ones.all(func(row: Dictionary) -> bool: return row.at.distance_to(RAFT) < 20.0), "and the three are kept by their raft")
	Settings.now.shake = 0.0
	Settings.now.captions = true
	Net.leave()
	await wait(0.6)
	check(Great.calm == 0.0 and Great.words == 1.0 and Ocean.level.x == 0.0 and Mood.night_held == 0.0 and great.show_node == null and not great.showing(), "leaving in the middle leaves nothing behind")
	Net.play_solo()
	await wait(0.6)
	check(not great.showing() and not great.done and me().camera.far == 900.0, "and the world opens as usual")
	check(not world.little.way.on and _by_the_raft(), "with the three at home")


func _old_saves() -> void:
	for odd: Variant in [{}, null, 5, {"done": "yes", "known": [1, 2]}, {"done": 1, "known": {"a": 5, 7: ["x", 1], "b": ["Hazel", 3]}}]:
		great.reset()
		great.load_state(odd)
		check(not great.done and great._known.size() == (1 if odd is Dictionary and odd.get("done") is int else 0), "an old or odd save is no trouble: %s" % [odd])


func _cheap() -> void:
	great.reset()
	great.start()
	await until(func() -> bool: return great.show_node != null and great.show_node.big.made, 30.0)
	for t: float in [T.FAR + 10.0, T.FAN + 8.0]:
		await _hop(t)
		great.set_process(false)
		great.show_node.set_process(false)
		var before := Time.get_ticks_usec()
		for i in 200:
			great.show_node.step(0.016)
		var each := (Time.get_ticks_usec() - before) / 200000.0
		var other := Time.get_ticks_usec()
		for i in 200:
			great._process(0.0)
		var rest := (Time.get_ticks_usec() - other) / 200000.0
		great.set_process(true)
		great.show_node.set_process(true)
		check(each + rest < 3.0, "at %.0f s: %.2f ms of script a frame for all four, %.2f ms for sea, sky and lamps" % [t, each, rest])
	for coarse: bool in [false, true]:
		var n := GreatMeshes.triangles(GreatMeshes.all(GreatBody.BIG.long, GreatBody.BIG.thick, coarse))
		check(n < (150000 if not coarse else 50000), "%d triangles%s" % [n, " when simpler" if coarse else ""])
	var size := FileAccess.get_file_as_bytes(GreatMeshes.HEAD).size()
	check(size < 3000000, "the baked file is %d KB" % (size / 1024))
	great._state(-1.0, false, true)
	for sound: String in ["great_purr", "great_small", "great_rustle", "great_breath", "great_water"]:
		var wav: AudioStreamWAV = load(GreatSound.FOLDER + sound + ".wav")
		var data := FileAccess.get_file_as_bytes(GreatSound.FOLDER + sound + ".wav").slice(44)
		var top := 0
		for i in range(0, data.size() - 1, 2):
			top = maxi(top, absi(data.decode_s16(i)))
		check(top > 12000 and top < 30500 and wav.get_length() > 6.0, "%s is loud enough and never cut off (%.2f, %.1f s)" % [sound, top / 32768.0, wav.get_length()])
	check(AudioServer.get_bus_index("Effects") > 0, "they follow the volume of the effects")


# ------------------------------------------------------------------ two of them

func _host() -> void:
	# A world where it's time, saved and opened again for others.
	Net.play_solo()
	await wait(0.4)
	_raise()
	world.goal.burning = true
	_night()
	world.save_world()
	Net.leave()
	await wait(0.4)
	Net.settings.port = coop_port(PORT)
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens")
	world.lurker.set_physics_process(false)
	Net.set_rule("rain", 0.0)
	await wait(1.5)
	check(great.ready() and great._hangs and _by_the_raft(), "the saved world has three grown ones, a lighthouse that burns, and a bell")
	_night()
	me().teleport(Vector3(0, 6, 8))
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "guest is in")
	check(await until(func() -> bool: return great.showing(), 40.0), "the guest rings, and it begins here too")
	check(await until(func() -> bool: return great.show_node != null and great.show_node.big.made, 60.0), "and is made")
	great._state.rpc(Clock.now - T.LEAN, false, true)
	check(await until(func() -> bool: return world.players.size() == 1, 40.0), "the guest goes away in the middle")
	check(great.showing() and world.little.way.on and _seen().size() == 3, "it goes on for the host, with all three")
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "and comes back")
	await wait(4.0)
	great._state.rpc(Clock.now - T.OVER + 1.5, false, true)
	check(await until(func() -> bool: return not great.showing(), 10.0), "it ends")
	check(great.done and Great.calm == 0.0, "and is done")
	await wait(1.0)
	check(_by_the_raft() and _seen().size() == 3, "the three are back at the raft")
	await until(func() -> bool: return world.players.size() == 1, 40.0)
	check(great._known.values().any(func(row: Array) -> bool: return row[0] == "Hazel"), "the world knows who was here")
	check(great.missing(1).contains("Hazel isn't here tonight"), "and would say so: %s" % great.missing(1))


func _guest() -> void:
	Save.player_name = "Hazel"
	await wait(2.5)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0), "guest is in")
	check(await until(func() -> bool: return great._hangs, 5.0), "and sees the bell")
	# From far away a request does nothing.
	me().teleport(Vector3(0, 8, 20))
	await wait(0.6)
	great._ask.rpc_id(1, false)
	great._ask.rpc_id(1, true)
	await wait(0.8)
	check(not great.showing() and great._question_left <= 0.0, "it can't be rung from the beach")
	await _at_bell()
	await wait(0.4)
	great._ask.rpc_id(1, true)
	await wait(0.6)
	check(not great.showing() and great._question_left > 0.0, "nor without the question: %s" % great._question)
	await tap("interact")
	check(await until(func() -> bool: return great.showing(), 5.0), "asked, then rung")
	check(await until(func() -> bool: return great.show_node != null and great.t > T.LEAN, 60.0), "it runs here")
	check(world.little.way.there() and _seen().size() == 3 and world.little.ones.all(func(one: LittleOne) -> bool: return one.body.global_position.distance_to(LittleWay.PLACES[one.n]) < 1.2), "the three from the raft are out there")
	check(absf(great.t - (Clock.now - great.began)) < 0.5, "at the same second as the host (%.2f off)" % (great.t - (Clock.now - great.began)))
	Net.leave()
	await wait(1.0)
	check(great.show_node == null and Great.calm == 0.0 and _seen().is_empty(), "left: nothing stays")
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "back again")
	check(await until(func() -> bool: return Net.active and great.showing() and great.t > T.LEAN, 20.0), "and right in the middle of it (%.0f s)" % great.t)
	check(await until(func() -> bool: return world.little.way.there() and _seen().size() == 3, 5.0), "and so are the three")
	check(await until(func() -> bool: return not great.showing(), 30.0), "it ends here too")
	await wait(1.0)
	check(_by_the_raft() and _seen().size() == 3, "they're at the raft again")
	check(great.done and great.show_node == null and Great.words == 1.0 and Mood.night_held == 0.0, "and all is as usual")
	Net.leave()
	await wait(0.5)
