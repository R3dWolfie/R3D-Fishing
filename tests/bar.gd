extends "res://tests/electric.gd"
## The coffee bar and somebody who makes the coffee: the piece and its stools, guests who come just for
## a coffee, a neighbour with the foam jug, on land and in rooms under the sea. Alone, then a host and a
## guest: tools/test.sh bar [--solo|--coop]. PART=barista for one of them, PART=econ measures days.

const BAR_PARTS := ["piece", "stools", "coffee_only", "waffle_too", "hired", "barista", "learns", "why", "stored", "kept", "below"]
const MID := Vector3(17.1, 1.3, -43.0)       # the middle of the bar. Its front looks west


func _solo() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.set_menu_open(false)
	for part: String in BAR_PARTS + ["days"]:
		if _part == part or _part.is_empty() and part != "days":
			await call("_" + part)


# ------------------------------------------------------------------ the place

func _on_bar(x: float, out: float, up := 0.0) -> Vector3:
	return MID + Vector3(x, up, out).rotated(Vector3.UP, -PI * 0.5)


func _rows(bar: bool, homes := 3) -> Array:
	var f := Fixture.new()
	at = {}
	for x in range(1, 7):
		for z in range(-16, -11):
			f.put("floor", Vector3i(x, 0, z))
			if z == -16:
				f.put("wall", Vector3i(x, 0, z), 3)
			if z == -12:
				f.put("round_window" if x != 2 else "door", Vector3i(x, 0, z), 1)
			if x == 6:
				f.put("window", Vector3i(x, 0, z), 0)
			if x == 1:
				f.put("door" if z == -14 else "wall", Vector3i(x, 0, z), 2)
	at.sign = f.prop("cafe_sign", Vector3(9.3, 1.3, -35.6))
	at.board = f.prop("cafe_board", Vector3(12.0, 1.3, -35.6))
	at.stove = f.prop("electric_stove", Vector3(3.6, 1.3, -48.45))
	at.icebox = f.prop("cafe_icebox", Vector3(8.6, 1.3, -48.8), 0.0, {"items": {}})
	at.pass_ = f.prop("cafe_pass", Vector3(5.2, 1.3, -45.15), PI, {})
	at.round = f.prop("dinner_table", Vector3(10.2, 1.3, -40.6))
	for i in 4:
		var a := i * PI / 2.0
		f.prop("chair", Vector3(10.2 + sin(a) * 1.38, 1.3, -40.6 + cos(a) * 1.38), a)
	at.table = f.prop("table", Vector3(5.6, 1.3, -40.4))
	f.prop("stool", Vector3(5.15, 1.3, -39.42))
	f.prop("stool", Vector3(6.05, 1.3, -41.40))
	at.far = f.prop("table", Vector3(11.6, 1.3, -45.3), PI / 2)
	f.prop("bench", Vector3(12.75, 1.3, -45.3), PI / 2)
	f.prop("chair", Vector3(10.42, 1.3, -45.3), -PI / 2)
	at.t3 = f.prop("table", Vector3(11.6, 1.3, -48.6))
	at.iron = f.prop("waffle_iron", Vector3(11.6, Base.top_of(_dummy("table")) + 1.3, -48.6))
	at.jar = f.prop("granny_jar", Vector3(18.4, 1.3, -47.0), 0.0, {"sparks": 3000.0})
	at.jar2 = f.prop("granny_jar", Vector3(2.2, 1.3, -47.0), 0.0, {"sparks": 3000.0})
	if bar:
		at.bar = f.prop(ElectricData.BAR, MID, -PI * 0.5)
		for i in 3:
			at["stool%d" % i] = f.prop("stool", _on_bar(-0.85 + 0.85 * i, 0.80))
		at.coffee = f.prop("coffee_machine", _on_bar(0.0, CoffeeBar.BACK, CoffeeBar.TOP), PI * 0.5)
	else:
		at.t2 = f.prop("table", Vector3(15.6, 1.3, -48.6))
		at.coffee = f.prop("coffee_machine", Vector3(15.6, Base.top_of(_dummy("table")) + 1.3, -48.6))
	at.homes = []
	for i in homes:
		at.homes.append(f.room(Vector3i(-2, 0, -14 - 3 * i), 0))
	return f.rows


func _dummy(kind: String) -> Base.Piece:
	var p := Base.Piece.new()
	p.kind = kind
	return p


func _open(bar := true, menu := ["crab_cakes", "garden_soup", "waffle"], rows := []) -> Dictionary:
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	cafe.reset()
	world.neighbours.reset()
	Save.pack.clear()
	Clock.now = Clock.DAY * 7.06
	b.load_state(rows if not rows.is_empty() else _rows(bar))
	b.power.invalidate()
	b.kitchen.send_to(1)
	me().teleport(Vector3(14.0, 1.35, -40.0) if rows.is_empty() else b.pieces[at.sign].pos + Vector3(0, 0.05, 1.2))
	await wait(1.4)
	var rec: Dictionary = cafe.places[at.sign]
	rec.hearts = 500.0
	rec.served = 3
	rec.owner = Cafe.my_key()
	rec.menu = menu.map(func(d: String) -> Dictionary: return {"dish": d, "name": "", "price": 1})
	rec.open = true
	rec.wait = 9999.0
	rec["bar_wait"] = 9999.0
	_p("coffee").data.coffee = {"beans": 12, "milk": 6}
	b._tell(_p("coffee"))
	cafe.tell(at.sign)
	return rec


func _spark() -> void:
	for key: String in ["jar", "jar2"]:
		if at.has(key):
			_p(key).data.sparks = 3000.0


## The next one who comes just for a coffee, when they're that far.
func _coffee_guest(phase := "thirsty", seconds := 70.0) -> Dictionary:
	var rec: Dictionary = cafe.places[at.sign]
	rec["bar_wait"] = 0.0
	var out := [{}]
	await until(func() -> bool:
		_spark()
		for v: Dictionary in cafe.visits.values():
			if v.has("bar") and not v.has("cup") and not v.phase in ["going", "out"]:
				rec["bar_wait"] = 9999.0
				if v.phase == "waiting" and phase == "thirsty":      # this one wanted a waffle too
					v.dish = ""
					cafe.guests._go(v, "thirsty")
				if v.phase == phase:
					out[0] = v
					return true
		return false, seconds)
	return out[0]


func _at_guest(v: Dictionary, item := "") -> void:
	var head := cafe.guests.head_of(v)
	me().teleport(Vector3(head.x, 1.35, head.z) + Vector3(-1.9, 0, 0.1))
	_paws(item)
	face(head)
	await wait(0.3)
	face(cafe.guests.head_of(v))
	await wait(0.1)


func _works(home: int, tool: String, xp := 30) -> void:
	_hire(home, tool)
	cafe.places[at.sign].staff[home].xp = {CafeStaff.JOBS[tool]: xp}


func _on_duty(job: String, seconds := 60.0) -> Dictionary:
	await until(func() -> bool: return not cafe.staff._duty(at.sign, job).is_empty(), seconds)
	return cafe.staff._duty(at.sign, job)[0] if not cafe.staff._duty(at.sign, job).is_empty() else {}


# ------------------------------------------------------------------ the parts

func _piece() -> void:
	var info: Dictionary = Pieces.LIST[ElectricData.BAR]
	check(Ideas.for_piece(ElectricData.BAR) == ElectricData.IDEA and Ideas.for_recipe(ElectricData.FOAM_JUG) == ElectricData.IDEA, "bar and jug belong to Electric kitchen, no new idea")
	check(info.cost.keys().all(func(id: String) -> bool: return Items.LIST.has(id)) and Pieces.sample(ElectricData.BAR).get_aabb().size.x > 2.4, "the bar has a price and a shape")
	check(Items.RECIPES[-1].gives == ElectricData.FOAM_JUG and Items.mesh_of(ElectricData.FOAM_JUG).get_aabb().size.length() > 0.5, "the jug is made at the workbench, its recipe comes after all others")
	check(CafeStaff.JOBS[ElectricData.FOAM_JUG] == Barista.JOB and CafeWords.JOB_NAMES.has(Barista.JOB) and CafeHands.ASKS.has(Barista.JOB) and CafeWords.YES.has(Barista.JOB) and CafeWords.TALENT.has(Barista.JOB), "and it's a job like the others")
	check(not Cabin.allowed(ElectricData.BAR).is_empty(), "not on a boat, where the machines can't go either")
	print("NOTE  bar: %d triangles, pass: %d, jug: %d" % [Pieces.sample(ElectricData.BAR).get_faces().size() / 3, Pieces.sample("cafe_pass").get_faces().size() / 3, Items.mesh_of(ElectricData.FOAM_JUG).get_faces().size() / 3])
	for art: String in Barista.pictures():
		check(Drinks.clean_art(art) == art and Drinks.is_cup("cup_milk_3_" + art), "a picture of theirs is a picture: %s" % art)
	Ideas.bought.clear()
	await _kitchen()
	check(b.why_not(ElectricData.BAR, Vector3i.ZERO, 0, O + Vector3(1, 0, 3)).contains("Electric kitchen"), "without the idea there's no bar")
	Ideas.grant(ElectricData.IDEA)
	for row: Array in [["coffee", ""], ["iron", ""]]:
		b._remove.rpc(at[row[0]])
	await wait(0.2)
	Save.give(Pieces.cost_of(ElectricData.BAR, 0))
	Save.give(Pieces.cost_of("coffee_machine", 0))
	me().teleport(O + Vector3(1.0, 0.1, 4.9))
	var why := b.build(ElectricData.BAR, Vector3i.ZERO, 0, O + Vector3(1.0, 0, 3.0), PI)
	await wait(0.3)
	var bar: Base.Piece = null
	for p: Base.Piece in b.pieces.values():
		if p.kind == ElectricData.BAR:
			bar = p
	check(why.is_empty() and bar != null, "whoever has bought the idea before builds it (%s)" % why)
	if bar == null:
		return
	# The hammer turns the machine to whoever works behind the bar.
	var builder := me().hands.builder
	builder.kind = "coffee_machine"
	builder._turns = 0
	builder._pos = bar.pos + Vector3(0.6, CoffeeBar.TOP, 0.2)
	check(CoffeeBar.lay(builder, bar) and builder.why.is_empty(), "a machine finds its place on the bar (%s)" % builder.why)
	check(absf(CoffeeBar.local(bar, builder._pos).z - CoffeeBar.BACK) < 0.01 and absf(angle_difference(builder._yaw, bar.yaw + PI)) < 0.01, "at the back, its front to whoever makes the coffee")
	var spot := builder._pos
	var yaw := builder._yaw
	builder.kind = ""
	check(b.why_not("coffee_machine", Vector3i.ZERO, 0, bar.pos + Vector3(0, CoffeeBar.TOP, 0.25).rotated(Vector3.UP, bar.yaw), yaw).contains("table"), "not where the cups stand")
	check(b.why_not("coffee_machine", Vector3i.ZERO, 0, bar.pos + Vector3(1.1, CoffeeBar.TOP, CoffeeBar.BACK).rotated(Vector3.UP, bar.yaw), yaw).contains("table"), "and not in the pile of cups")
	why = b.build("coffee_machine", Vector3i.ZERO, 0, spot, yaw)
	await wait(0.3)
	var machine: Base.Piece = null
	for p: Base.Piece in b.pieces.values():
		if p.kind == "coffee_machine":
			machine = p
	check(why.is_empty() and machine != null and CoffeeBar.under(b, machine) == bar, "built on it (%s)" % why)
	check(b.why_keep(bar.id).contains("coffee machine"), "the bar stays while the machine stands on it (%s)" % b.why_keep(bar.id))
	if machine != null:
		at.coffee = machine.id
		# It works there like anywhere.
		_paws(ElectricData.BEANS)
		me().teleport(spot * Vector3(1, 0, 1) + Vector3(0, 1.35, 0) + Vector3(0, 0, -1.3).rotated(Vector3.UP, bar.yaw))
		face(machine.node.to_global(ElectricData.LANES.coffee_machine.cup))
		await wait(0.3)
		await tap("reel")
		await wait(0.3)
		check(int(Electric.coffee(machine).get("beans", 0)) == 1, "beans go in from behind the bar (%s)" % _prompt())
		b._remove.rpc(machine.id)
		await wait(0.2)
	me().teleport(O + Vector3(1.0, 0.1, 4.9))
	b.take_down(bar.id)
	await wait(0.4)
	check(Save.count("plank") == 10 and Save.count("copper") >= 3, "taken down everything comes back")


func _stools() -> void:
	await _open()
	var s := cafe.site(at.sign)
	check(s.places.size() == 9 and s.stools.size() == 3 and s.bars.size() == 1, "nine places at tables, three at the bar (%d, %d)" % [s.places.size(), s.stools.size()])
	check(s.stools.all(func(row: Dictionary) -> bool: return s.place(row.key) == row and cafe.guests._reachable(row, s)), "every stool can be reached")
	check(s.stools.all(func(row: Dictionary) -> bool: return CoffeeBar.local(_p("bar"), row.plate).z > 0.1 and row.plate.distance_to(_p("coffee").pos) > 0.3), "and a cup has room before it")
	check(CoffeeBar.machine(cafe, s) == _p("coffee"), "the machine on it counts")
	var ways := cafe.ways.of(s, b.pieces[s.places[0].seat], s.layout)
	print("NOTE  places for boats: %s" % [ways.map(func(w: Dictionary) -> String: return "%s %s" % [w.kind, w.dock])])
	check(cafe.guests._free_places(at.sign, s).size() == 9 and CoffeeBar.empty_stools(cafe, at.sign, s).size() == 3, "who comes to eat sits at a table")
	check(CoffeeBar.says(cafe, _p("bar")).begins_with("Coffee bar with 3 stools"), CoffeeBar.says(cafe, _p("bar")).replace("\n", " / "))
	_p("coffee").data.coffee = {}
	check(CoffeeBar.says(cafe, _p("bar")).contains("coffee beans"), "no beans: it says so")
	_drain()
	await wait(2.0)
	check(CoffeeBar.says(cafe, _p("bar")).contains("sparks"), "no sparks: %s" % CoffeeBar.says(cafe, _p("bar")).replace("\n", " / "))
	b._remove.rpc(at.coffee)
	await wait(0.3)
	check(CoffeeBar.says(cafe, _p("bar")).contains("Put a coffee machine on it"), "no machine: it says so")
	for i in 3:
		b._remove.rpc(at["stool%d" % i])
	b._add.rpc(90001, "stool", Vector3i.ZERO, 0, _on_bar(0.0, -0.80), 0.0, {}, false)
	b._add.rpc(90002, "coffee_machine", Vector3i.ZERO, 0, _on_bar(0.0, CoffeeBar.BACK, CoffeeBar.TOP), PI * 0.5, {}, false)
	await wait(0.4)
	check(cafe.site(at.sign).stools.is_empty() and CoffeeBar.says(cafe, _p("bar")).contains("stools along the front"), "a stool behind it is for nobody")
	me().teleport(_on_bar(0.6, 2.0, 0.05))
	face(_on_bar(0.9, 0.3, 0.5))
	_paws()
	await wait(0.3)
	check(_prompt().contains("Put stools along the front"), "looking at it says the same (%s)" % _prompt())


func _coffee_only() -> void:
	var rec := await _open()
	check(CoffeeBar.hours(world), "it's morning")
	var v := await _coffee_guest()
	check(not v.is_empty() and v.has("drink") and String(v.dish).is_empty(), "somebody comes just for a coffee (%s)" % v.get("drink", "nobody"))
	if v.is_empty():
		return
	var s := cafe.site(at.sign)
	check(s.stools.any(func(row: Dictionary) -> bool: return row.key == v.key) and cafe.guests._here(at.sign) == 0 and cafe.guests._free_places(at.sign, s).size() == 9, "they sit at the bar, and every table is still free")
	v.drink = "milk"
	cafe.guests.publish(v)
	await _at_guest(v)
	check(_prompt().contains("would like a coconut coffee"), "it says what they'd like (%s)" % _prompt())
	var art := Barista.pictures()[0]
	var item := "cup_milk_3_" + art
	await _at_guest(v, item)
	check(_prompt().begins_with("LMB  Give"), "with a cup in the paws (%s)" % _prompt())
	var had := Save.cafe_served
	await tap("reel")
	await wait(0.4)
	check(v.phase == "sipping" and v.get("cup", "") == item and Save.count(item) == 0 and int(v.bill.pay) == 14 and Save.cafe_served == had + 1, "they have it, $%d" % v.get("bill", {}).get("pay", 0))
	check(CoffeeBar.coins(_p("bar")) == 1, "a coin in the glass")
	check(await until(func() -> bool: return v.phase == "enjoying", 45.0) and int(v.hearts) >= 4, "they sip, look around and like it (%d hearts)" % v.hearts)
	check(await until(func() -> bool: return v.phase in ["going", "out"], 15.0) and int(rec.today.guests) == 1, "and off they go")
	check(await until(func() -> bool: return cafe.left.values().any(func(row: Dictionary) -> bool: return row.key == v.key and int(row.pay) == 14 and int(row.tip) >= 2), 5.0), "coins beside the empty cup, with a tip")
	for id: int in cafe.left.keys():
		cafe.settle(id)
	check(int(rec.share.get(Cafe.my_key(), 0)) >= 16, "all of it is for whoever made it: $%d" % rec.share.get(Cafe.my_key(), 0))
	# Nobody makes one.
	v = await _coffee_guest()
	check(not v.is_empty(), "one more comes")
	if not v.is_empty():
		v.wait = CoffeeBar.PATIENT[0]
		check(await until(func() -> bool: return int(v.mood) == 1, 3.0), "without a coffee they yawn")
		v.wait = CoffeeBar.PATIENT[1]
		check(await until(func() -> bool: return v.phase in ["going", "out"], 5.0) and int(rec.today.guests) == 1, "and come another day, nobody's cross")
	# At noon nobody does, in the evening they do again.
	Clock.now = Clock.DAY * 7.41
	rec["bar_wait"] = 0.0
	await wait(4.0)
	check(not CoffeeBar.hours(world) and rec.bar_wait == 0.0, "nobody at noon")
	Clock.now = Clock.DAY * 7.52
	check(not (await _coffee_guest("rowing", 20.0)).is_empty(), "in the evening they do")
	for id: int in cafe.visits.keys():
		cafe.guests._drop(cafe.visits[id])
	_drain()
	await wait(3.0)
	rec["bar_wait"] = 0.0
	await wait(5.0)
	check(cafe.visits.is_empty(), "nobody comes for a cold machine")
	_spark()
	rec.open = false
	rec["bar_wait"] = 0.0
	await wait(2.0)
	check(cafe.visits.is_empty(), "or to a closed place")


func _waffle_too() -> void:
	await _open()
	var v := await _coffee_guest()
	if v.is_empty():
		check(false, "nobody came")
		return
	v.dish = "waffle"
	v.wait = 0.0
	cafe.guests._go(v, "waiting")
	ElectricCafe.serve(cafe, v, "cup_coffee_3", true, Cafe.my_key())
	check(v.phase == "waiting" and int(v.drink_due) == 10, "the coffee comes first, the waffle is still to come")
	cafe.guests.serve(v, CafeMenu.sample("waffle", 3), Cafe.my_key(), Cafe.my_key(), "")
	check(v.phase == "eating" and int(v.bill.pay) == CafeMenu.price("waffle", 1, 3, 5) + 10, "both on one bill, $%d" % v.bill.pay)
	check(await until(func() -> bool: return v.phase == "going", 40.0), "and then they go")
	v = await _coffee_guest()
	check(not v.is_empty(), "one more comes")
	if v.is_empty():
		return
	v.dish = "waffle"
	v.wait = 0.0
	cafe.guests._go(v, "waiting")
	ElectricCafe.serve(cafe, v, "cup_coffee_2", false, "staff:4")
	v.wait = CoffeeBar.JUST_COFFEE
	check(await until(func() -> bool: return v.phase == "sipping", 3.0) and int(v.bill.pay) == 9, "no waffle in a minute: just the coffee")
	check(await until(func() -> bool: return v.phase == "going", 50.0), "and they go as happy as anybody")


func _hired() -> void:
	await _open()
	var home := _move_in(0)
	var who: String = world.neighbours.homes[home].who
	var reply := {}
	var machine := _p("coffee")
	b._remove.rpc(at.coffee)
	await wait(0.3)
	check(cafe.staff.hire(1, at.sign, home, ElectricData.FOAM_JUG, reply) == Barista.NO_MACHINE, "without a machine: %s" % Barista.NO_MACHINE)
	b._add.rpc(machine.id, "coffee_machine", Vector3i.ZERO, 0, machine.pos, machine.yaw, {"coffee": {"beans": 6}}, false)
	await wait(0.3)
	var actor: NeighbourActor = world.neighbours.actors.get(home)
	_paws(ElectricData.FOAM_JUG)
	await until(func() -> bool: return actor != null and NeighbourPose.finished(world.neighbours.homes[home].plan), 5.0)
	me().teleport(actor.position + Vector3(1.4, 0.1, 0.0))
	face(actor.position + Vector3.UP * 0.75)
	await wait(0.3)
	face(actor.position + Vector3.UP * 0.75)
	await wait(0.1)
	check(_prompt().contains("to make coffee here"), "the jug asks it (%s)" % _prompt())
	await tap("reel")
	await wait(0.4)
	var row: Dictionary = cafe.places[at.sign].staff.get(home, {})
	check(row.get("job", "") == Barista.JOB and Save.count(ElectricData.FOAM_JUG) == 0, "%s takes it" % CafePeople.name_of(who))
	check(CafeStaff.wage({"who": "fig", "job": Barista.JOB, "xp": {}}) == 12 and CafeStaff.wage({"who": "fig", "job": Barista.JOB, "xp": {Barista.JOB: 80}}) == 24, "$12 to $24 a day, like everybody")
	check(Barista.TALENTS.all(func(id: String) -> bool: return CafeStaff.level({"who": id, "job": Barista.JOB, "xp": {}}) == 1) and CafeStaff.level({"who": "fig", "job": Barista.JOB, "xp": {}}) == 0, "Sol and Nell have a talent for it")
	_paws()
	cafe.staff.let_go(1, home)
	await wait(0.3)
	check(Save.count(ElectricData.FOAM_JUG) == 1, "let go, and the jug comes back")


func _barista() -> void:
	var rec := await _open()
	_works(_move_in(0), ElectricData.FOAM_JUG, 80)
	_works(_move_in(1), CafeData.TRAY)
	_p("coffee").data.coffee = {"beans": 0, "milk": 0}
	_p("icebox").data.items = {"coffee_beans": 20, "coconut": 4}
	b._tell(_p("icebox"))
	me().teleport(Vector3(2.2, 1.35, -36.5))
	rec.wait = 1.0
	rec["bar_wait"] = 0.0
	var seen := {"steps": {}, "acts": {}, "bar": {}, "tables": {}, "server": false, "behind": 0, "front": 0, "carried": false}
	await until(func() -> bool:
		_spark()
		rec.wait = minf(rec.wait, 6.0)
		rec["bar_wait"] = minf(rec.bar_wait, 24.0)
		for c: Dictionary in cafe.staff._duty(at.sign, Barista.JOB):
			seen.steps[c.step] = true
			seen.acts[c.act] = true
			seen.carried = seen.carried or ElectricData.BEANS in c.carry
			if c.step in ["brew_grind", "brew_pour", "brew_foam", "brew_draw"]:
				seen["behind" if CoffeeBar.local(_p("bar"), cafe.staff._at(c)).z < -0.5 else "front"] += 1
		for c: Dictionary in cafe.staff._duty(at.sign, "serve"):
			seen.server = seen.server or String(c.step).begins_with("cup_")
		for v: Dictionary in cafe.visits.values():
			if v.has("cup"):
				seen["bar" if v.has("bar") else "tables"][v.id] = v.cup
			if v.phase == "waiting" and v.wait > 14.0:
				cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
		return seen.bar.size() >= 3 and seen.tables.size() >= 2 and seen.steps.has("to_table") and seen.steps.has("brew_foam"), 300.0)
	print("NOTE barista %s" % seen)
	check(seen.carried and int(_p("icebox").data.items.get("coffee_beans", 0)) <= 8 and int(_p("icebox").data.items.get("coconut", 0)) < 4, "beans and a coconut come out of the icebox, in their paws")
	check(["brew_fetch", "brew_fill", "brew_go", "brew_grind", "brew_pour", "brew_foam", "brew_draw", "brew_bring"].all(func(step: String) -> bool: return seen.steps.has(step)), "they fetch, grind, pour, foam, draw and bring it")
	check(seen.behind > 0 and seen.front == 0, "always from behind the bar")
	check(seen.bar.size() >= 3 and seen.tables.size() >= 2, "for people at the bar and at the tables (%d, %d)" % [seen.bar.size(), seen.tables.size()])
	check((seen.bar.values() + seen.tables.values()).all(func(c: String) -> bool: return Items.LIST[c].stars == 3 and (c.begins_with("cup_iced") or not Drinks.art_of(c).is_empty())), "three stars and a picture from somebody who's good at it")
	check(not seen.server, "whoever serves makes no coffee any more")
	check(seen.steps.has("to_table"), "and between two cups they wipe the bar")
	# They don't stop in the middle: the day ends and the machine is free.
	rec.open = false
	cafe.staff.off_duty(at.sign)
	check(await until(func() -> bool: return Electric.cup(_p("coffee")).is_empty(), 45.0), "a cup they left is put away")


func _learns() -> void:
	check(Barista.picture(0, 2).is_empty() and Barista.picture(1, 1).is_empty() and not Barista.picture(1, 2).is_empty() and range(20).all(func(i: int) -> bool: return not Barista.picture(2, i).is_empty()), "no picture at first, then now and then, then always")
	for xp: int in [0, 9]:
		var rec := await _open()
		_works(_move_in(0), ElectricData.FOAM_JUG, xp)
		var who: String = cafe.places[at.sign].staff.values()[0].who
		if who in Barista.TALENTS and xp == 0:
			cafe.places[at.sign].staff.values()[0].who = "fig"
		var v := await _coffee_guest()
		if not v.is_empty():
			v.drink = "coffee"
		check(await until(func() -> bool: return v.has("cup"), 60.0), "a cup after %d others" % xp)
		if v.has("cup"):
			check(Items.LIST[v.cup].stars == (2 if xp == 0 else 3), "%d stars" % Items.LIST[v.cup].stars)
			var row: Dictionary = rec.staff.values()[0]
			check(int(row.xp[Barista.JOB]) == xp + 1, "and they got a bit better")
			check(String(v.server).begins_with("staff") and v.bill.by == "", "the coins are for whoever the place belongs to")


func _why() -> void:
	var rec := await _open()
	var heard: Array[String] = []
	var listen := func(_visit: int, words: String) -> void: heard.append(words)
	cafe.spoke.connect(listen)
	_works(_move_in(0), ElectricData.FOAM_JUG)
	_p("coffee").data.coffee = {}
	await _on_duty(Barista.JOB)
	check(await until(func() -> bool: return Barista.NO_BEANS in heard, 30.0), "without beans: %s" % Barista.NO_BEANS)
	_p("coffee").data.coffee = {"beans": 9, "milk": 3}
	_drain()
	for c: Dictionary in cafe.staff.crew.values():
		c.erase("moaned")
	check(await until(func() -> bool: return Barista.NO_SPARKS in heard, 20.0), "without sparks: %s" % Barista.NO_SPARKS)
	check(heard.count(Barista.NO_SPARKS) == 1, "once, not all day")
	# Sparks that go while they grind: the bean goes back.
	_spark()
	await wait(3.0)
	var v := await _coffee_guest()
	var beans := int(Electric.coffee(_p("coffee")).beans)
	if await until(func() -> bool: return Electric.cup(_p("coffee")).has("by"), 30.0) and not v.is_empty():
		_drain()
		await until(func() -> bool: return Electric.cup(_p("coffee")).is_empty(), 40.0)
		var left := int(Electric.coffee(_p("coffee")).get("beans", 0))
		check(Electric.cup(_p("coffee")).is_empty() and left >= beans - 1 and left <= beans, "sparks gone in the middle: nothing gets stuck (%d of %d beans)" % [left, beans])
	_spark()
	await until(func() -> bool: return v.has("cup"), 60.0)
	check(v.has("cup"), "and the coffee comes when they're back")
	# A cup of ours stands in the machine.
	_p("coffee").data.coffee["cup"] = {"kind": "coffee", "fill": 0.3, "from": 0.0, "at": Clock.now}
	for c: Dictionary in cafe.staff.crew.values():
		c.erase("moaned")
	check(await until(func() -> bool: return Barista.IN_THE_WAY in heard, 50.0) and not Electric.cup(_p("coffee")).is_empty(), "our cup stays where it is: %s" % Barista.IN_THE_WAY)
	cafe.spoke.disconnect(listen)
	rec.open = false


## Beans in a storage chest a walk away.
func _stored() -> void:
	var rows := _rows(true)
	rows.append([7001, "floor", Vector3i(2, 0, -11), 0, Vector3.ZERO, 0.0, {}])
	rows.append([7002, "floor", Vector3i(2, 0, -10), 0, Vector3.ZERO, 0.0, {}])
	rows.append([7003, "chest", Vector3i.ZERO, 0, Vector3(6.9, 1.3, -29.2), 0.0, {"items": {"coffee_beans": 30, "coconut": 5}, "kitchen": true}])
	await _open(true, ["crab_cakes"], rows)
	var s := cafe.site(at.sign)
	check(ElectricCafe.short(s, {}) == {"coffee_beans": 12, "coconut": 2} and ElectricCafe.short(s, {"coffee_beans": 8, "coconut": 1}).is_empty(), "the kitchen likes to have beans and a coconut in the house")
	_works(_move_in(0), ElectricData.FOAM_JUG)
	_p("coffee").data.coffee = {}
	check(await until(func() -> bool: return int(_p("icebox").data.items.get("coffee_beans", 0)) + int(Electric.coffee(_p("coffee")).get("beans", 0)) >= 10, 150.0), "they fetch them from the chest the kitchen takes from (%s)" % [_p("icebox").data.items])


func _kept() -> void:
	var rec := await _open()
	_works(_move_in(0), ElectricData.FOAM_JUG)
	_p("bar").data.jar = {"n": 6, "day": Clock.day()}
	var v := await _coffee_guest()
	await until(func() -> bool: return Electric.cup(_p("coffee")).has("grind_at"), 30.0)
	var saved: Dictionary = bytes_to_var(var_to_bytes({"base": b.save_state(), "cafe": cafe.save_state()}))
	var moved: Dictionary = Electric.cup(_p("coffee")).duplicate()
	Electric.shift(_p("coffee").data, 50.0)
	check(is_equal_approx(float(Electric.cup(_p("coffee")).grind_at), float(moved.grind_at) + 50.0), "a new length of the day moves the grinding along")
	cafe.reset()
	b.load_state(saved.base)
	await wait(0.1)
	cafe.load_state(saved.cafe)
	await wait(0.5)
	rec = cafe.places[at.sign]
	check(rec.staff.values()[0].job == Barista.JOB and rec.staff.values()[0].tool == ElectricData.FOAM_JUG and CoffeeBar.coins(_p("bar")) == 6, "who makes the coffee and the glass are still there after loading")
	check(cafe.site(at.sign).stools.size() == 3 and cafe.visits.is_empty() and not v.is_empty(), "the stools too, guests come again")
	Clock.now += Clock.DAY
	check(CoffeeBar.coins(_p("bar")) == 0, "the glass is empty the next day")
	# A save from before any of this, and a broken one.
	for id: int in saved.cafe.places:
		saved.cafe.places[id].erase("bar_wait")
	for row: Array in saved.base:
		if row[1] == ElectricData.BAR:
			row[6] = {"jar": {}}
	cafe.reset()
	b.load_state(saved.base)
	cafe.load_state(saved.cafe)
	await wait(1.0)
	check(cafe.places.has(at.sign) and CoffeeBar.coins(_p("bar")) == 0, "a save without any of it loads")


## The same in rooms under the sea.
func _below_place() -> void:
	var f := Fixture.new()
	at = f.reef()
	var y := Pieces.level_y(-3)
	for z in range(-21, -18):
		f.put("pod", Vector3i(9, -3, z))
		f.put("pod", Vector3i(10, -3, z))
	var mid := Vector3(28.6, y, -60.0)
	at.bar = f.prop(ElectricData.BAR, mid, -PI * 0.5)
	for i in 3:
		at["stool%d" % i] = f.prop("stool", mid + Vector3(-0.80, 0, 0.85 * (i - 1)))
	at.coffee = f.prop("coffee_machine", mid + Vector3(-CoffeeBar.BACK, CoffeeBar.TOP, 0), PI * 0.5)
	at.jar = f.prop("granny_jar", Vector3(29.6, y, -63.6), 0.0, {"sparks": 3000.0})
	at.homes = [f.pod(Vector3i(4, -3, -20))]
	await _open(true, ["crab_cakes"], f.rows)
	me().teleport(Vector3(20.6, y + 0.05, -59.0))
	await wait(0.5)


## Somebody whose room joins on, already up and about.
func _lives_below() -> void:
	var home := _move_in(0)
	world.neighbours.homes[home].plan = NeighbourPose.still(Vector3(18.0, Pieces.level_y(-3), -60.2), NeighbourPose.WAIT)
	world.neighbours.publish(home)
	_works(home, ElectricData.FOAM_JUG, 80)


func _below() -> void:
	await _below_place()
	var s := cafe.site(at.sign)
	check(s.under and s.stools.size() == 3 and CoffeeBar.machine(cafe, s) != null, "a bar in glass rooms (%d stools, %s)" % [s.stools.size(), CoffeeBar.says(cafe, _p("bar")).replace("\n", " / ")])
	_lives_below()
	var v := await _coffee_guest("thirsty", 120.0)
	check(not v.is_empty(), "they swim down for a coffee")
	check(await until(func() -> bool:
		_spark()
		return v.has("cup"), 90.0), "and get one from somebody who lives down there (%s)" % v.get("cup", "none"))
	check(await until(func() -> bool: return v.get("phase", "") in ["going", "out"], 60.0), "and swim home")


# ------------------------------------------------------------------ measuring

## Whole days of a five shell place, for the tables in the docs: the same kitchen with the machine on a
## table, then with a bar. One cook and one to serve, then a barista too. "paws" is you at the tables and the bar.
func _days() -> void:
	Engine.physics_ticks_per_second = 20             # the restaurant thinks four times a second, a day goes by sooner
	var seeds: Array = Array(OS.get_environment("SEEDS").split(",", false)).map(func(n: String) -> int: return n.to_int()) if OS.has_environment("SEEDS") else [5, 6, 7]
	for plan: Array in [["crew, machine on a table", false, false, false], ["crew and barista, on a table", false, true, false], ["crew and a bar", true, false, false], ["crew, barista and bar", true, true, false],
			["away, machine on a table", false, false, false], ["away, barista and bar", true, true, false], ["paws, machine on a table", false, false, true], ["paws and a bar", true, false, true]]:
		if not OS.get_environment("ECON").is_empty() and not plan[0] in OS.get_environment("ECON").split(";"):
			continue
		var all := {"n": 0.0, "money": 0.0, "wages": 0.0, "guests": 0.0, "bar": 0.0, "cups": 0.0, "drinks": 0.0, "coins": 0.0}
		for n: int in seeds:
			seed(n)
			var rec := await _open(plan[1], ["crab_cakes", "garden_soup", "tide_skewers"] + (["waffle"] if OS.has_environment("WAFFLES") else []))
			cafe.guests._rng.seed = n
			rec.wait = 0.5
			rec["bar_wait"] = 8.0
			if not plan[3]:
				_works(_move_in(0), Cookbook.PREP_PAN)
				_works(_move_in(1), CafeData.TRAY)
				if plan[2]:
					_works(_move_in(2), ElectricData.FOAM_JUG)
			_p("icebox").data.items = {"crab": 90, "egg": 90, "pea": 90, "carrot": 90, "shrimp": 90, "tomato": 90, "flour": 40, "coffee_beans": 60, "coconut": 20}
			var isle: IsleSite = world.isles.sites.values()[0]
			me().teleport(isle.home + Vector3(3, 1.0, 3) if plan[0].begins_with("away") else Vector3(0, 1.35, -30))
			var sum := {"bar": {}, "cups": {}, "coins": {}, "drinks": 0}
			await until(func() -> bool:
				_spark()
				for v: Dictionary in cafe.visits.values():
					if v.has("cup"):
						if not sum.cups.has(v.id) and not v.has("bar"):
							sum.drinks += Drinks.price(v.cup)
						sum.cups[v.id] = true
						if v.has("bar"):
							sum.bar[v.id] = true
					if not plan[3]:
						continue
					if v.phase == "waiting" and v.wait > 14.0:
						cafe.guests.serve(v, CafeMenu.sample(v.dish, 3), Cafe.my_key(), Cafe.my_key(), "")
					elif ElectricCafe.wants(v) and (v.phase == "eating" and v.t > 3.0 or v.phase == "thirsty" and v.wait > 14.0):
						ElectricCafe.serve(cafe, v, Drinks.plain(v.drink, 3, Barista.pictures()[0] if v.has("bar") and v.drink != "iced" else ""), true, Cafe.my_key())
				for row: Dictionary in cafe.left.values():
					if int(String(row.key).get_slice(":", 0)) == int(at.get("bar", 0)):
						sum.coins[row.id] = int(row.pay) + int(row.tip)
				if plan[3]:
					for id: int in cafe.left.keys():
						if cafe.left[id].t > 6.0:
							cafe.settle(id)
				return Clock.now > Clock.DAY * 7.83, 1200.0)
			var t: Dictionary = rec.last if not rec.last.is_empty() and int(rec.today.guests) == 0 else rec.today
			var money := int(t["in"]) + int(t.tips)
			print("NOTE  DAY %s, seed %d: %d guests, %d of them at the bar, %d cups, $%d, $%d wages, $%d at the bar, drinks at tables $%d" % [plan[0], n, t.guests, sum.bar.size(), sum.cups.size(), money, t.wages, sum.coins.values().reduce(func(a: int, c: int) -> int: return a + c, 0), sum.drinks])
			all.drinks += sum.drinks
			all.coins += sum.coins.values().reduce(func(a: int, c: int) -> int: return a + c, 0)
			all.n += 1
			all.money += money
			all.wages += int(t.wages)
			all.guests += int(t.guests)
			all.bar += sum.bar.size()
			all.cups += sum.cups.size()
		print("NOTE  ECON %s: %.1f guests, %.1f at the bar, %.1f cups, $%.0f a day, $%.0f after wages, $%.1f a minute, $%.0f at the bar, drinks at tables $%.0f" % [plan[0], all.guests / all.n, all.bar / all.n, all.cups / all.n, all.money / all.n, (all.money - all.wages) / all.n, (all.money - all.wages) / all.n / 14.0, all.coins / all.n, all.drinks / all.n])


# ------------------------------------------------------------------ together

func _host() -> void:
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	check(Net.host({"port": coop_port(24570), "keep_packs": "server"}).is_empty(), "host opened")
	Controls.set_menu_open(false)
	await wait(0.4)
	var rec := await _open()
	_works(_move_in(0), ElectricData.FOAM_JUG, 80)
	_write("ready", JSON.stringify({"sign": at.sign, "bar": at.bar, "coffee": at.coffee, "jar": at.jar, "icebox": at.icebox}))
	check(await until(func() -> bool: return multiplayer.get_peers().size() == 1, 60.0), "a friend comes")
	show_home()
	await _read("here", 60.0)
	await _on_duty(Barista.JOB)
	var v := await _coffee_guest()
	check(not v.is_empty(), "somebody comes for a coffee")
	check(await until(func() -> bool: return v.has("cup"), 60.0), "and gets it from the barista")
	await _read("seen", 60.0)
	# The next one is for the friend.
	cafe.staff.off_duty(at.sign)
	rec.staff.clear()
	cafe.tell(at.sign)
	v = await _coffee_guest()
	if not v.is_empty():
		v.drink = "coffee"
		cafe.guests.publish(v)
	_write("yours", str(v.get("id", 0)))
	check(await until(func() -> bool: return v.has("cup"), 60.0), "the friend gives them one")
	var friend: String = Cafe.key_of(multiplayer.get_peers()[0]) if not multiplayer.get_peers().is_empty() else "?"
	check(v.get("bill", {}).get("by", "") == friend and v.bill.server == friend, "the coins and the tip are theirs")
	for id: int in cafe.left.keys():             # the one before was the barista's
		cafe.settle(id)
	rec.share = {}
	check(await until(func() -> bool: return v.phase in ["going", "out"], 60.0), "they go")
	for id: int in cafe.left.keys():
		cafe.settle(id)
	check(int(rec.share.get(friend, 0)) >= 10 and int(rec.share.get(Cafe.my_key(), 0)) == 0, "$%d in the till for the friend" % rec.share.get(friend, 0))
	await _read("bad", 60.0)
	check(int(rec.share.get(friend, 0)) < 30 and CoffeeBar.coins(_p("bar")) <= 3, "nothing came of what a cheater sends")
	_write("end")
	await until(func() -> bool: return multiplayer.get_peers().is_empty(), 30.0)


func _guest() -> void:
	at = JSON.parse_string(await _read("ready", 60.0))
	for key: String in at:
		at[key] = int(at[key])
	Net.join("127.0.0.1:%d" % coop_port(24570))
	check(await until(func() -> bool: return Net.active and me() != null and b.pieces.has(at.bar) and b.kitchen._next > 0 and cafe.places.has(at.sign), 60.0), "in their restaurant")
	Controls.set_menu_open(false)
	await wait(1.0)
	me().teleport(Vector3(14.0, 1.35, -40.0))
	check(cafe.site(at.sign).stools.size() == 3 and CoffeeBar.says(cafe, _p("bar")).begins_with("Coffee bar with 3"), "the bar says the same here (%s)" % CoffeeBar.says(cafe, _p("bar")).replace("\n", " / "))
	_write("here")
	var seen := {"acts": {}, "lengths": {}, "phases": {}, "art": "", "foam": false}
	await until(func() -> bool:
		for c: Dictionary in cafe.staff.crew.values():
			if c.job == Barista.JOB:
				seen.acts[c.act] = true
		var cup := Electric.cup(_p("coffee"))
		if cup.has("art"):
			seen.art = cup.art
			seen.lengths[DrinkLooks.shown(cup).length()] = true
		seen.foam = seen.foam or cup.has("foam_at")
		for v: Dictionary in cafe.visits.values():
			seen.phases[v.phase] = true
			if v.has("cup"):
				return true
		return false, 120.0)
	print("NOTE guest saw %s" % seen)
	check(["grind", "pour", "carry"].all(func(act: String) -> bool: return seen.acts.has(act)) and seen.phases.has("thirsty"), "I see them grind, pour and carry it")
	check(seen.art.is_empty() or seen.lengths.size() >= 3, "and the picture grows while they draw (%d looks)" % seen.lengths.size())
	_write("seen")
	var id := (await _read("yours", 120.0)).to_int()
	await until(func() -> bool: return cafe.visits.get(id, {}).get("phase", "") == "thirsty", 20.0)
	var v: Dictionary = cafe.visits.get(id, {})
	check(not v.is_empty() and ElectricCafe.wants(v), "one more would like a coffee")
	# A cup nobody gave me, for somebody who didn't ask, and from nowhere.
	Save.give({"cup_coffee_3": 1})
	await wait(0.5)
	if not v.is_empty():
		await _at_guest(v, "cup_coffee_3")
		check(_prompt().begins_with("LMB  Give"), "I hold it out (%s)" % _prompt())
		await tap("reel")
	check(await until(func() -> bool: return cafe.visits.get(id, {}).get("phase", "") == "sipping", 6.0) and Save.count("cup_coffee_3") == 0, "they drink it")
	for row: Array in [["cup_coffee_3", id], ["cup_coffee_9", id], ["cup_milk_3_zz", id], ["cup_coffee_3", -5]]:
		b.kitchen._exchange.rpc_id(1, at.sign, "serve", "guest", row[0], row[1], b.kitchen._next, "f".repeat(24), {})
		await wait(0.3)
	_write("bad")
	await _read("end", 60.0)
