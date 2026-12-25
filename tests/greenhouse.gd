extends Bot
## tools/test.sh greenhouse: the idea, building it, the door, warm beds, cocoa under
## glass and in the cold, winter tomatoes, no rain inside, taking it down, saving, refusals,
## then a host and a guest.

const PORT := 24961
const GH := Vector3(0.0, 1.3, -50.0)              # on the pier, door toward the land
const OUT := Vector3(0.0, 1.3, -55.5)             # a planter in the open on the same pier

var b: Base
var sync := ""


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	b = world.base
	match role:
		"host":
			await _host()
		"guest":
			await _guest()
		_:
			await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


static func row(id: int, kind: String, at: Vector3, data := {}, yaw := 0.0) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Save.food = 40
	Save.drink = 60
	Controls.set_menu_open(false)


func _step(seconds: float) -> void:
	Clock.now += seconds
	b._run(seconds, true)


## A point inside the greenhouse, from its own middle.
func _in(p: Base.Piece, local: Vector3) -> Vector3:
	return p.pos + local.rotated(Vector3.UP, p.yaw)


func _solo() -> void:
	Net.play_solo()
	await wait(0.2)
	_calm()
	Save.tools = ["rod", "axe", "can", "hoe"]
	Save.pack = {}
	b.load_state([])
	await _unlock()
	await _build()
	var p := _house()
	await _door(p)
	await _walk_in(p)
	await _plant(p)
	_cocoa_pace(p)
	_winter(p)
	_rain(p)
	await _save_load()
	await _take_down()


func _house() -> Base.Piece:
	for p: Base.Piece in b.pieces.values():
		if p.kind == Greenhouse.KIND:
			return p
	return null


func _unlock() -> void:
	Ideas.bought.clear()
	check(Ideas.LIST.has("greenhouse") and Ideas.needs("greenhouse") == "flowers" and Ideas.LIST.greenhouse.branch == "Garden", "the Greenhouse idea sits in the Garden branch after the flower garden")
	var spots := {}
	for id: String in Ideas.LIST:
		var idea: Dictionary = Ideas.LIST[id]
		if idea.branch == "Garden":
			check(not spots.has(idea.card), "Garden card %s is free for %s" % [idea.card, id])
			spots[idea.card] = id
	check(b.why_not("greenhouse", Vector3i.ZERO, 0, GH, 0.0) == Ideas.price_text("greenhouse"), "a locked greenhouse names its idea")
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.1, 0))
	await wait(0.2)
	Save.money = 500
	check(world.buy_idea("greenhouse") == "Buy Flower garden first", "the greenhouse needs the flower garden first")
	check(world.buy_idea("flowers").is_empty(), "bought the flower garden")
	await until(func() -> bool: return Ideas.bought.has("flowers"), 2.0)
	Save.money = 50
	check(world.buy_idea("greenhouse") == "Not enough money" and not Ideas.bought.has("greenhouse") and Save.money == 50, "no money, no greenhouse, and nothing is taken")
	Save.money = 200
	check(world.buy_idea("greenhouse").is_empty(), "the greenhouse idea is bought at the shop")
	check(await until(func() -> bool: return Ideas.bought.has("greenhouse"), 2.0) and Save.money == 80, "it costs 120")
	check(Pieces.LIST.greenhouse.tab == "Garden" and Pieces.LIST.greenhouse.cost == {"plank": 6, "glass": 10}, "a Garden piece for 6 planks and 10 glass")


func _build() -> void:
	me().teleport(GH + Vector3(0, 0.1, -3.5))
	await wait(0.2)
	Save.pack = {}
	check(b.build("greenhouse", Vector3i.ZERO, 0, GH, 0.0) == "Not enough materials", "without materials it won't build")
	Save.give({"plank": 20, "glass": 12, "seed_tomato": 3, Smores.BEANS: 4})
	b.load_state([row(9, "planter", GH + Vector3(0, 0, 1.0))])
	await wait(0.1)
	check(b.why_not("greenhouse", Vector3i.ZERO, 0, GH, 0.0).contains("in the way"), "it won't go over a planter")
	b.load_state([row(2, "planter", OUT)])
	await wait(0.1)
	check(b.build("greenhouse", Vector3i.ZERO, 0, GH, 0.0).is_empty(), "the greenhouse goes up")
	check(await until(func() -> bool: return _house() != null, 2.0), "the host built it")
	check(Save.count("plank") == 14 and Save.count("glass") == 2, "it took 6 planks and 10 glass")
	var p := _house()
	check(p != null and p.data.plots.size() == 6 and float(p.data.moisture) > 0.3, "it has six places in two warm beds")
	if p != null:
		check(Greenhouse.covers(b, _in(p, Vector3(0, 1, 0))) and not Greenhouse.covers(b, _in(p, Vector3(0, 1, -2.2))), "inside is inside, the doorstep is not")
		check(Seasons.roofed(b, p.pos) and Greenhouse.glass_over(b, p), "its beds count as under glass")
		var left := Garden.at(p, 1)
		var right := Garden.at(p, 4)
		check(left.x < p.pos.x and right.x > p.pos.x and absf(left.z - right.z) < 0.01, "three places down each side of the path")
		check(Pieces.sample("greenhouse").get_aabb().size.y > 2.2 and Pieces.sample("greenhouse").get_aabb().size.x < 2.6, "it has its own model, about 2.2 wide and 2.4 tall")


func _door(p: Base.Piece) -> void:
	var step := _in(p, Vector3(0, 0.1, -2.6))
	me().teleport(step)
	await wait(0.2)
	face(_in(p, Vector3(0.1, 1.1, -1.5)))
	await wait(0.15)
	check(me().hands.prompt.contains("E  Open"), "the closed door says E Open (%s)" % me().hands.prompt)
	# Closed, it stops you.
	press("forward")
	await wait(0.9)
	press("forward", false)
	check(not Greenhouse.covers(b, me().global_position + Vector3.UP * 0.5), "a closed door keeps you out")
	me().teleport(step)
	await wait(0.2)
	face(_in(p, Vector3(0.1, 1.1, -1.5)))
	await wait(0.15)
	await tap("interact")
	check(await until(func() -> bool: return p.data.get("open", false), 1.5), "E opens the door")
	await wait(0.4)


func _walk_in(p: Base.Piece) -> void:
	var step := _in(p, Vector3(0, 0.1, -2.4))
	me().teleport(step)
	await wait(0.2)
	face(_in(p, Vector3(0, 0.9, 1.2)))
	press("forward")
	var inside := await until(func() -> bool: return Greenhouse.covers(b, me().global_position + Vector3.UP * 0.5) and me().global_position.distance_to(_in(p, Vector3(0, 0, 0.3))) < 0.6, 3.0)
	press("forward", false)
	check(inside, "you walk in through the open door and down the path")
	press("forward")
	await wait(1.0)
	press("forward", false)
	check(Greenhouse.covers(b, me().global_position + Vector3.UP * 0.5), "the back wall and shelf keep you inside")
	me().teleport(_in(p, Vector3(0, 0.1, 0.0)))
	await wait(0.2)
	face(_in(p, Vector3(-1.6, 0.9, 0.0)))
	press("forward")
	await wait(0.9)
	press("forward", false)
	check(Greenhouse.covers(b, me().global_position + Vector3.UP * 0.5), "the beds and glass walls are solid")


func _plant(p: Base.Piece) -> void:
	me().teleport(_in(p, Vector3(0, 0.1, -0.6)))
	await wait(0.2)
	me().hold_item(Smores.BEANS)
	await wait(0.1)
	face(Garden.at(p, 1))
	await wait(0.15)
	check(me().hands.garden.place_for(p) == 1 and me().hands.prompt.contains("Plant cocoa beans") and not me().hands.prompt.contains("greenhouse"), "beans over a warm bed: plant, no warning")
	await tap("reel")
	check(await until(func() -> bool: return p.data.plots[1].get("crop", "") == Smores.CROP, 1.5) and Save.count(Smores.BEANS) == 3, "cocoa planted in the greenhouse")
	me().hold_item("seed_tomato")
	await wait(0.4)
	face(Garden.at(p, 4))
	await wait(0.15)
	await tap("reel")
	check(await until(func() -> bool: return p.data.plots[4].get("crop", "") == "tomato", 1.5), "a tomato in the other bed")
	# The same keys as a planter: E on loose earth opens the seeds.
	me().hold("hoe")
	await wait(0.3)
	face(Garden.at(p, 3))
	await wait(0.15)
	check(me().hands.prompt.contains("E  Seeds"), "loose earth in a greenhouse bed offers seeds (%s, %d)" % [me().hands.prompt, me().hands.garden.place_for(p)])
	# Outside, cocoa beans in the paw warn about the cold.
	var out: Base.Piece = b.pieces[2]
	me().teleport(out.pos + Vector3(0, 0.06, 1.4))
	me().hold_item(Smores.BEANS)
	await wait(0.2)
	face(Garden.at(out, 4))
	await wait(0.15)
	check(me().hands.prompt.contains(Greenhouse.COLD_WORDS), "planting cocoa in the open says it wants a greenhouse")
	await tap("reel")
	check(await until(func() -> bool: return out.data.plots[4].get("crop", "") == Smores.CROP, 1.5), "it can still be planted outside")
	me().hold("hoe")
	await wait(0.2)
	out.data.moisture = 0.6
	face(Garden.at(out, 4))
	await wait(0.15)
	check(me().hands.prompt.begins_with("Cocoa, it wants a greenhouse"), "looking at cocoa in the open: %s" % me().hands.prompt)
	check(Items.LIST[Smores.BEANS].about.contains("greenhouse") and Items.LIST[Smores.BEANS].shop.contains("greenhouse"), "the bag of beans in the shop says so too")


## Same water, no weeds, no rain: only the glass is different.
func _even(beds: Array) -> void:
	Net.set_rule("rain", 0.0)
	for bed: Base.Piece in beds:
		bed.data.moisture = 0.72
		bed.data.rich = 0
		bed.data["garden_turn"] = 1 << 40
		for plot: Dictionary in bed.data.plots:
			plot.erase("weed")


func _cocoa_pace(p: Base.Piece) -> void:
	var out: Base.Piece = b.pieces[2]
	Clock.now = Clock.DAY * 8.2                # summer, so only the glass matters
	p.data.plots[1] = Garden.plant(Smores.CROP, 5)
	out.data.plots[4] = Garden.plant(Smores.CROP, 5)
	for i in 12:
		_even([p, out])
		_step(Clock.DAY * 0.02)
	var warm: float = p.data.plots[1].grown
	var cold: float = out.data.plots[4].grown
	check(warm > 0.25 and warm < 1.0, "cocoa grows at its normal pace in the greenhouse (%.3f)" % warm)
	check(cold > 0.0 and absf(cold / warm - Greenhouse.COCOA_COLD) < 0.04, "outside it creeps at a quarter of that (%.3f, %.2f)" % [cold, cold / warm])
	check(out.data.plots[4].get("crop", "") == Smores.CROP, "cocoa outside is never lost, it only waits")
	# Cocoa that an old world had planted outside keeps growing too.
	var old := {"crop": Smores.CROP, "grown": 0.4, "water": 1.0}
	Garden.prepare(old)
	check(old.plots[0].crop == Smores.CROP, "old outdoor cocoa loads as a plant")


func _winter(p: Base.Piece) -> void:
	var out: Base.Piece = b.pieces[2]
	Clock.now = Clock.DAY * 23.2               # winter
	check(Seasons.of(Clock.day()) == Seasons.WINTER, "it is winter")
	p.data.plots[4] = Garden.plant("tomato", 7)
	out.data.plots[1] = Garden.plant("tomato", 7)
	for i in 10:
		_even([p, out])
		_step(Clock.DAY * 0.02)
	var warm: float = p.data.plots[4].grown
	var cold: float = out.data.plots[1].grown
	check(absf(cold / warm - Seasons.WINTER_PACE) < 0.03, "winter tomatoes inside grow at full pace, outside slower (%.3f, %.3f)" % [warm, cold])


func _rain(p: Base.Piece) -> void:
	Net.set_rule("rain", 1.0)
	var t := 0.0
	for step in 4000:
		t = Clock.DAY + step * 7.0
		if Weather.intensity(t) > 0.6:
			break
	Clock.now = t
	var out: Base.Piece = b.pieces[2]
	check(Weather.rain_at(out.pos + Garden.WET_OFFSET, world) > 0.5, "it rains on the pier")
	check(Weather.rain_at(_in(p, Vector3(0.7, 0.6, 0)), world) == 0.0 and Weather.rain_at(_in(p, Vector3(0, 1.4, 0)), world) == 0.0, "no rain falls inside the greenhouse")
	check(Weather.rain_at(_in(p, Vector3(0, 1.0, -2.3)), world) > 0.5, "the rain goes on at the doorstep")
	var roof := Greenhouse.rain_stop([p], p.pos.x + 0.3, p.pos.z + 0.4)
	check(roof > p.pos.y + Greenhouse.EAVE and Greenhouse.rain_stop([p], p.pos.x + 3.0, p.pos.z) == -INF, "the falling drops stop on its roof (%.2f)" % roof)
	p.data.moisture = 0.3
	out.data.moisture = 0.3
	_step(30.0)
	check(out.data.moisture > 0.5 and out.data.moisture <= Garden.AUTO_WATER and p.data.moisture < 0.3, "the beds outside soak up the rain like a sprinkler gives, the warm beds need a can or a sprinkler (%.2f, %.2f)" % [out.data.moisture, p.data.moisture])
	out.data.moisture = 0.8
	_step(10.0)
	check(out.data.moisture == 0.8, "rain neither dries nor floods a bed that was already watered (%.2f)" % out.data.moisture)
	check(Garden.wants_water(p) or p.data.moisture >= Garden.AUTO_LOW or p.data.plots.all(func(plot: Dictionary) -> bool: return not plot.has("crop")), "sprinklers look after greenhouse beds too")
	Clock.now = Clock.DAY * 8.2


func _save_load() -> void:
	var p := _house()
	p.data.plots[0] = Garden.plant(Smores.CROP, 3, 1.0, 0.9)
	p.data.plots[2] = Garden.plant("pea", 3, 0.4, 0.3)
	var saved := var_to_str(b.save_state())
	b.load_state(str_to_var(saved))
	await wait(0.2)
	var back := _house()
	check(back != null and back.data.plots[0].crop == Smores.CROP and back.data.plots[2].crop == "pea" and back.data.get("open", false), "saving and loading keeps the beds, the plants and the open door")
	check(back.pos.is_equal_approx(GH) and back.parts.has("leaf"), "and puts the greenhouse back with its door")


func _take_down() -> void:
	var p := _house()
	me().teleport(_in(p, Vector3(0, 0.1, -2.4)))
	await wait(0.2)
	var planks := Save.count("plank")
	var glass := Save.count("glass")
	var beans := Save.count(Smores.BEANS)
	var tomato_seeds := Save.count("seed_tomato")
	check(b.take_down(p.id).is_empty(), "X takes the greenhouse down")
	check(await until(func() -> bool: return _house() == null, 2.0), "it is gone")
	await wait(0.2)
	check(Save.count(PieceItems.id(Greenhouse.KIND)) == 1 if Controls.block() else Save.count("plank") == planks + 6 and Save.count("glass") == glass + 10, "all of it comes back")
	check(Save.count(Smores.BEANS) >= beans + 2 and Save.count("seed_tomato") >= tomato_seeds + 1 and Save.count("seed_pea") >= 1, "ripe plants come back as a harvest, young ones as seeds (%d beans)" % (Save.count(Smores.BEANS) - beans))


# ------------------------------------------------------------------ host and guest

func _host() -> void:
	Net.profile_folder = sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	check(Net.host({"port": port}).is_empty(), "opened a host with a greenhouse")
	await wait(0.3)
	_calm()
	Ideas.grant("greenhouse")
	b.load_state([row(1, "greenhouse", GH, {"build_cost": {"plank": 6, "glass": 10}})])
	_signal("port", str(port))
	if not await _await_signal("guest-in"):
		check(false, "the guest never came in")
		return
	var p := _house()
	check(p.data.get("open", false), "the guest opened the door on the host")
	if not await _await_signal("guest-done"):
		check(false, "the guest never finished")
		return
	check(p.data.plots[1].get("crop", "") == Smores.CROP, "the host keeps the cocoa the guest planted")
	check(p.data.get("open", false), "a request from too far away changed nothing")
	_signal("host-done")


func _guest() -> void:
	if not await until(func() -> bool: return _seen("port"), 20.0):
		check(false, "no host port")
		return
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(sync.path_join("port"))
	check(Net.join(address).is_empty(), "joined the host")
	if not await until(func() -> bool: return _house() != null and is_instance_valid(me()), 14.0):
		check(false, "never saw the greenhouse")
		return
	_calm()
	var p := _house()
	check(p.parts.has("leaf") and p.data.plots.size() == 6, "the guest sees the greenhouse and its door")
	me().teleport(_in(p, Vector3(0, 0.1, -2.6)))
	await wait(0.3)
	face(_in(p, Vector3(0.1, 1.1, -1.5)))
	await wait(0.2)
	await tap("interact")
	check(await until(func() -> bool: return p.data.get("open", false), 3.0), "the guest opens the door through the host")
	await wait(0.4)
	face(_in(p, Vector3(0, 0.9, 1.2)))
	press("forward")
	var inside := await until(func() -> bool: return Greenhouse.covers(b, me().global_position + Vector3.UP * 0.5) and me().global_position.distance_to(_in(p, Vector3(0, 0, 0.3))) < 0.6, 4.0)
	press("forward", false)
	check(inside, "the guest walks in")
	_signal("guest-in")
	Save.give({Smores.BEANS: 2})
	me().teleport(_in(p, Vector3(0, 0.1, -0.6)))
	me().hold_item(Smores.BEANS)
	await wait(0.3)
	face(Garden.at(p, 1))
	await wait(0.2)
	await tap("reel")
	check(await until(func() -> bool: return p.data.plots[1].get("crop", "") == Smores.CROP, 3.0) and Save.count(Smores.BEANS) == 1, "the guest plants cocoa in a warm bed")
	# Too far away: the host says no and nothing changes.
	me().teleport(_in(p, Vector3(0, 0.1, -9.0)))
	await wait(0.4)
	me().hands.garden.order(p, 0, "door")
	await until(func() -> bool: return me().hands.garden._pending.is_empty(), 3.0)
	check(p.data.get("open", false), "the host refuses to close the door from far away")
	var beans := Save.count(Smores.BEANS)
	me().hands.garden.order(p, 1, "plant", Smores.BEANS)
	await until(func() -> bool: return me().hands.garden._pending.is_empty(), 3.0)
	check(Save.count(Smores.BEANS) == beans and p.data.plots[1].crop == Smores.CROP, "a refused planting gives the bean back")
	_signal("guest-done")
	await _await_signal("host-done")


func _await_signal(name: String) -> bool:
	return await until(func() -> bool: return _seen(name), 25.0)


func _seen(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _signal(name: String, value := "ready") -> void:
	var f := FileAccess.open(sync.path_join(name), FileAccess.WRITE)
	f.store_string(value)
	f.close()
