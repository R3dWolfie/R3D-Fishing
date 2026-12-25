extends Bot
## The bell at the pier's end and the night that begins with it: tools/test.sh great [--coop]

const T := preload("res://src/great/great_times.gd")
const PORT := 24767
const RAFT := Vector3(34, 0, -64)

var role := ""
var great: Great
var _effects := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	great = world.great
	_effects = AudioServer.get_bus_effect_count(0)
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


## On to that second of an act.
func _hop(act: int, t: float) -> void:
	await until(func() -> bool: return GreatMotion.ready_for(T.Act.BYE, 1), 90.0)
	great._state.rpc(act, Clock.now - t, false, true)
	await wait(0.3)


func _act(which: int, seconds: float) -> bool:
	return await until(func() -> bool: return great.act == which, seconds)


## On the pier in front of her face, looking at a spot of her head.
func _at_her(spot: Vector3, from := Vector3(-0.2, Scenery.DECK + 0.05, -61.0)) -> void:
	me().teleport(from)
	await wait(0.2)
	face(great.head_now() * spot)
	await wait(0.15)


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
	await _no_screen()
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
	check(me().hands.prompt == "E  Ring", "by day it only says what one can do: %s" % me().hands.prompt.c_escape())
	await tap("interact")
	await wait(0.6)
	await tap("interact")
	await wait(0.3)
	check(great._swing < 0.5 and not great.showing() and great._asked_left <= 0.0, "it swings, and that's all")
	_night()
	await wait(0.3)
	check(me().hands.prompt == "E  Ring", "at night it says the same")
	great._known["somebody"] = ["Moss", Clock.day() - 2]
	great._known["longago"] = ["Clover", Clock.day() - 60]
	await tap("interact")
	await wait(0.3)
	check(not great.showing() and great._asked_left > 10.0, "once isn't enough")
	check(great.who_is_where(1) == "Moss isn't here", "one plain line says who's missing: %s" % great.who_is_where(1))
	great._known.erase("somebody")
	check(great.who_is_where(1) == "Everybody is here", "or that nobody is")
	great._known["somebody"] = ["Moss", Clock.day() - 2]
	await wait(T.WAITS)
	await tap("interact")
	await wait(0.3)
	check(not great.showing(), "a quarter of a minute later it's the first time again")
	await wait(0.6)
	await tap("interact")
	await wait(0.3)
	check(great.showing() and great.act == T.Act.CALL and great.t < 2.0 and great.joined.has(1), "the second one begins it")


## No part of the body that's out of the water is in an island, at any moment.
func _in_rock() -> String:
	var big := great.show_node.big
	if not big.visible:
		return ""
	for i in range(1, GreatBody.BONES - 2):
		var p := big.bone(i)
		var share := float(i - 1) / (GreatBody.BONES - 4)
		var r := GreatMeshes.radius(share, big.kind.thick) * float(big.kind.unit)
		if absf(p.x) > 498.0 or absf(p.z) > 498.0 or p.y < 0.0:
			continue
		for off: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			var ground := world.terrain.height(p.x + off.x, p.z + off.y)
			var low := p.y - (r if off == Vector2.ZERO else 0.0)
			if ground > 0.5 and low < ground - 1.0:
				return "point %d at %s, ground %.0f" % [i, p, ground]
	return ""


func _the_night() -> void:
	var stood := me().global_position
	var lamps := {}
	for lamp: OmniLight3D in world.find_children("*", "OmniLight3D", true, false):
		lamps[lamp] = lamp.light_cull_mask
	check(Great.scare == 0.0 and great._dark.is_empty(), "while she's called everything is as always")
	check(await _act(T.Act.ANSWER, T.CALL_LASTS + 2.0) and absf(great.call_took - T.CALL_LASTS) < 0.05, "the answer comes when the music says so (%.2f s)" % great.call_took)
	check(world.little.way.there() and _seen().size() == 3, "the three are out there by then")
	check(await until(func() -> bool: return GreatMotion.ready_for(T.Act.BYE, 1), 90.0), "everything is worked out in the background")
	# It may have taken longer than the answer on a slow computer: from the beginning, then.
	await _hop(T.Act.LEAP, 0.0)
	check(await until(func() -> bool: return great.show_node != null and great.show_node.big.made, 60.0), "and made")
	var rock := ""
	var over := INF
	var low := INF
	var high := -INF
	var of := ""
	var most := 0
	var next := 0.0
	var marks := {}
	while great.act == T.Act.LEAP and great.t < T.LEAP_LASTS - 0.5:
		await get_tree().process_frame
		if great.t < next:
			continue
		next += 0.25
		most = maxi(most, _seen().size())
		if great.t > 14.0 and great.t < 25.0:
			var found := _in_rock()
			if found and rock.is_empty():
				rock = "%.1f s: %s" % [great.t, found]
			for i in range(1, GreatBody.BONES - 2):
				var p := great.show_node.big.bone(i)
				var r := GreatMeshes.radius(float(i - 1) / (GreatBody.BONES - 4), GreatBody.BIG.thick) * 10.5
				if p.y > r and Vector2(p.x, p.z + 40.0).length() < r + 30.0:
					over = minf(over, p.y - r - Scenery.DECK)
		var water := Ocean.height(0.0, Scenery.PIER_END)
		low = minf(low, water)
		if water > high:
			high = water
			of = "%.1f s, hill %s, rings %s, wells %s" % [great.t, GreatSea.hill, GreatSea.rings, GreatSea.wells]
		for row: Array in [["dark", 3.0], ["up", 20.0], ["rain", GreatLeap.SLAP + 5.6]]:
			if great.t > row[1] and not marks.has(row[0]):
				marks[row[0]] = {"scare": Great.scare, "words": Great.words, "calm": Great.calm, "wet": maxf(Great.wet, GreatSea.rain_at(GreatShow.PIER)), "gust": Great.gust, "dark": great._dark.size(), "beam": world.scenery.beam.visible, "far": get_viewport().get_camera_3d().far, "hud": main.hud._root.modulate.a}
	check(most == 3, "the three are there, and nobody twice (%d)" % most)
	var leap := GreatMotion.made(T.Act.LEAP) as GreatLeap
	check(absf(leap.slap - 25.0) < 0.06, "the tail comes down with the drum (%.2f s)" % leap.slap)
	for row: Array in [[GreatLeap.BURST, 1.0], [GreatLeap.DIVE, -1.0], [GreatLeap.UP, 1.0]]:
		var a: float = (leap.head_at(row[0] - 0.1) * Vector3(0, 0, -75)).y * float(row[1])
		var b: float = (leap.head_at(row[0] + 0.1) * Vector3(0, 0, -75)).y * float(row[1])
		check(a < 0.0 and b > 0.0, "her nose goes through the water at %.1f s" % row[0])
	check(rock.is_empty(), "in the air nothing of her is in rock  %s" % rock)
	check(over > 6.0 and over < 40.0, "she goes over the pier, and the lowest of her is %.1f m above the planks" % over)
	check(low < -0.25 and low > -4.0, "the water sinks before it rises (%.2f)" % low)
	check(high > Scenery.DECK + 0.25 and high < Scenery.DECK + 1.4, "and one wave runs over the planks (%.2f, they're at %.2f, %s)" % [high, Scenery.DECK, of])
	check(marks.dark.scare == 1.0 and marks.dark.calm > 0.95 and marks.dark.words < 0.05 and marks.dark.hud < 0.05, "fish go, the wind drops, the writing fades")
	check(marks.dark.dark > 0 and not marks.dark.beam, "%d lamps are dark, and the lighthouse" % marks.dark.dark)
	check(marks.up.far >= 1900.0 and marks.up.gust > 0.4 and marks.up.wet < 0.4, "one sees far enough, and stands in the wind")
	check(marks.rain.wet > 0.4, "what the tail threw up comes down again as rain (%.2f)" % marks.rain.wet)
	check(me().global_position.distance_to(stood) < 0.6 and not me().frozen, "nobody was moved (%.2f m)" % me().global_position.distance_to(stood))
	await _face_to_face()
	await _flight()
	await _goodbye(lamps)


func _face_to_face() -> void:
	var gone := 0
	while great.act == T.Act.LEAP:
		await get_tree().process_frame
		gone += int(not great.show_node.big.visible)
	for i in 6:
		await get_tree().process_frame
		gone += int(not great.show_node.big.visible)
	check(great.act == T.Act.FACE and gone == 0 and great.t > -0.05, "then she's in front of the pier, and never gone for a moment in between (%d)" % gone)
	await _at_her(Vector3(6, 0, -60))
	check(me().hands.prompt.is_empty() or not me().hands.prompt.contains("Climb"), "nobody climbs onto something that moves like that")
	await until(func() -> bool: return great.t > GreatFace.LIES + 0.4, 30.0)
	await _at_her(Vector3(7, 0, -72))
	check(me().hands.prompt == "E  Pet", "her nose is at the end of the pier: %s, %.1f m" % [me().hands.prompt.c_escape(), great.ride.gap(me().eye())])
	var before := great.head_now()
	await tap("interact")
	await wait(1.4)
	check(me().hands.prompt == "E  Climb up    RMB  Pet", "then one may climb up, or pet her again: %s" % me().hands.prompt.c_escape())
	check(great.petted.size() == 1 and great.show_node.purr > 0.7 and great.show_node.big.lids[0] > 0.4, "she shuts her eyes halfway and purrs")
	check(great.head_now().origin.distance_to(before.origin) > 0.6, "and leans into it")
	world.together.gestures.ask(Gestures.WAVE)
	await wait(1.2)
	check(great.waved.size() == 1, "whoever waves is seen")
	var shut := 0.0
	for i in 40:
		shut = maxf(shut, great.show_node.big.lids[4])
		await get_tree().process_frame
	check(shut > 0.8, "and gets a slow blink")
	# One of the three takes us to her.
	me().teleport(Vector3(1.4, Scenery.DECK + 0.05, -52.0))
	await wait(0.3)
	check(world.little.way.boards(), "they lie beside the pier")
	face(world.little.ones[0].seen + Vector3.UP * 0.4)
	await wait(0.2)
	check(me().hands.prompt == "E  Get on", "one may get on: %s" % me().hands.prompt.c_escape())
	await tap("interact")
	check(await until(func() -> bool: return world.shipyard.aboard(1) is LittleRide, 3.0), "and is on")
	check(await until(func() -> bool: return great.carry_since > 0.0, 8.0), "it sets off with whoever is on")
	var fast := 0.0
	var last := me().global_position
	var under := INF
	var narrow := ""
	while great.showing() and great.act == T.Act.FACE and great.t < great.carry_since + LittleWay.CARRY + 0.5:
		await wait(0.1)
		fast = maxf(fast, me().global_position.distance_to(last) / 0.1)
		last = me().global_position
		for i in range(40, GreatBody.BONES - 2):
			var p := great.show_node.big.bone(i)
			var r := GreatMeshes.radius(float(i - 1) / (GreatBody.BONES - 4), GreatBody.BIG.thick) * 10.5
			if p.distance_to(me().eye()) - r < under:
				under = p.distance_to(me().eye()) - r
				narrow = "at %.1f s, %s, point %d at %s" % [great.t, me().global_position.round(), i, p.round()]
	check(under > 3.0, "under the arch there's room (%.1f m, %s)" % [under, narrow])
	check(fast < 30.0, "it swims like an animal, not like a rocket (%.0f m a second)" % fast)
	face(great.head_now() * Vector3(0, 10, -40))
	await wait(0.3)
	check(me().hands.prompt == "E  Climb up", "and it ends at her face: %s, %.1f m, %s, looking %s" % [me().hands.prompt.c_escape(), great.ride.gap(me().eye()), (great.head_now().affine_inverse() * me().eye()).round(), (great.head_now().basis.inverse() * (me().look_basis() * Vector3.FORWARD)).snappedf(0.01)])
	# From one frame to the next the picture never jumps, also not in the one before the way up begins.
	var eyes: Array[Vector3] = [me().camera.global_position]
	var jumps: Array[float] = [0.0]
	var steps: Array[String] = [""]
	var see := func() -> void:
		if me().camera.global_position.distance_to(eyes[0]) > jumps[0]:
			jumps[0] = me().camera.global_position.distance_to(eyes[0])
			steps[0] = "%s to %s, lift %s, up %s" % [eyes[0].snappedf(0.1), me().camera.global_position.snappedf(0.1), great.ride._lift, me().deck.up]
		eyes[0] = me().camera.global_position
	get_tree().process_frame.connect(see)
	await tap("interact")
	check(await until(func() -> bool: return world.shipyard.aboard(1) == great.ride, 3.0), "she lifts us up")
	await wait(3.6)
	get_tree().process_frame.disconnect(see)
	check(jumps[0] > 0.1 and jumps[0] < 2.0, "and what we see glides up with us (at most %.1f m from one frame to the next: %s)" % [jumps[0], steps[0]])
	var h := great.head_now()
	check(me().deck.up and not me().deck.resting and absf(me().deck.at.y - GreatRide.height(me().deck.at.x, me().deck.at.z)) < 0.1 and me().global_position.distance_to(h * me().deck.at) < 0.8, "we stand on the top of her head")
	var room := true
	for i in GreatRide.ROOM_FOR:
		var at := GreatRide.spot(i)
		room = room and GreatRide.hold(at, 0.3).distance_to(at) < 0.01 and GreatRide.height(at.x, at.z) > 8.0
	check(room, "there's a place for %d" % GreatRide.ROOM_FOR)


func _flight() -> void:
	check(await _act(T.Act.RIDE, T.ROUND + 6.0), "nobody else is there, so off she goes with the next round of the music")
	var from := me().deck.at
	press("forward")
	await wait(1.5)
	press("forward", false)
	check(me().deck.at.distance_to(from) > 2.0, "we can walk about up there (%.1f m)" % me().deck.at.distance_to(from))
	await tap("up")
	await wait(0.1)
	check(not me().deck.landed and world.shipyard.aboard(1) == great.ride, "and hop")
	await wait(1.0)
	await tap("down")
	await wait(0.2)
	check(me().deck.resting and me().sitting, "and sit down")
	await tap("down")
	await wait(0.2)
	var rock := ""
	var off := 0.0
	var wet := -INF
	var top := 0.0
	var next := 0.0
	var beam := []
	while great.act == T.Act.RIDE and great.t < GreatFlight.LAND:
		await get_tree().process_frame
		if great.t < next:
			continue
		next = great.t + 0.2
		var p := me().global_position
		off = maxf(off, p.distance_to(great.head_now() * me().deck.at))
		top = maxf(top, p.y)
		wet = maxf(wet, Ocean.height(p.x, p.z) - p.y)
		if absf(p.x) < 498.0 and absf(p.z) < 498.0 and p.y < world.terrain.height(p.x, p.z) + 4.0 and rock.is_empty():
			rock = "%.1f s at %s" % [great.t, p.round()]
		if great.t > 2.0 and beam.is_empty() or great.t > 12.0 and beam.size() == 1:
			beam.append(world.scenery.beam.visible)
	check(rock.is_empty(), "she never flies us into a hill  %s" % rock)
	check(off < 0.5, "we stay where we stand on her (%.2f m)" % off)
	check(wet < 0.0, "and dry, but for the spray (%.1f m over the water)" % -wet)
	check(top > 120.0, "%.0f m up" % top)
	check(beam == [false, true], "the lighthouse burns again as soon as she rises")
	_nobody_run_over()
	await until(func() -> bool: return great.t > GreatFlight.LAND + 1.2, 6.0)
	check(me().hands.prompt == "E  Climb down", "back at the pier: %s" % me().hands.prompt.c_escape())
	await tap("interact")
	await wait(0.8)
	check(world.shipyard.aboard(1) == null and me().is_on_floor() and absf(me().global_position.x) < 1.6 and me().global_position.z > -61.5 and me().global_position.y > Scenery.DECK - 0.1, "and down on the planks %s" % me().global_position.snappedf(0.1))
	# Off her head in the middle of it.
	await _hop(T.Act.FACE, 20.0)
	await _hop(T.Act.RIDE, 18.0)
	great.ride.let_on(1)
	await wait(2.2)
	check(me().deck.up and me().deck.landed, "up there again")
	me().yaw = great.ride.rotation.y - PI * 0.5
	press("sprint")
	press("forward")
	for i in 40:
		await tap("up")
		await wait(0.3)
		if world.shipyard.aboard(1) == null:
			break
	press("forward", false)
	press("sprint", false)
	check(world.shipyard.aboard(1) == null and great._fetch.has(1), "a hop over the edge, and we fall (%s, %.1f s)" % [me().deck.at.snappedf(0.1), great.t])
	var quick := 0.0
	var fell := await until(func() -> bool:
		quick = minf(quick, me().velocity.y)
		return me().swimming, 25.0)
	check(fell and quick > -24.0, "softly (%.0f m a second)" % -quick)
	check(not me().frozen and await until(func() -> bool: return world.little.way.fetching.size() == 1, 2.0), "one of the three is there")
	var fell_at := me().global_position
	var back := await until(func() -> bool: return not great._fetch.has(1) and me().is_on_floor(), 45.0)
	check(back and me().global_position.distance_to(Vector3(0.6, Scenery.DECK, -52)) < 4.0, "and brings us to the pier (from %s to %s, act %d, %.1f s, %s)" % [fell_at.round(), me().global_position.round(), great.act, great.t, great._fetch])


func _goodbye(lamps: Dictionary) -> void:
	check(await _act(T.Act.BYE, 60.0), "whoever isn't on her sees her fly, and then she says goodbye")
	await until(func() -> bool: return not great.showing(), T.BYE_LASTS + 5.0)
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
	check(not GreatSea.on and is_equal_approx(Ocean.height(0, -61), Ocean.height(0, -61)) and Great.fall_limit == -INF and AudioServer.get_bus_effect_count(0) == _effects, "nothing is left in the water or on the loudspeakers")
	check(me().camera.far == 900.0 and world.mood.stars.scale.is_equal_approx(Vector3.ONE) and get_tree().get_nodes_in_group("clouds").all(func(c: GeometryInstance3D) -> bool: return c.visible and c.transparency == 0.0), "sky and eyes too (%.0f m, stars %s, clouds %s)" % [me().camera.far, world.mood.stars.scale, get_tree().get_nodes_in_group("clouds").map(func(c: GeometryInstance3D) -> String: return "%s %.2f" % [c.visible, c.transparency])])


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
	await _the_drawing()
	world.save_world()
	var path := World.world_path(Save.world_slot)
	var data: Dictionary = FileAccess.open(path, FileAccess.READ).get_var()
	check(data.great.done == true and data.great.known.has("somebody"), "the world remembers")


## The next morning there's one more drawing in the book, and that one moves.
func _the_drawing() -> void:
	check(Save.tally.get(MovingDrawing.DEED, 0.0) >= 1.0, "we were there")
	# The sun may have come up since. As if it were still that night:
	for r: Dictionary in Album.rows().filter(func(one: Dictionary) -> bool: return one.deed == MovingDrawing.DEED):
		Album.remove(r.id)
	Save.tally[MovingDrawing.DEED] = 1.0
	await wait(4.5)
	check(Album.rows().all(func(r: Dictionary) -> bool: return r.deed != MovingDrawing.DEED), "nothing in the book while it's night")
	if not MovingDrawing.there():
		print("NOTE  assets/film isn't in this folder")
		return
	Clock.now = (floorf(Clock.now / Clock.DAY) + 1.35) * Clock.DAY
	var has := func() -> bool: return Album.rows().any(func(r: Dictionary) -> bool: return r.deed == MovingDrawing.DEED)
	check(await until(has, 8.0), "in the morning there's a drawing")
	await wait(4.5)
	check(Album.rows().filter(func(r: Dictionary) -> bool: return r.deed == MovingDrawing.DEED).size() == 1, "one, not one every morning")
	var panels: Panels = main.hud.panels
	panels.open("tree")
	await wait(0.2)
	var taped: Array = panels.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is BookPage.Taped and n.row.get("deed", "") == MovingDrawing.DEED)
	check(taped.size() == 1, "and hangs on the page")
	taped[0].clicked.emit()
	await wait(1.0)
	var films := get_tree().root.find_children("*", "VideoStreamPlayer", true, false)
	check(MovingDrawing.on and films.size() == 1 and films[0].is_playing() and films[0].size.x > 0.98 * minf(films[0].get_viewport_rect().size.x, films[0].get_viewport_rect().size.y * 16.0 / 9.0), "a click, and it moves, as big as the window")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Nature")), "the sea outside is quiet meanwhile")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	Input.parse_input_event(key)
	await wait(1.0)
	check(not MovingDrawing.on and panels.kind == "tree" and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Nature")), "any key, and we're back in the book")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	panels.close()
	_night()


func _in_the_middle() -> void:
	# Nobody climbs on: she waits a good while, and then it's goodbye.
	great.done = false
	await _hop(T.Act.FACE, T.FACE_MOST - 1.5)
	check(await _act(T.Act.BYE, 6.0) and not great._flew, "if nobody climbs on, she says goodbye all the same")
	great._state.rpc(T.Act.NONE, -1.0, false, true)
	await wait(0.3)
	great.start()
	await _hop(T.Act.LEAP, 16.0)
	check(great.showing() and great.act == T.Act.LEAP and absf(great.t - 16.3) < 1.0, "somebody who comes late is in the middle of it (%.1f s)" % great.t)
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


## A server without a screen: it works out where she is, lets people on, and shows nothing.
func _no_screen() -> void:
	Net.dedicated = true
	great.reset()
	great._state(T.Act.LEAP, Clock.now - 20.0, false, true)
	await wait(1.0)
	check(great.motion != null and great.show_node == null and GreatSea.on and great.head_now().origin.length() > 1.0, "a server without a screen knows where she is and draws nothing")
	great._state(T.Act.FACE, Clock.now - 10.0, false, true)
	await wait(0.4)
	great.ride.let_on(1)
	await wait(2.4)
	check(great.ride.rider(1) == 0 and me().global_position.distance_to(great.head_now() * GreatRide.spot(0)) < 16.0, "and whoever climbs on is up there for it too (%d, %.0f m)" % [great.ride.rider(1), me().global_position.distance_to(great.head_now().origin)])
	great.reset()
	Net.dedicated = false
	await wait(0.3)
	check(not great.showing() and great.ride.many() == 0 and not GreatSea.on, "")


func _old_saves() -> void:
	for odd: Variant in [{}, null, 5, {"done": "yes", "known": [1, 2]}, {"done": 1, "known": {"a": 5, 7: ["x", 1], "b": ["Hazel", 3]}}]:
		great.reset()
		great.load_state(odd)
		check(not great.done and great._known.size() == (1 if odd is Dictionary and odd.get("done") is int else 0), "an old or odd save is no trouble: %s" % [odd])


func _cheap() -> void:
	great.reset()
	great.start()
	await until(func() -> bool: return great.show_node != null and great.show_node.big.made, 30.0)
	for row: Array in [[T.Act.LEAP, 14.0], [T.Act.LEAP, 21.0], [T.Act.FACE, 20.0], [T.Act.RIDE, 44.0], [T.Act.BYE, 10.0]]:
		var t: float = row[1]
		await _hop(row[0], t)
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
		check(each + rest < 3.5, "act %d, %.0f s: %.2f ms of script a frame for all four, %.2f ms for sea, sky and lamps" % [row[0], t, each, rest])
	for coarse: bool in [false, true]:
		var n := GreatMeshes.triangles(GreatMeshes.all(GreatBody.BIG.long, GreatBody.BIG.thick, coarse))
		check(n < (150000 if not coarse else 50000), "%d triangles%s" % [n, " when simpler" if coarse else ""])
	var size := FileAccess.get_file_as_bytes(GreatMeshes.HEAD).size()
	check(size < 3000000, "the baked file is %d KB" % (size / 1024))
	great._state(T.Act.NONE, -1.0, false, true)
	for sound: String in ["great_purr", "great_small", "great_rustle", "great_breath", "great_water", "great_rumble", "great_burst", "great_thunder", "great_rush", "great_slap", "great_drips"]:
		var wav: AudioStreamWAV = load(GreatSound.FOLDER + sound + ".wav")
		var data := FileAccess.get_file_as_bytes(GreatSound.FOLDER + sound + ".wav").slice(44)
		var top := 0
		for i in range(0, data.size() - 1, 2):
			top = maxi(top, absi(data.decode_s16(i)))
		check(top > 9000 and top < 32000 and wav.get_length() > 1.0, "%s is loud enough and never cut off (%.2f, %.1f s)" % [sound, top / 32768.0, wav.get_length()])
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
	me().teleport(Vector3(0.6, Scenery.DECK + 0.05, -50))
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "guest is in")
	check(await until(func() -> bool: return great.showing(), 60.0), "the guest rings, and it begins here too")
	var guest: int = world.players.keys().filter(func(id: int) -> bool: return id != 1)[0]
	check(great.joined.has(guest) and great.joined[guest][2] == "bell" and not great.joined.has(1), "with the guest's bell")
	await wait(4.0)
	me().lamp = true
	check(await until(func() -> bool: return great.joined.has(1), 2.0) and great.joined[1][2] == "light" and great.joined[1][0] == 1, "a lamp held up is enough")
	check(await _act(T.Act.ANSWER, 40.0), "and there's the answer")
	check(await until(func() -> bool: return GreatMotion.ready_for(T.Act.BYE, 1), 90.0), "")
	await _hop(T.Act.LEAP, 15.0)
	check(await until(func() -> bool: return world.players.size() == 1, 60.0), "the guest goes away in the middle")
	check(great.showing() and world.little.way.on and _seen().size() == 3, "it goes on for the host, with all three")
	check(await until(func() -> bool: return world.players.size() == 2, 60.0), "and comes back")
	guest = world.players.keys().filter(func(id: int) -> bool: return id != 1)[0]
	check(await _act(T.Act.FACE, 60.0), "")
	check(await until(func() -> bool: return great.petted.size() > 0, 60.0) and great.act == T.Act.FACE, "the guest pets her, and it shows here")
	check(await until(func() -> bool: return great.ride.rider(guest) >= 0, 30.0), "the guest climbs up")
	await wait(4.0)
	check(great.act == T.Act.FACE and not great._set_off, "she waits for the other one")
	great.ride.let_on(1)
	check(await _act(T.Act.RIDE, T.ROUND + 6.0), "both are up, and she flies")
	await wait(6.0)
	var other: Player = world.players[guest]
	var worst := 0.0
	for i in 40:
		await wait(0.2)
		var on := great.head_now().affine_inverse() * other.global_position
		worst = maxf(worst, absf(on.y - GreatRide.height(on.x, on.z)) if GreatRide.hold(on).distance_to(on) < 0.5 else INF)
	check(worst < 1.6, "the friend stands on her head for us too (%.2f m off)" % worst)
	await _hop(T.Act.RIDE, GreatFlight.LAND + 1.5)
	great.ride.ask("off")
	check(await until(func() -> bool: return great.ride.many() == 0, 20.0), "both climb down")
	check(await _act(T.Act.BYE, 8.0) and great._flew, "goodbye")
	await _hop(T.Act.BYE, T.BYE_LASTS - 2.0)
	check(await until(func() -> bool: return not great.showing(), 10.0), "it ends")
	check(great.done and Great.calm == 0.0, "and is done")
	await wait(1.0)
	check(_by_the_raft() and _seen().size() == 3, "the three are back at the raft")
	await until(func() -> bool: return world.players.size() == 1, 40.0)
	check(great._known.values().any(func(row: Array) -> bool: return row[0] == "Hazel"), "the world knows who was here")
	check(great.who_is_where(1).contains("Hazel isn't here"), "and would say so: %s" % great.who_is_where(1))


func _guest() -> void:
	Save.player_name = "Hazel"
	await wait(2.5)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0), "guest is in")
	check(await until(func() -> bool: return great._hangs, 5.0), "and sees the bell")
	# From far away a request does nothing.
	me().teleport(Vector3(0, 8, 20))
	await wait(0.8)
	for i in 3:
		great._ring.rpc_id(1)
		await wait(0.5)
	check(not great.showing(), "it can't be rung from the beach")
	await _at_bell()
	await wait(0.4)
	await tap("interact")
	await wait(0.8)
	check(not great.showing(), "nor with one ring")
	await tap("interact")
	check(await until(func() -> bool: return great.showing(), 5.0), "the second one does it")
	check(await until(func() -> bool: return great.joined.size() == 2, 40.0), "the host joins in, and it shows here")
	check(await until(func() -> bool: return great.show_node != null and great.act == T.Act.LEAP and great.motion != null and great.t > 16.0, 120.0), "it runs here")
	check(world.little.way.there() and _seen().size() == 3, "the three from the raft are out there")
	check(absf(great.t - (Clock.now - great.began)) < 0.5, "at the same second as the host (%.2f off)" % (great.t - (Clock.now - great.began)))
	Net.leave()
	await wait(1.0)
	check(great.show_node == null and Great.calm == 0.0 and _seen().is_empty() and not GreatSea.on, "left: nothing stays")
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "back again")
	check(await until(func() -> bool: return Net.active and great.showing() and great.act == T.Act.LEAP and great.motion != null, 20.0), "and right in the middle of it (%.0f s)" % great.t)
	check(await until(func() -> bool: return world.little.way.there() and _seen().size() == 3, 5.0), "and so are the three")
	# Climbing up or petting before she's there does nothing.
	great.ride.ask("board")
	great._pet.rpc_id(1)
	await wait(0.6)
	check(great.ride.many() == 0 and great.petted.is_empty(), "nobody gets on early")
	check(await until(func() -> bool: return great.act == T.Act.FACE and great.t > GreatFace.LIES + 0.6, 60.0), "face to face")
	me().teleport(Vector3(0, 8, 20))
	await wait(0.6)
	great.ride.ask("board")
	await wait(0.6)
	check(great.ride.many() == 0, "nor from the beach")
	await _at_her(Vector3(7, 0, -72))
	await wait(0.4)
	await tap("interact")
	check(await until(func() -> bool: return great.petted.size() == 1, 3.0), "she's petted: %s" % me().hands.prompt.c_escape())
	await wait(1.0)
	great.ride.ask("board")
	check(await until(func() -> bool: return world.shipyard.aboard(me().id) == great.ride, 4.0), "and we're up")
	check(await _act(T.Act.RIDE, 50.0), "off she goes")
	var off := 0.0
	for i in 60:
		await wait(0.2)
		off = maxf(off, me().global_position.distance_to(great.head_now() * me().deck.at))
	check(off < 0.5 and me().deck.up, "we stay on her (%.2f m)" % off)
	check(await until(func() -> bool: return great.act == T.Act.RIDE and great.t > GreatFlight.LAND + 1.0, 60.0), "")
	great.ride.ask("off")
	check(await until(func() -> bool: return world.shipyard.aboard(me().id) == null and me().is_on_floor(), 6.0), "and back on the pier")
	check(await until(func() -> bool: return not great.showing(), 60.0), "it ends here too")
	await wait(1.0)
	check(_by_the_raft() and _seen().size() == 3, "they're at the raft again")
	check(great.done and great.show_node == null and Great.words == 1.0 and Mood.night_held == 0.0, "and all is as usual")
	Net.leave()
	await wait(0.5)


## Boats and swimmers right in her way are carried aside before she comes: worked out for a few of them.
func _nobody_run_over() -> void:
	var was: Array = [Great.sweeps, Great.sweeps_t]
	var least := INF
	var where := ""
	for row: Array in [[T.Act.RIDE, 5.0, 60.0], [T.Act.LEAP, 9.0, 24.0]]:
		var m := GreatMotion.made(row[0])
		Great.sweeps = m
		for start: Vector2 in ([Vector2(8, -280), Vector2(62, -262), Vector2(150, -420), Vector2(-120, -255), Vector2(150, 60), Vector2(-420, -80), Vector2(20, -200)] if row[0] == T.Act.RIDE else [Vector2(-165, -100), Vector2(108, -45), Vector2(90, -60)]):
			var at := Vector3(start.x, 0, start.y)
			var t: float = row[1]
			while t < float(row[2]):
				Great.sweeps_t = t
				at += Great.aside(at) * 0.05
				t += 0.05
				var h := m.head_at(t)
				var gap := (h.affine_inverse() * at).abs()
				# Her head, as a box: 30 m to each side, 76 ahead, and it has to be low.
				if h.origin.y < 27.0 and gap.z < 76.0 and gap.x < 40.0 and gap.x - 24.0 < least:
					least = gap.x - 24.0
					where = "head, from %s at %.1f s, act %d" % [start, t, row[0]]
				for i in range(4, GreatBody.BONES - 3):
					var p := m.point(t, i)
					# How wide she is at the height of the water; the first second it needs to get going.
					var free := Vector2(at.x - p.x, at.z - p.z).length() - sqrt(maxf(m.thick[i] * m.thick[i] - p.y * p.y, 0.0))
					if absf(p.y) < m.thick[i] and t > float(row[1]) + 1.5 and free < least:
						least = free
						where = "body, from %s at %.1f s, point %d, act %d" % [start, t, i, row[0]]
	Great.sweeps = was[0]
	Great.sweeps_t = was[1]
	check(least > 0.0, "nobody afloat is run over: %.1f m of water left (%s)" % [least, where])
