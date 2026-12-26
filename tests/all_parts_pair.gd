extends "res://tests/all_parts.gd"
## The same home with two players: both at the same thing at once, one who leaves in the middle,
## one who comes back late, and a host who stops and starts again. Nothing may get lost or doubled.

const PORT := 24651
const P := C + Vector3i(6, 1, 0)          # a room higher up, with open water under its pool
var role := ""
var sync := ""


func _ready() -> void:
	quiet = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	b = world.base
	began = Engine.get_physics_frames()
	if role == "host":
		await _host()
	else:
		await _guest()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func mark(name_: String, words: Variant = 1) -> void:
	var f := FileAccess.open(sync.path_join(name_ + ".part"), FileAccess.WRITE)
	f.store_var(words)
	f.close()
	DirAccess.rename_absolute(sync.path_join(name_ + ".part"), sync.path_join(name_))


func seen_mark(name_: String, seconds := 60.0) -> bool:
	var ok := await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)
	if not ok:
		check(false, "%s waits for %s" % [role, name_])
	return ok


func said(name_: String) -> Variant:
	var f := FileAccess.open(sync.path_join(name_), FileAccess.READ)
	return f.get_var() if f != null else null


## Both go on at the same moment. The guest names it, the host agrees.
func together(name_: String) -> void:
	mark("%s_%s" % [name_, role])
	await seen_mark("%s_%s" % [name_, "guest" if role == "host" else "host"], 90.0)
	if role == "host":
		mark(name_ + "_at", Time.get_unix_time_from_system() + 0.4)
	await seen_mark(name_ + "_at", 30.0)
	var at: float = said(name_ + "_at")
	while Time.get_unix_time_from_system() < at:
		await get_tree().process_frame


## What both must see alike, as rows of words.
func digest() -> Dictionary:
	var out := {}
	for p: Base.Piece in b.pieces.values():
		var data := {}
		for key: String in ["items", "wants", "line_links", "color", "open", "fish", "slots", "Hazel", "Moss", "owner", "on"]:
			if p.data.has(key) and not (p.data[key] is Dictionary and p.data[key].is_empty()):
				data[key] = p.data[key] if p.data[key] is not PackedInt32Array else Array(p.data[key])
		out["piece %d" % p.id] = "%s %s %d %.2f,%.2f,%.2f %.2f %s" % [p.kind, p.cell, p.dir, p.pos.x, p.pos.y, p.pos.z, wrapf(p.yaw, -PI, PI), var_to_str(data).replace("\n", "")]
	for ship: Ship in world.shipyard.ships.values():
		out["ship %d" % ship.id] = "%s %s berth %d crew %s basket %s fits %s" % [ship.kind, ship.title, ship.berth, Array(ship.crew).map(func(n: int) -> bool: return n != 0), ship.get("basket"), ship.fitted]
	for id: int in world.cafe.places:
		var rec: Dictionary = world.cafe.places[id]
		out["cafe %d" % id] = "%s open %s menu %s hearts %s served %s" % [rec.name, rec.open, rec.menu.map(func(l: Dictionary) -> String: return l.dish), rec.hearts, rec.served]
	out.ideas = str(Ideas.bought.size())
	out.lines = str(b.tidy.lines.size())
	return out


func same(mine: Dictionary, theirs: Dictionary, when: String) -> void:
	var off := PackedStringArray()
	for key: String in mine:
		if mine[key] != theirs.get(key, "missing"):
			off.append("%s: %s | %s" % [key, mine[key], theirs.get(key, "missing")])
	for key: String in theirs:
		if not mine.has(key):
			off.append("%s: missing | %s" % [key, theirs[key]])
	check(off.is_empty(), "%s: both see the same %d things%s" % [when, mine.size(), "" if off.is_empty() else ", but " + "  //  ".join(off.slice(0, 8))])


func compare(when: String) -> void:
	await wait(1.5)
	if role == "guest":
		mark("digest_" + when, digest())
		return
	if await seen_mark("digest_" + when, 30.0):
		same(digest(), said("digest_" + when), when)


func total(name_: String, items: Array) -> void:
	## The guest tells what's in their pack; the host adds it all up.
	await wait(1.2)
	var mine := {}
	for item: String in items:
		mine[item] = Save.count(item)
	for thing: String in Save.pack:
		if PieceItems.is_one(thing):                   # a room in the pack is what it's made of
			var parts := PieceItems.worth(PieceItems.kind_of(thing), int(Save.pack[thing]))
			for item: String in items:
				mine[item] += int(parts.get(item, 0))
	mine["$"] = Save.money
	mine["fish"] = Save.bag.size()
	mark("%s_has_%s" % [name_, role], mine)


func sum_of(name_: String, item: String) -> int:
	await seen_mark("%s_has_guest" % name_)
	return int(said("%s_has_guest" % name_)[item]) + int(said("%s_has_host" % name_)[item])


func other() -> Player:
	for p: Player in world.players.values():
		if p != me():
			return p
	return null


func calm() -> void:
	world.lurker.set_physics_process(false)
	Controls.set_menu_open(false)


# ------------------------------------------------------------------ host

func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "max_players": 4, "rules": {"free_building": true, "free_ideas": true, "scary": false, "hunger": 0.0, "thirst": 0.0, "rain": 0}}) == "", "host starts")
	await wait(0.5)
	calm()
	Clock.now = Clock.DAY * 3.12
	await home()
	await make("side_room", "pod", C + Vector3i(0, 0, 2), 0.0, 0, inside(0.0, 1.0))
	await make("pool_room", "pod", P, 0.0, 0, Pieces.center(P) + Vector3(0, 1.0, 5.0))
	await make("pool", "walnut_pool", P, 0.0, 0, Pieces.center(P) + Vector3(0, 0.2, 1.1))
	if ids.pool != 0:
		await wait(1.2)
		world.shipyard.buy(ids.pool, "build", {}, {"kind": Ship.HAZELNUT})
		await wait(0.4)
		var nut: Ship = world.shipyard.home_ship(ids.pool)
		check(nut != null, "a Hazelnut is on the way (%s)" % main.hud._note.text)
		if nut != null:
			nut.build_left = 0.1
	await make("sofa", "sofa", Pieces.center(C + Vector3i(2, 0, 0)) + Vector3(0, 0, -0.7), 0.0, 0, Pieces.center(C + Vector3i(2, 0, 0)) + Vector3(0, 0.2, 0.9))
	await make("chest", "chest", inside(2.2, 0.9, C + Vector3i(0, 0, 0)))
	me().teleport(sand(4.4, -4.6) + Vector3.UP * 1.2)
	await wait(0.2)
	check(b.tidy.hang(ids.rope, ids.icebox).is_empty(), "the line hangs")
	await wait(0.3)
	Net.set_rule("free_building", false)
	mark("world", ids)
	await until(func() -> bool: return Net.roster.size() == 2, 60.0)
	await seen_mark("guest_in")
	await compare("joined")
	await _contests()
	await _leaving()


func _contests() -> void:
	# The same mussels.
	piece("icebox").data["items"] = {"mussel": 10}
	b._tell(piece("icebox"))
	me().teleport(inside(1.6, -1.2) + Vector3.UP * 0.2)
	await together("mussels")
	if role == "host":
		b.ask(ids.icebox, "get", {"items": {"mussel": 10}})
	await total("mussels", ["mussel"])
	var left := int(piece("icebox").data.items.get("mussel", 0))
	check(await sum_of("mussels", "mussel") + left == 10, "ten mussels stay ten when both take them (%s, %s, %d left)" % [said("mussels_has_host"), said("mussels_has_guest"), left])
	# The same new room.
	Save.give({"copper": 2, "glass": 3})
	me().teleport(Pieces.center(C + Vector3i(0, 0, 2)) + Vector3(0.6, 0.2, 0.0))
	await together("room")
	var spot := C + Vector3i(0, 0, 3)
	b.build("pod", spot, 0, Vector3.ZERO, 0.0)
	await total("room", ["copper", "glass"])
	var there := b.is_room(spot)
	check(there and await sum_of("room", "copper") == 2 and await sum_of("room", "glass") == 3, "one new room, paid once (%s, %s)" % [said("room_has_host"), said("room_has_guest")])
	# And both take it away.
	var id := b.piece_in(Base.key(spot, 1)).id
	mark("room_id", id)
	await together("away")
	b.take_down(id)
	await total("away", ["copper", "glass"])
	check(not b.is_room(spot) and await sum_of("away", "copper") == 4 and await sum_of("away", "glass") == 6, "and given back once (%s, %s)" % [said("away_has_host"), said("away_has_guest")])
	await compare("contests")
	# The same guest at the table, two plates.
	Save.give({"grilled_fish": 2})
	me().teleport(inside(-1.0, 1.2) + Vector3.UP * 0.2)
	me().hold_item("grilled_fish")
	await look_at_piece(piece("sign"), 1.0)
	await tap("reel")
	var rec: Dictionary = world.cafe.places.get(ids.sign, {})
	if not rec.is_empty():
		rec.wait = 0.0
	var got := [{}]
	check(await until(func() -> bool:
		for v: Dictionary in world.cafe.visits.values():
			got[0] = v
			return v.phase == "waiting"
		return false, 90.0), "a guest sits down")
	var v: Dictionary = got[0]
	mark("visit", v.get("id", 0))
	me().teleport(inside(-1.2, -0.6) + Vector3.UP * 0.2)
	await together("serve")
	b.kitchen.exchange(piece("sign"), "serve", "guest", "grilled_fish", v.id)
	await total("serve", ["grilled_fish"])
	check(await sum_of("serve", "grilled_fish") == 3 and v.phase == "eating", "four plates, one guest, one plate gone (%s, %s, %s)" % [said("serve_has_host"), said("serve_has_guest"), v.phase])
	await until(func() -> bool: return not world.cafe.left.is_empty(), 60.0)
	var row: Dictionary = world.cafe.left.values()[0].duplicate() if not world.cafe.left.is_empty() else {}
	mark("plate", row)
	print("  plate ", row)
	mark("before_pay_host", Save.money)
	me().teleport(inside(-1.2, -0.6) + Vector3.UP * 0.2)
	await wait(0.4)
	face(row.at)
	await together("plate")
	face(row.at)
	await tap("interact")
	await total("plate", [])
	check(world.cafe.left.is_empty() and await sum_of("plate", "$") == int(row.pay) + int(row.tip), "the coins come once (%s, %s of %d)" % [said("plate_has_host"), said("plate_has_guest"), int(row.pay) + int(row.tip)])
	# One seat among the fish, for two.
	me().teleport(Pieces.center(C + Vector3i(3, 0, 0)) + Vector3(0.9, 0.2, 0.9))
	await together("seat")
	face(b._edge_mid(Base.slot_key("bubble_window", C + Vector3i(3, 0, 0), 1)) + Vector3.UP * 0.6)
	await tap("interact")
	await wait(1.5)
	mark("sits_host", [me().sitting, me().global_position])
	await seen_mark("sits_guest")
	print("  seat: host %s guest %s" % [said("sits_host"), said("sits_guest")])
	check(said("sits_host")[0] and said("sits_guest")[0], "both sit in the bubble window")
	check((said("sits_host")[1] as Vector3).distance_to(said("sits_guest")[1]) > 0.9, "side by side and not in each other")
	await tap("up")
	await wait(0.5)
	# The sofa in the hall is for two.
	me().teleport(Pieces.center(C + Vector3i(2, 0, 0)) + Vector3(-0.7, 0.2, 0.9))
	await wait(0.3)
	me().sit(piece("sofa"))
	mark("on_sofa")
	await seen_mark("beside")
	await wait(1.2)
	var apart := me().global_position.distance_to(other().net_position)
	check(apart > 1.0 and apart < 1.4, "two sit side by side on a sofa under water (%.2f m)" % apart)
	world.together.sweet.ask(Sweet.LEAN, other().id)
	mark("asked_lean")
	check(await until(func() -> bool: return world.together.sweet.tie_of(1) != null and world.together.sweet.tie_of(1).kind == Sweet.LEAN, 8.0), "and lean on each other there")
	await wait(0.6)
	say("then: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return world.together.sweet.tie_of(1) != null and world.together.sweet.tie_of(1).has_meta("cover"), 3.0), "with a blanket")
	mark("covered")
	await wait(0.5)
	await tap("up")
	await wait(0.6)
	check(not me().sitting and b.is_room(Pieces.cell_of(me().global_position + Vector3.UP * 0.2)), "and stand up in the room")


func _leaving() -> void:
	# Dancing by the music box in the dome.
	var music := piece("music")
	piece("jar").data["sparks"] = 900.0
	b._tell(piece("jar"))
	b.power.rebuild()
	await wait(0.5)
	me().hold("rod")
	me().teleport(inside(0.4, 0.8) + Vector3.UP * 0.1)
	await wait(0.4)
	if not music.data.get("power_on", false):
		b.ask(music.id, "power_toggle")
	await seen_mark("dance_ready")
	await wait(1.0)
	var them := other()
	world.together.sweet.ask(Sweet.DANCE, them.id)
	await wait(0.3)
	mark("asked_dance")
	check(await until(func() -> bool: return world.together.sweet.tie_of(1) != null and world.together.sweet.tie_of(1).kind == Sweet.DANCE, 8.0), "a dance in the dome (music near %s)" % world.together.sweet.music_near(me().global_position))
	await wait(2.0)
	await picture("dance")
	check(b.in_air(Pieces.cell_of(me().global_position + Vector3.UP * 0.3), me().eye()) and not me().under, "still in the dome while they turn (%s)" % (me().global_position - Pieces.center(C)))
	mark("danced")
	check(await until(func() -> bool: return Net.roster.size() == 1, 15.0), "Moss leaves in the middle of it")
	await wait(0.5)
	var at := me().global_position
	me().yaw = 0.0
	press("forward")
	await wait(0.5)
	press("forward", false)
	check(world.together.sweet.tie_of(1) == null and me().global_position.distance_to(at) > 0.8, "and Hazel can walk on (%.2f m)" % me().global_position.distance_to(at))
	mark("left_1")
	await _sub_and_rod()
	# In bed.
	check(await until(func() -> bool: return Net.roster.size() == 2, 30.0), "Moss is back")
	await seen_mark("guest_in_2")
	await compare("back")
	world.clock.jump(0.86)
	mark("night")
	await seen_mark("in_bed")
	await wait(0.5)
	check(b.sleepers.size() == 1 and other().asleep, "Moss sleeps, Hazel is up (%s)" % [b.sleepers])
	mark("leave_bed")
	check(await until(func() -> bool: return Net.roster.size() == 1, 15.0), "Moss leaves asleep")
	await wait(0.6)
	check(b.sleepers.is_empty() and world.together.snug.rows.get(ids.bed, []).is_empty(), "the bed is free again (%s, %s)" % [b.sleepers, world.together.snug.rows])
	me().teleport(Pieces.center(C + Vector3i(3, 0, 0)) + Vector3(0.0, 0.2, 1.25))
	await wait(0.2)
	await look_at_piece(piece("bed"), 0.5)
	var day := Clock.day()
	await tap("interact")
	check(await until(func() -> bool: return Clock.day() > day and not me().asleep, 15.0), "and Hazel alone can sleep to the morning")
	# The host stops and starts again.
	var before := digest()
	check(world.save_world(), "saved")
	Save.store()
	Net.leave()
	await wait(1.0)
	check(Net.host({"port": coop_port(PORT), "max_players": 4, "rules": {"free_ideas": true, "scary": false, "hunger": 0.0, "thirst": 0.0, "rain": 0}}) == "", "host starts again")
	await wait(1.0)
	calm()
	same(before, digest(), "after stopping and starting")
	mark("again")
	check(await until(func() -> bool: return Net.roster.size() == 2, 40.0), "Moss comes back to it")
	await seen_mark("guest_in_3")
	await compare("again")
	mark("end")
	await wait(0.5)


# ------------------------------------------------------------------ guest

func _join(n: String) -> bool:
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	var ok := await until(func() -> bool: return Net.active and me() != null and world.players.has(1) and b.pieces.size() > 5, 20.0)
	check(ok, "guest is in %s" % n)
	calm()
	await wait(0.5)
	mark("guest_in" + n)
	return ok


func _guest() -> void:
	Save.player_name = "Moss"
	await seen_mark("world", 90.0)
	ids = said("world")
	if not await _join(""):
		return
	await compare("joined")
	me().teleport(inside(1.2, -1.6) + Vector3.UP * 0.2)
	await together("mussels")
	b.ask(ids.icebox, "get", {"items": {"mussel": 10}})
	await total("mussels", ["mussel"])
	Save.give({"copper": 2, "glass": 3})
	me().teleport(Pieces.center(C + Vector3i(0, 0, 2)) + Vector3(-0.6, 0.2, 0.0))
	await together("room")
	b.build("pod", C + Vector3i(0, 0, 3), 0, Vector3.ZERO, 0.0)
	await total("room", ["copper", "glass"])
	await seen_mark("room_id")
	await together("away")
	b.take_down(said("room_id"))
	await total("away", ["copper", "glass"])
	await compare("contests")
	Save.give({"grilled_fish": 2})
	await seen_mark("visit", 120.0)
	me().teleport(inside(-1.0, 0.4) + Vector3.UP * 0.2)
	me().hold_item("grilled_fish")
	await together("serve")
	b.kitchen.exchange(piece("sign"), "serve", "guest", "grilled_fish", said("visit"))
	await total("serve", ["grilled_fish"])
	await seen_mark("plate", 90.0)
	var row: Dictionary = said("plate")
	me().hold("rod")
	me().teleport(inside(-1.0, 0.4) + Vector3.UP * 0.2)
	await wait(0.4)
	face(row.at)
	await together("plate")
	face(row.at)
	await tap("interact")
	await total("plate", [])
	me().teleport(Pieces.center(C + Vector3i(3, 0, 0)) + Vector3(-0.9, 0.2, 0.9))
	await together("seat")
	face(b._edge_mid(Base.slot_key("bubble_window", C + Vector3i(3, 0, 0), 1)) + Vector3.UP * 0.6)
	await tap("interact")
	await wait(1.5)
	mark("sits_guest", [me().sitting, me().global_position])
	if me().sitting:
		await tap("up")
	await seen_mark("on_sofa")
	me().teleport(Pieces.center(C + Vector3i(2, 0, 0)) + Vector3(0.7, 0.2, 0.9))
	await wait(0.4)
	me().sit(piece("sofa"))
	await wait(0.6)
	mark("beside")
	await seen_mark("asked_lean")
	await wait(0.5)
	face(Together.chest(world.players[1]))
	await wait(0.3)
	say("asked: %s" % me().hands.prompt)
	await tap("interact")
	await seen_mark("covered")
	await wait(1.2)
	await tap("up")
	await wait(0.5)
	me().hold("rod")
	me().teleport(inside(0.4, -0.5) + Vector3.UP * 0.1)
	await wait(0.3)
	mark("dance_ready")
	await seen_mark("asked_dance")
	face(Together.chest(world.players[1]))
	await wait(0.4)
	say("asked: %s" % me().hands.prompt)
	await tap("interact")
	await seen_mark("danced")
	var had := [Save.pack.duplicate(), Save.money, Save.bag.size()]
	Net.leave()
	await wait(0.6)
	check([Save.pack, Save.money, Save.bag.size()] == had, "leaving in a dance costs nothing")
	await seen_mark("left_1")
	if not await _join("_5"):
		return
	await _sub_and_rod_guest()
	await seen_mark("out_of_sub", 40.0)
	if not await _join("_2"):
		return
	check(await until(func() -> bool: return me().boat() != null and me().boat().crew[0] == Net.my_id(), 4.0), "Moss sits at the helm again, where he left")
	await compare("back")
	await seen_mark("night")
	await wait(0.5)
	me().teleport(Pieces.center(C + Vector3i(3, 0, 0)) + Vector3(0.0, 0.2, 1.25))
	await wait(0.3)
	await look_at_piece(piece("bed"), 0.5)
	say("bed: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.6)
	check(me().asleep, "Moss is asleep")
	mark("in_bed")
	await seen_mark("leave_bed")
	Net.leave()
	await wait(0.6)
	await seen_mark("again", 90.0)
	if not await _join("_3"):
		return
	await compare("again")
	await seen_mark("end", 40.0)


# ------------------------------------------------------------------ a submarine, a rod in its holder, plates on a tray

func _sub_and_rod() -> void:
	await seen_mark("guest_in_5", 40.0)
	var pool: Base.Piece = piece("pool")
	var nut: Ship = world.shipyard.home_ship(pool.id)
	check(nut != null and nut.berth == Ship.Berth.HELD, "the Hazelnut waits in its pool")
	mark("nut", nut.id)
	check(await until(func() -> bool: return nut.crew[0] > 1, 20.0), "Moss takes the helm")
	me().teleport(Pieces.center(P) + Vector3(1.1, 0.2, -1.1))
	await wait(0.4)
	world.shipyard.order(nut.id, "board")
	check(await until(func() -> bool: return nut.crew[1] == 1, 4.0), "Hazel holds on behind")
	mark("behind")
	await seen_mark("drives", 30.0)
	await wait(0.4)
	var was := nut.global_position
	mark("leave_sub")
	check(await until(func() -> bool: return Net.roster.size() == 1, 15.0), "Moss leaves at the helm")
	await wait(1.5)
	check(nut.crew[0] == 0 and nut.crew[1] == 1 and nut.global_position.distance_to(was) < 25.0, "the ship stays, with Hazel on it (%s, %.1f m)" % [nut.crew, nut.global_position.distance_to(was)])
	say("passenger: %s | %s" % [me().hands.prompt, me().hands.keys])
	press("forward")
	await wait(0.8)
	press("forward", false)
	check(await until(func() -> bool: return nut.crew[0] == 1, 3.0), "and Hazel can take the helm")
	world.shipyard.order(nut.id, "leave")
	await wait(0.6)
	check(me().boat() == null, "or get out")
	me().teleport(inside(0.4, 0.8) + Vector3.UP * 0.1)
	mark("out_of_sub")


func _sub_and_rod_guest() -> void:
	await seen_mark("nut", 30.0)
	var nut: Ship = world.shipyard.ships.get(said("nut"))
	me().teleport(Pieces.center(P) + Vector3(1.1, 0.2, 1.1))
	await wait(0.5)
	world.shipyard.order(nut.id, "board")
	await seen_mark("behind", 30.0)
	world.shipyard.order(nut.id, "launch")
	check(await until(func() -> bool: return nut.berth == Ship.Berth.FREE, 10.0), "down through the pool (%d)" % nut.berth)
	press("forward")
	await wait(3.0)
	mark("drives")
	await seen_mark("leave_sub")
	press("forward", false)
	Net.leave()
