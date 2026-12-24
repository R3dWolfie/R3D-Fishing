extends "res://tests/from_012.gd"
## The same for 0.13.0: rooms under water with a restaurant in one of them, one of everything the
## hammer could build, a ship of each kind, two people who belong together and a pack with every item.


func _ready() -> void:
	await start()
	var f := FileAccess.open(Save.path.get_basename() + "_was.bin", FileAccess.READ)
	was = f.get_var()
	f.close()
	quiet = true
	check(Save.money == was.money + Save.gear_deal.back and Save.pack == was.pack and _fish(Save.bag) == _fish(was.bag), "money, %d kinds of things and %d fish came along" % [Save.pack.size(), Save.bag.size()])
	was.pair.erase("ok")                   # that's for the world's own copy
	check(Save.pair == was.pair and Save.love_notes == was.notes, "and who we belong with, and a note")
	Net.play_solo()
	await wait(0.2)
	world.lurker.set_physics_process(false)
	begin_watch()
	var b: Base = world.base
	check(b.pieces.size() == was.pieces.size() and b.strangers.is_empty(), "all %d pieces are there (%d, strangers %s)" % [was.pieces.size(), b.pieces.size(), b.strangers.map(func(r: Array) -> String: return r[1])])
	var kinds := {}
	for p: Base.Piece in b.pieces.values():
		kinds[p.kind] = p
	var lost: Array = was.pieces.map(func(r: Array) -> String: return r[1]).filter(func(k: String) -> bool: return not kinds.has(k))
	check(kinds.size() > 260 and lost.is_empty(), "%d kinds of pieces (%s)" % [kinds.size(), lost])
	var changed := differ(was.pieces, now_rows())
	for line: String in changed.slice(0, 30):
		print("   ", line)
	check(not Array(changed).any(func(line: String) -> bool: return " is gone" in line or " kind:" in line or " cell:" in line or " pos:" in line or " yaw:" in line), "each where it was")
	var loose := b.slots.keys().filter(func(k: Vector4i) -> bool: return not b.strength.has(k)).map(func(k: Vector4i) -> String: return b.kind_in(k))
	loose.sort()
	check(loose == ["boathouse", "houseboat_dock", "landing", "ramp", "stairs", "walnut_pool"], "nothing hangs in the air that didn't before (%s)" % [loose])
	for p: Base.Piece in b.pieces.values():
		if p.node == null or p.node.get_child_count() == 0:
			print("   no model: ", p.kind)
	_sea(b)
	_ships()
	await _use(kinds)
	await _again()
	Net.leave()
	await get_tree().process_frame
	finish()


func _fish(bag: Array) -> Array:
	return bag.map(func(f: Dictionary) -> Array: return [int(f.species), snappedf(f.weight, 0.01), int(f.value)])


## The rooms on the sea floor, the restaurant in the dome and the basket line that feeds it.
func _sea(b: Base) -> void:
	var rooms := b.rooms.keys().filter(func(c: Vector3i) -> bool: return b.rooms[c] in ["pod", "big_dome"])
	check(rooms.size() == 11 and rooms.all(func(c: Vector3i) -> bool: return b.reef.can_get_in(c)), "%d cells of round rooms, all with a way in" % rooms.size())
	for p: Base.Piece in b.pieces.values():
		if p.kind in ["big_bed", "stove", "cafe_icebox"] and p.pos.y < 0.0:
			check(not b.is_wet(p.pos + Vector3.UP * 0.4), "%s down there is dry" % p.kind)
	var rope: Base.Piece = first("mussel_rope")
	check(b.tidy.line_count(rope.id) == was.tidy, "the basket line hangs from the mussel rope")
	var rec: Dictionary = world.cafe.places.values()[0]
	var had: Dictionary = was.cafe.places.values()[0]
	check(world.cafe.places.size() == 1 and rec.name == had.name and rec.open and rec.hearts == had.hearts and rec.served == had.served and rec.share == had.share and rec.menu == had.menu, "%s is open, with its hearts and its till" % rec.name)
	check(world.together.pairs.book.keys() == was.together.pairs.book.keys(), "the world knows who belongs together")


func _ships() -> void:
	var y := world.shipyard
	check(y.ships.size() == was.ships.size(), "%d ships" % y.ships.size())
	for card: Dictionary in was.ships:
		var ship: Ship = y.ships.get(card.id)
		if ship == null:
			check(false, "%s is gone" % card.title)
			continue
		check(ship.kind == card.kind and ship.title == card.title and ship.fitted == card.fits and ship.items == card["items"] and ship.berth == card.berth and ship.home == card.home and ship.paint == card.paint and absf(ship.jar - card.jar) < 0.02,
			"%s the %s: name, place, %d fittings and basket" % [ship.title, ship.kind, ship.fitted.size()])
		if card.has("rooms"):
			var now: Variant = ship.cabin.save()
			check(var_to_str(now) == var_to_str(card.rooms), "its rooms are as they were")


## Looks at one of everything, the way a player walks past, and works what E would work.
func _use(kinds: Dictionary) -> void:
	var said := 0
	for kind: String in kinds:
		var p: Base.Piece = kinds[kind]
		me().teleport(p.at() + Vector3(0.7, 0.3, 1.1))
		await wait(0.07)
		face(p.at() + Vector3.UP * 0.4)
		await wait(0.07)
		if not me().hands.prompt.is_empty():
			said += 1
	check(said > 120, "%d of them say something when looked at" % said)
	for id: String in Save.pack:
		if Items.mesh_of(id) == null:
			check(false, "%s has no model" % id)


func _again() -> void:
	await wait(0.5)
	world.save_world()
	var one := now_rows()
	var ships := world.shipyard.save_state()
	var state := _people()
	var cafe := world.cafe.save_state().duplicate(true)
	Net.leave()
	await wait(0.3)
	Net.play_solo()
	await get_tree().physics_frame
	var again := differ(one, now_rows())
	for line: String in again.slice(0, 20):
		print("   again: ", line)
	check(again.is_empty(), "saved and opened again, nothing changed")
	var two := world.shipyard.save_state()
	var off := 0
	for i in ships.size():
		for key: String in ships[i]:
			if var_to_str(ships[i][key]) != var_to_str(two[i].get(key)):
				off += int(key not in ["at", "yaw"])
				print("   again, ship %s: %s -> %s" % [key, short(ships[i][key]), short(two[i].get(key))])
	check(off == 0, "the ships too")
	check(var_to_str(state) == var_to_str(_people()) and var_to_str(cafe.places) == var_to_str(world.cafe.save_state().places), "and the people and the restaurant")


## Without when each was last seen.
func _people() -> Dictionary:
	var out := world.together.save_state().duplicate(true)
	for who: String in out.gifts.people:
		out.gifts.people[who][1] = 0
	return out
