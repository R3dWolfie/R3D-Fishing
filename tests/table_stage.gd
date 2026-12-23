extends "res://tests/cafe_stage.gd"
## Pictures of what's on the tables: tools/shots.sh /folder table[:fresh_pass,fresh_guest,...]

const Tables := preload("res://tests/table_fixture.gd")

var _which := "hut"


func _scenes() -> Array:
	return ["fresh_pass", "fresh_board", "fresh_guest", "fresh_name", "dishes_day", "dishes_lamp", "strange", "forms", "cookbook", "own_card", "oven", "belt_day", "belt_close", "belt_take", "belt_night", "belt_long", "belt_sea", "play_belt"] + (["many"] if "many" in _only else [])


# ------------------------------------------------------------------ dishes of your own

const TWELVE := [["pan", ["catch:sprat", "lemon", "potato"]], ["pot", ["mussel", "lemon", "kettle_mint"]], ["pan", ["egg", "tomato", "kale"]], ["slab", ["shrimp", "sea_grapes", "lemon"]],
	["oven", ["flour", "cherry", "chocolate"]], ["pot", ["pumpkin", "glowcap", "sea_salt"]], ["pan", ["crab", "sweetcorn", "honey"]], ["slab", ["apple", "coconut", "kettle_mint"]],
	["pot", ["catch:noodle_eel", "noodle_kelp", "radish"]], ["oven", ["flour", "carrot", "honey", "egg"]], ["pan", ["potato", "pea", "carrot", "sea_salt"]], ["pot", ["roe", "pearl_barley", "kale"]]]


func _own(row: Array) -> String:
	return OwnDish.key_for(row[0], row[1])


## Plates of these on the round table, four in the middle and eight round them.
func _laid(list: Array) -> Node3D:
	var table: Base.Piece = base.pieces[at.round]
	var root := Node3D.new()
	root.position = table.pos + Vector3.UP * (Base.top_of(table) - table.pos.y + 0.019)
	world.add_child(root)
	for i in list.size():
		var m := MeshInstance3D.new()
		m.mesh = DishLooks.mesh(_own(list[i]))
		m.material_override = Scenery.material()
		m.scale = Vector3.ONE * 0.42
		var a := (i - 4) * TAU / 8.0 + 0.2 if i > 3 else i * TAU / 4.0 + 0.6
		m.position = Vector3(cos(a), 0, sin(a)) * (0.655 if i > 3 else 0.262)
		if i > 3:
			m.rotation.y = -a
		root.add_child(m)
	return root


func _set_table(name_: String, part: float, fill: float, from: Vector3, fov: float) -> void:
	await _hut(part)
	main.hud._root.visible = false
	for id: int in cafe.view._menus:
		cafe.view._menus[id].hide()
	var root := _laid(TWELVE)
	await _settle(20)
	_look(root.position + from, root.position + Vector3(0, 0.0, 0.04), fov, fill)
	await _settle(4)
	await _snap(name_)
	root.queue_free()
	main.hud._root.visible = true


func _dishes_day() -> void:
	await _set_table("dishes_day", 0.36, 0.35, Vector3(0.15, 1.35, 1.25), 50.0)


func _dishes_lamp() -> void:
	await _set_table("dishes_lamp", 0.80, 0.5, Vector3(-0.35, 1.25, 1.35), 50.0)


## A dozen pages, as a player sees them at 900 x 600. Then the same with the book full.
func _book_of(n: int) -> void:
	var own := base.kitchen.own
	own.reset()
	var names := {0: "Pier pie, sort of", 2: "Sunday eggs", 6: "Moss's mistake"}
	for i in n:
		var key := _own(TWELVE[i])
		OwnDish.pages[key] = {"name": names.get(i, ""), "by": ["Hazel", "Moss", "Hazel", "Clover"][i % 4], "key": Cafe.my_key() if i % 4 in [0, 2] else "x", "n": i + 1}
		OwnDish.rename(key)


func _cookbook() -> void:
	await _hut(0.5)
	_book_of(7)
	var stove: Base.Piece = base.pieces[at.stove]
	stove.data["card"] = _own(TWELVE[0])
	base._tell(stove)
	await _mine(stove.pos + Vector3(0.1, 0.05, 1.5), stove.node.to_global(KitchenRules.CARD))
	base.kitchen.own.stove = stove.id
	base.kitchen.own.page = _own(TWELVE[0])
	main.hud.panels.open(OwnPage.KIND)
	await _settle(30)
	await _snap("cookbook")
	main.hud.panels.close()
	_book_of(12)
	_dish_in_paw(Cookbook.meal(_own(["pan", ["catch:butterbelly", "honey", "marshmallow"]]), 3))
	base.kitchen.own.stove = 0
	base.kitchen.own.page = _own(["pan", ["catch:butterbelly", "honey", "marshmallow"]])
	main.hud.panels.open(OwnPage.KIND)
	await _settle(30)
	await _snap("cookbook_full")
	base.kitchen.own.page = _own(TWELVE[6])
	main.hud.panels._show()
	await _settle(24)
	await _snap("cookbook_swap")
	main.hud.panels.close()
	base.kitchen.own.reset()


## The card over the stove, and the dish in the paws.
func _own_card() -> void:
	await _hut(0.5)
	_book_of(7)
	var stove: Base.Piece = base.pieces[at.stove]
	stove.data["card"] = _own(TWELVE[2])
	base._tell(stove)
	world.me.pick(6)                    # empty paws
	await _mine(stove.pos + Vector3(0.1, 0.05, 1.45), stove.node.to_global(KitchenRules.CARD))
	await _snap("own_card")
	_dish_in_paw(Cookbook.meal(_own(TWELVE[2]), 3))
	var board: Base.Piece = base.pieces[at.board]
	_rec().menu = [{"dish": _own(TWELVE[0]), "name": "", "price": 1}, {"dish": "crab_cakes", "name": "", "price": 1}, {"dish": _own(TWELVE[6]), "name": "", "price": 1}, {"dish": _own(TWELVE[4]), "name": "", "price": 0}]
	cafe.tell(at.sign)
	await _settle(12)
	await _mine(board.pos + Vector3(0.05, 0.05, 1.3), board.node.to_global(Vector3(0, CafeLooks.LINE_TOP - CafeLooks.LINE_STEP * 4, 0.1)))
	await _snap("own_board")
	base.kitchen.own.reset()


## Four tarts in the oven, and a guest with one.
func _oven() -> void:
	await _hut(0.6)
	var key := _own(TWELVE[4])
	base._add(9100, "oven", Vector3i.ZERO, 0, Vector3(9.9, 1.3, -48.2), 0.0, {"tin": {"bake": key, "heat": 0.0}, "fire_heat": 24.0, "fire_start": Clock.now, "fire_until": Clock.now + 90.0}, false)
	await _settle(12)
	var p: Base.Piece = base.pieces[9100]
	world.me.pick(6)                    # empty paws
	await _mine(p.node.to_global(Vector3(0.1, 0.05, 1.9)), p.node.to_global(BakeRules.DOOR))
	await _snap("own_oven")


## Whatever the paws happen to grab: tables full of mixes, to look for one that isn't right.
func _many() -> void:
	await _hut(0.36)
	main.hud._root.visible = false
	for id: int in cafe.view._menus:
		cafe.view._menus[id].hide()
	var foods: Array = OwnDish.FOOD.keys().filter(func(id: String) -> bool: return not id in OwnDish.ONLY_BOWL) + ["catch:sprat", "catch:butterbelly", "catch:grumpfish", "catch:moonjaw", "catch:noodle_eel", "catch:prismit"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for n in 5:
		var list: Array = []
		for i in 12:
			var ids: Array = []
			for j in 2 + i % 3:
				ids.append(foods[(n * 60 + i * 5 + j * 7 + rng.randi() % 5) % foods.size()])
			list.append([["pan", "pot", "slab", "oven"][i % 4], ids])
		var root := _laid(list)
		await _settle(8)
		_look(root.position + Vector3(0.0, 1.45, 0.85), root.position + Vector3(0, 0.0, 0.03), 52.0, 0.35)
		await _settle(4)
		for row: Array in list:
			print("DISH ", row[0], " ", row[1], "  ", OwnDish.title(_own(row)), "  like ", OwnDish.like(_own(row)), "  ", OwnDish.missing(_own(row)))
		await _snap("many_%d" % n)
		root.queue_free()
	main.hud._root.visible = true


## One after the other, close up.
func _close(name_: String, row: Array) -> void:
	var table: Base.Piece = base.pieces[at.round]
	var m := MeshInstance3D.new()
	m.mesh = DishLooks.mesh(_own(row))
	m.material_override = Scenery.material()
	m.scale = Vector3.ONE * 0.42
	m.position = table.pos + Vector3(0.45, Base.top_of(table) - table.pos.y + 0.019, 0.35)
	world.add_child(m)
	_look(m.position + Vector3(0.10, 0.36, 0.38), m.position + Vector3(0, 0.025, 0), 40.0, 0.35)
	await _settle(6)
	print("DISH ", name_, "  ", OwnDish.title(_own(row)), "  like ", OwnDish.like(_own(row)))
	await _snap(name_)
	m.queue_free()


func _strange() -> void:
	await _hut(0.36)
	main.hud._root.visible = false
	await _settle(16)
	var n := 0
	for row: Array in [["pan", ["catch:butterbelly", "honey", "marshmallow"]], ["pot", ["crab", "chocolate", "cherry", "sea_salt"]], ["slab", ["egg", "kettle_mint", "roe", "apple"]], ["oven", ["mussel", "marshmallow", "radish", "glowcap"]]]:
		n += 1
		await _close("strange_%d" % n, row)
	main.hud._root.visible = true


## The same three things from the pan, the pot, the oven and the ice.
func _forms() -> void:
	await _hut(0.36)
	main.hud._root.visible = false
	await _settle(16)
	for from: String in ["pan", "pot", "oven", "slab"]:
		await _close("form_" + from, [from, ["shrimp", "tomato", "lemon"]])
	main.hud._root.visible = true


func _fish_day() -> void:
	var rec := _rec()
	rec.menu = [{"dish": "salt_sprat", "name": "", "price": 1}, {"dish": "moon_chowder", "name": "Moonlight chowder", "price": 2},
		{"dish": "tide_skewers", "name": "", "price": 0}, {"dish": "bake:fish_pie", "name": "", "price": 1}, {"dish": "honey_custard", "name": "", "price": 1}]
	cafe.tell(at.sign)
	for i in 3:
		cafe.caught.landed(1, FishDB.ids().find("sprat"))
	var p: Base.Piece = base.pieces[at.pass_]
	p.data.hot = []
	_put_on_pass("salt_sprat", 3, 2)
	_put_on_pass("tide_skewers", 3, 1)
	_put_on_pass("honey_custard", 3, 1)
	await _settle(20)


func _fresh_pass() -> void:
	await _hut(0.45)
	await _fish_day()
	var p: Base.Piece = base.pieces[at.pass_]
	world.me.pick(6)                    # empty paws
	await _mine(p.node.to_global(Vector3(-0.35, 0.05, 1.30)), p.node.to_global(CafePass.SPOTS[0] + Vector3(0.1, 0, 0)))
	await _snap("fresh_pass")
	main.hud._root.visible = false
	_look(p.node.to_global(Vector3(-0.2, 1.75, -1.35)), p.node.to_global(Vector3(-0.42, 1.0, -0.1)), 42.0, 0.4)
	await _settle(4)
	await _snap("fresh_close")
	main.hud._root.visible = true


func _fresh_board() -> void:
	await _hut(0.35)
	await _fish_day()
	world.me.pick(6)                    # empty paws
	var p: Base.Piece = base.pieces[at.board]
	await _mine(p.pos + Vector3(0.05, 0.05, 1.3), p.node.to_global(Vector3(0, CafeLooks.LINE_TOP - 0.02, 0.1)))
	await _snap("fresh_board")


## Oskar has a plate of today's sprat, and asks.
func _fresh_guest() -> void:
	await _hut(0.6)
	await _fish_day()
	_sit("juno", 3, "eating", "honey_custard", Cookbook.meal("honey_custard", 3))
	var v := _sit("oskar", 0, "waiting", "salt_sprat")
	await _settle(16)
	cafe.guests.serve(v, Cookbook.meal("salt_sprat", 3), Cafe.my_key(), Cafe.my_key(), "lemon")
	var row := cafe.site(at.sign).place(v.key)
	var head := cafe.guests.head_of(v)
	var spot: Vector3 = row.rest + (row.face as Vector3) * 2.15 + (row.face as Vector3).cross(Vector3.UP) * 0.9
	world.me.pick(6)
	await _mine(Vector3(spot.x, 1.35, spot.z), head - Vector3.UP * 0.42)
	await _settle(16)
	await _snap("fresh_guest")


## A friend stands by. Minnow asks, and the friend's name floats up.
func _fresh_name() -> void:
	await _hut(0.5)
	await _fish_day()
	main.hud._root.visible = false
	var look := Wardrobe.of_animal("fox")
	look.wear = {"hat": ["straw_hat", 35], "top": ["overalls", 13]}
	Net.roster[2] = {"name": "Hazel", "color": 3, "look": {"character": Wardrobe.tidy(look), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.roster_changed.emit()
	await _settle(4)
	var v := _sit("minnow", 2, "waiting", "salt_sprat")
	var row := cafe.site(at.sign).place(v.key)
	var head := cafe.guests.head_of(v)
	var right := (row.face as Vector3).cross(Vector3.UP)
	var beside: Vector3 = row.rest + right * 1.25 + (row.face as Vector3) * 0.25
	var hazel: Player = world.players[2]
	hazel.held = "rod"
	var spot := Vector3(beside.x, 1.3, beside.z)
	hazel.global_position = spot
	hazel.net_position = spot
	hazel.yaw = atan2(-(head.x - spot.x), -(head.z - spot.z)) + 0.9
	hazel.rotation.y = hazel.yaw
	await _settle(16)
	cafe.guests.serve(v, Cookbook.meal("salt_sprat", 3), Cafe.my_key(), Cafe.my_key(), "")
	_look(head + (row.face as Vector3) * 3.0 + right * 0.35 + Vector3.UP * 0.30, head + right * 0.60 + Vector3.UP * 0.10, 50.0, 0.4)
	await _settle(26)
	cafe.caught.float_name(hazel, head, "Hazel")
	await _settle(16)
	await _snap("fresh_name")
	Net.roster.erase(2)
	Net.roster_changed.emit()
	main.hud._root.visible = true


# ------------------------------------------------------------------ the nutshell belt

func _plan(f: Fixture, homes: bool) -> Dictionary:
	if _which == "hut":
		return f.hut(homes)
	var own := Tables.new()
	var out: Dictionary = own.call(_which, homes)
	f.rows = own.rows
	f.next = own.next
	return out


func _belt_hut(part: float, which := "belt_hut") -> void:
	_which = which
	await _hut(part)
	_which = "hut"
	for row: Dictionary in base.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind in ["rug", "bookshelf", "cafe_lantern"] and p.pos.distance_to(base.pieces[at.belt].pos) < 2.2).map(func(p: Base.Piece) -> Dictionary: return {"id": p.id}):
		base._remove(row.id)
	base.pieces[at.pass_].data.hot = []
	_put_on_pass("crab_cakes", 3, 2, "lemon")
	await _settle(6)


func _send(list: Array) -> void:
	var p: Base.Piece = base.pieces[at.belt]
	var ride := CafeBelt.ride(p)
	for i in list.size():
		if list[i] != "":
			ride[i] = {"item": list[i], "by": "", "name": "Hazel", "trim": "", "at": Clock.now - 8.0}
	p.data["ride"] = ride
	base._tell(p)


## Places at the belt, nearest to an angle first.
func _place_by(angle: float) -> int:
	var s := cafe.site(at.sign)
	var p: Base.Piece = base.pieces[at.belt]
	var best := -1
	var most := -2.0
	for i in s.places.size():
		if s.places[i].table != at.belt:
			continue
		var to: Vector3 = (s.places[i].rest - p.pos).normalized()
		var d := to.dot(Vector3(sin(angle), 0, cos(angle)))
		if d > most:
			most = d
			best = i
	return best


func _belt_guests() -> void:
	_sit("tilly", _place_by(-2.5), "waiting", "honey_custard")
	_sit("oskar", _place_by(2.6), "eating", "moon_chowder", Cookbook.meal("moon_chowder", 3))
	_sit("minnow", _place_by(1.5), "waiting", "tide_skewers")
	_sit("gus", _place_by(-1.5), "enjoying", "crab_cakes", Cookbook.meal("crab_cakes", 3))


func _ride_all() -> Array:
	return [Cookbook.meal("honey_custard", 3), Cookbook.meal(_own(TWELVE[2]), 3), "", Cookbook.meal("crab_cakes", 3), Cookbook.meal(_own(TWELVE[1]), 3), "", Cookbook.meal("tide_skewers", 3)]


func _belt_day() -> void:
	await _belt_hut(0.36)
	main.hud._root.visible = false
	_send(_ride_all())
	_belt_guests()
	_freeze()
	await _settle(24)
	var mid: Vector3 = base.pieces[at.belt].pos
	_look(mid + Vector3(-1.5, 2.35, 3.1), mid + Vector3(-0.05, 0.62, -0.1), 52.0, 0.4)
	await _settle(6)
	await _snap("belt_day")
	_send(["", "", "", "", "", "", ""])
	base.pieces[at.belt].data.ride = []
	base._tell(base.pieces[at.belt])
	await _settle(12)
	_look(mid + Vector3(0.9, 1.85, 1.9), mid + Vector3(0.0, 0.72, 0.05), 50.0, 0.4)
	await _settle(6)
	await _snap("belt_empty")
	_freeze(false)
	main.hud._root.visible = true


func _belt_close() -> void:
	await _belt_hut(0.40)
	main.hud._root.visible = false
	_send(_ride_all())
	_freeze()
	await _settle(20)
	var p: Base.Piece = base.pieces[at.belt]
	for n: int in [1, 4]:
		var place := CafeBelt.place_at(p.kind, float(n) / CafeBelt.COUNT[p.kind], Clock.now)
		var where := p.node.to_global(place.origin)
		var out := p.node.global_basis * place.basis.z
		var along := p.node.global_basis * place.basis.x
		_look(where + out * 0.62 + along * 0.22 + Vector3.UP * 0.50, where + Vector3.UP * 0.05, 46.0, 0.35)
		await _settle(4)
		await _snap("belt_close_%d" % n)
	_freeze(false)
	main.hud._root.visible = true


## Minnow's plate comes past, and hops out.
func _belt_take() -> void:
	await _belt_hut(0.50)
	main.hud._root.visible = false
	_send(_ride_all())
	var v := _sit("minnow", _place_by(0.4), "waiting", "tide_skewers")
	_sit("tilly", _place_by(-0.7), "waiting", "honey_custard")
	_freeze()
	await _settle(20)
	var p: Base.Piece = base.pieces[at.belt]
	var row := cafe.site(at.sign).place(v.key)
	var head := cafe.guests.head_of(v)
	var side := (row.face as Vector3).cross(Vector3.UP)
	_look(head + (row.face as Vector3) * 2.0 + side * 1.15 + Vector3.UP * 0.75, head + (row.face as Vector3) * 0.40 - Vector3.UP * 0.22, 46.0, 0.4)
	var n := CafeBelt.nearest(p, row.plate, 2.0, 1)
	var ride := CafeBelt.ride(p)
	ride[n] = {"at": Clock.now}
	base._tell(p)
	cafe.guests.serve(v, Cookbook.meal("tide_skewers", 3), "", CafeBelt.BY, "")
	cafe.belt._took(at.sign, p.id, n, v.id)
	await _settle(3)
	await _snap("belt_take")
	_freeze(false)
	main.hud._root.visible = true


func _belt_night() -> void:
	await _belt_hut(0.79)
	main.hud._root.visible = false
	_send(_ride_all())
	_belt_guests()
	_freeze()
	await _settle(24)
	var mid: Vector3 = base.pieces[at.belt].pos
	_look(mid + Vector3(1.9, 2.0, 2.9), mid + Vector3(0.0, 0.70, 0.0), 52.0, 0.15)
	await _settle(6)
	await _snap("belt_night")
	_freeze(false)
	main.hud._root.visible = true


func _belt_long() -> void:
	await _belt_hut(0.62, "long_hut")
	main.hud._root.visible = false
	var list := _ride_all() + _ride_all() + ["", Cookbook.meal(_own(TWELVE[9]), 3), Cookbook.meal(_own(TWELVE[3]), 3)]
	_send(list)
	var seats := cafe.site(at.sign).places.size()
	for i in 7:
		var who: String = ["tilly", "oskar", "minnow", "gus", "ida", "juno", "pip"][i]
		var phase: String = ["waiting", "eating", "waiting", "enjoying", "eating", "waiting", "eating"][i]
		var dish: String = ["honey_custard", "moon_chowder", "tide_skewers", "crab_cakes", _own(TWELVE[1]), "crab_cakes", "honey_custard"][i]
		_sit(who, (i * 5) % seats, phase, dish, "" if phase == "waiting" else Cookbook.meal(dish, 3))
	_freeze()
	await _settle(24)
	var mid: Vector3 = base.pieces[at.belt].pos
	_look(mid + Vector3(-3.6, 2.5, 2.9), mid + Vector3(0.1, 0.55, -0.2), 60.0, 0.4)
	await _settle(6)
	await _snap("belt_long")
	_freeze(false)
	main.hud._root.visible = true


func _belt_sea() -> void:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Clock.now = Clock.DAY * 9.45
	var f := Tables.new()
	at = f.belt_reef()
	base.load_state(f.rows)
	await get_tree().physics_frame
	cafe._mind_signs()
	var rec := _rec()
	rec.name = "The Salty Paw"
	rec.menu = [{"dish": "crab_cakes", "name": "", "price": 1}, {"dish": "honey_custard", "name": "", "price": 2}]
	rec.hearts = 130.0
	rec.open = true
	rec.wait = 9999.0
	main.hud._root.visible = false
	var y := Pieces.level_y(-3)
	world.me.teleport(Vector3(15.6, y + 0.1, -60.2))
	_send(_ride_all())
	_sit("minnow", _place_by(2.6), "waiting", "tide_skewers")
	_sit("juno", _place_by(-2.6), "eating", "honey_custard", Cookbook.meal("honey_custard", 3))
	_sit("ida", _place_by(1.5), "waiting", "crab_cakes")
	_freeze()
	await _settle(30)
	var mid: Vector3 = base.pieces[at.belt].pos
	_look(mid + Vector3(-3.3, 1.75, 1.2), mid + Vector3(0.2, 0.75, -0.1), 60.0, 0.5)
	await _settle(4)
	await _snap("belt_sea")
	_freeze(false)
	main.hud._root.visible = true


func _play_belt() -> void:
	await _belt_hut(0.5)
	_send(_ride_all())
	_belt_guests()
	_dish_in_paw(Cookbook.meal(_own(TWELVE[6]), 3))
	_freeze()
	await _settle(14)
	var p: Base.Piece = base.pieces[at.belt]
	await _mine(p.pos + Vector3(-0.55, 0.05, 2.2), CafeBelt.shell_at(p, CafeBelt.nearest(p, p.pos + Vector3(-0.2, 0, 0.6), 2.0, 1)))
	await _snap("play_belt")
	_freeze(false)
