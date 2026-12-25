extends Bot
## tools/test.sh smores: cocoa, the campfire sweets, toasting, s'mores, the host's checks, and a guest.

const PORT := 24937
const FIRE := Vector3(0.0, Scenery.DECK, -47.0)
const BED := Vector3(0.0, Scenery.DECK, -53.0)
const HEARTH := Vector3(0.0, Scenery.DECK, -59.0)

var b: Base
var t: Toasting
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
	t = world.toasting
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


static func row(id: int, kind: String, at: Vector3, data := {}) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, 0.0, data]


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Save.food = 40
	Save.drink = 60
	Controls.set_menu_open(false)


func _step(seconds: float) -> void:
	Clock.now += seconds
	b._run(seconds, true)


## Stand a little way from a fire, looking at it, with something in the paw.
func _by_fire(at: Vector3, item: String) -> void:
	me().teleport(at + Vector3(0, 0.05, 1.6))
	me().hold_item(item)
	await wait(0.2)
	face(at + Vector3.UP * 0.5)
	await until(func() -> bool: return not t._fires.is_empty(), 1.5)
	await wait(0.1)


## Holds the button until the marshmallow has been out this long, then lets go.
func _toast(seconds: float) -> void:
	press("reel")
	await until(func() -> bool: return t.seconds >= seconds, seconds + 3.0)
	press("reel", false)
	await wait(0.35)


func _solo() -> void:
	Net.play_solo()
	await wait(0.2)
	_calm()
	Save.tools = ["rod", "axe", "can", "hoe"]
	Save.pack = {}
	b.load_state([row(1, "campfire", FIRE), row(2, "planter", BED), row(3, "fireplace", HEARTH)])
	await _cocoa()
	await _sweets()
	await _toasting()
	await _squish()
	await _checks()
	await _fireplace()
	await _island()


func _cocoa() -> void:
	check(Items.SEED_PRICES.get(Smores.BEANS, 0) > Items.SEED_PRICES.seed_potato and Items.CROPS.cocoa.days > Items.CROPS.potato.days, "cocoa beans are for sale and grow a bit slower than potatoes")
	Save.money = 100
	check(Save.buy_seeds(Smores.BEANS) and Save.count(Smores.BEANS) == 1 and Save.money == 100 - Smores.PRICE, "buying cocoa beans in the shop")
	var p: Base.Piece = b.pieces[2]
	me().teleport(p.pos + Vector3(0, 0.06, 1.4))
	me().hold_item(Smores.BEANS)
	await wait(0.2)
	face(Garden.at(p, 4))
	await wait(0.1)
	check(me().hands.keys.contains("planter"), "beans in the paw say where they go (%s)" % me().hands.keys)
	await tap("reel")
	await wait(0.1)
	check(p.data.plots[4].get("crop", "") == Smores.CROP and Save.count(Smores.BEANS) == 0, "a bean planted in loose earth grows cocoa")
	var stages: Array[int] = []
	for i in 160:                 # out in the open cocoa creeps, see tests/greenhouse.gd
		if p.data.plots[4].grown >= 1.0:
			break
		p.data.moisture = 0.72
		for plot: Dictionary in p.data.plots:
			plot.erase("weed")
		_step(Clock.DAY * 0.04)
		var stage := Garden.stage(p.data.plots[4].grown)
		if stage not in stages:
			stages.append(stage)
	check(stages.size() >= 4 and p.data.plots[4].grown >= 1.0, "cocoa goes through its stages and ripens in a watered bed")
	for step in 5:
		var mesh := GardenLooks.crop(Smores.CROP, step)
		check(mesh.get_surface_count() > 0 and mesh.get_aabb().size.y > 0.05, "cocoa stage %d has its own model" % step)
	check(Seasons.TENDER.has(Smores.CROP), "cocoa likes it warm and slows outside in winter")
	await wait(0.1)
	face(Garden.at(p, 4))
	await wait(0.1)
	check(me().hands.prompt.contains("Cocoa, ripe"), "a ripe cocoa plant says so")
	await tap("interact")
	await wait(0.2)
	check(Save.count(Smores.BEANS) >= 2, "picking gives cocoa beans to plant again or cook with (%d)" % Save.count(Smores.BEANS))


func _sweets() -> void:
	var first := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r in Smores.RECIPES)
	# Later additions (the bee suit) come after these, so look at what comes before.
	check(first > 0 and Items.RECIPES[first - 1] == PetCatalogue.recipes().back(), "the new recipes come after every older one")
	for id: String in Smores.ITEMS:
		var mesh := Items.mesh_of(id)
		check(mesh != null and mesh.get_aabb().size.length() > 0.3 and Hotbar.fits(id), "%s has its own model and fits the hotbar" % Items.name_of(id))
	var fire: Base.Piece = b.pieces[1]
	Save.give({Smores.BEANS: 2, "honey": 4, "egg": 1, "coconut": 1})
	for gives: String in ["chocolate", "marshmallow", "honey_biscuit"]:
		var recipe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.at == "campfire" and r.gives == gives)
		check(recipe >= 0 and b.queue_up(fire.id, recipe, 1).is_empty(), "%s goes on the campfire" % Items.name_of(gives))
	await wait(0.2)
	_step(30.0)
	var out: Dictionary = fire.data.get("out", {})
	check(out.get("chocolate", 0) == 2 and out.get("marshmallow", 0) == 3 and out.get("honey_biscuit", 0) == 3, "the campfire makes chocolate, marshmallows and honey biscuits")
	me().teleport(fire.pos + Vector3(0, 0.05, 1.5))
	await wait(0.2)
	b.ask(fire.id, "collect", {"items": out.duplicate()})
	await until(func() -> bool: return fire.data.get("out", {}).is_empty(), 2.0)
	check(Save.count("chocolate") == 2 and Save.count(Smores.RAW) == 3 and Save.count("honey_biscuit") == 3, "the sweets go into the pack")


func _toasting() -> void:
	var fire: Base.Piece = b.pieces[1]
	await _by_fire(fire.pos, Smores.RAW)
	check(me().hands.keys.contains("Hold over the fire"), "a marshmallow by a lit fire says to hold it over")
	var food := Save.food
	await _toast(1.0)
	check(Save.count(Smores.RAW) == 3 and Save.food <= food and Save.count(Smores.TOASTED) == 0, "pulled back too soon it stays a marshmallow, and isn't eaten")
	await wait(Toasting.RATE)
	Save.take({"chocolate": 2})
	await _toast(Smores.GOLDEN + 0.6)
	check(await until(func() -> bool: return Save.count(Smores.TOASTED) == 1, 2.0) and Save.count(Smores.RAW) == 2, "a few seconds over the flames makes a golden toasted marshmallow")
	check(me().held_item == Smores.TOASTED, "you now hold the toasted marshmallow")
	await wait(Toasting.RATE)
	me().hold_item(Smores.RAW)
	await wait(0.2)
	press("reel")
	await until(func() -> bool: return t.seconds >= Smores.BLACK + 0.5, 12.0)
	var stick: ToastStick = t._sticks.get(me().id)
	check(stick != null and stick.visible and stick._flame.visible, "keep going and it burns with a tiny flame on the stick")
	check(me().held_code() >= Toasting.CODE, "everyone hears that the stick is out")
	press("reel", false)
	await wait(0.4)
	check(await until(func() -> bool: return Save.count(Smores.BURNT) == 1, 2.0) and Save.count(Smores.RAW) == 1, "pulled back late it's a burnt marshmallow")
	var before := Save.food
	me().hold_item(Smores.BURNT)
	face(me().eye() + Vector3(0, 0, 5))
	await wait(0.1)
	await tap("reel")
	check(Save.food > before and Save.count(Smores.BURNT) == 0, "a burnt one is still good to eat")
	Save.give({"chocolate": 2})


func _squish() -> void:
	var fire: Base.Piece = b.pieces[1]
	await wait(Toasting.RATE)
	await _by_fire(fire.pos, Smores.RAW)
	var chocolate := Save.count("chocolate")
	var biscuits := Save.count("honey_biscuit")
	await _toast(Smores.GOLDEN + 0.8)
	check(await until(func() -> bool: return Save.count(Smores.SMORE) == 1, 2.0), "a golden one squishes straight into a s'more")
	check(Save.count("chocolate") == chocolate - 1 and Save.count("honey_biscuit") == biscuits - 1 and Save.count(Smores.RAW) == 0, "the s'more takes one chocolate and one biscuit")
	# The campfire makes one from a toasted marshmallow too.
	var recipe := Items.RECIPES.find_custom(func(r: Dictionary) -> bool: return r.at == "campfire" and r.gives == Smores.SMORE)
	check(b.queue_up(fire.id, recipe, 1).is_empty(), "a toasted marshmallow, chocolate and a biscuit go on the campfire")
	await wait(0.2)
	_step(6.0)
	b.ask(fire.id, "collect", {"items": fire.data.get("out", {}).duplicate()})
	check(await until(func() -> bool: return Save.count(Smores.SMORE) == 2, 2.0), "the campfire makes a s'more")
	Save.food = 40.0
	Save.buffs.erase("legs")
	me().hold_item(Smores.SMORE)
	face(me().eye() + Vector3(0, 0, 5))
	await wait(0.1)
	await tap("reel")
	check(Save.food >= 40.0 + 30.0 and Save.buffs.get("legs", 0.0) > 250.0, "eating a s'more fills you up and gives quick legs")
	var best := ""
	for id: String in Smores.ITEMS:
		if Smores.ITEMS[id].has("food") and (best.is_empty() or Smores.ITEMS[id].food > Smores.ITEMS[best].food):
			best = id
	check(best == Smores.SMORE and Smores.ITEMS.smore.buff_seconds > Smores.ITEMS.toasted_marshmallow.buff_seconds, "the s'more is the best of them")


## The host checks every toast: a real fire in reach, the payment, and no faster than the fire.
func _checks() -> void:
	var fire: Base.Piece = b.pieces[1]
	var at := fire.pos + Vector3(0, 0.05, 1.6)
	me().teleport(at)
	await wait(Toasting.RATE)
	var paid := {Smores.RAW: 1}
	check(t.check(1, 4.0, false, paid) != "", "a toast that never went out is refused")
	t._went_out()
	check(t.check(1, 6.0, false, paid) != "", "claiming longer than it was out is refused")
	t._started[1] = Clock.now - 5.0
	check(t.check(1, 4.0, false, {Smores.RAW: 2}) != "", "the wrong payment is refused")
	t._started[1] = Clock.now - 5.0
	check(t.check(1, 4.0, true, {Smores.RAW: 1, "chocolate": 1}) != "", "a s'more without its biscuit is refused")
	t._started[1] = Clock.now - 10.0
	check(t.check(1, 9.0, true, {Smores.RAW: 1, "chocolate": 1, "honey_biscuit": 1}) != "", "only a golden one squishes")
	t._started[1] = Clock.now - 5.0
	check(t.check(1, 4.0, false, paid) == "", "a real toast by a lit fire is fine")
	t._started[1] = Clock.now - 5.0
	check(t.check(1, 4.0, false, paid) != "", "toasts can't come faster than a fire allows")
	await wait(Toasting.RATE)
	me().teleport(at + Vector3(0, 0, 9.0))
	await wait(0.1)
	t._went_out()
	t._started[1] = Clock.now - 5.0
	check(t.check(1, 4.0, false, paid) != "", "away from every fire it's refused")
	# A refused toast gives everything back.
	Save.give({Smores.RAW: 1})
	var raw := Save.count(Smores.RAW)
	t.seconds = 4.0
	t._pull_back()
	await until(func() -> bool: return t._pending.is_empty(), 2.0)
	check(Save.count(Smores.RAW) == raw and Save.count(Smores.TOASTED) == 0, "a refused toast gives the marshmallow back")
	var smores := Save.count(Smores.SMORE)
	t._answer(77, "", {Smores.SMORE: 1})
	check(Save.count(Smores.SMORE) == smores, "an answer nobody asked for gives nothing")


func _fireplace() -> void:
	var hearth: Base.Piece = b.pieces[3]
	check(not Toasting.spot_of(hearth).is_finite(), "a cold fireplace is no use for toasting")
	hearth.data["on"] = true
	var spot := Toasting.spot_of(hearth)
	check(spot.is_finite() and Toasting.fire_near(hearth.pos + Vector3(0, 0, 1.4), t.fires()).distance_to(spot) < 0.01, "a lit fireplace is")
	hearth.data["on"] = false


func _island() -> void:
	var site: IsleSite = world.isles.sites.values()[0]
	check(t.fires().size() == 1 + world.isles.sites.size(), "every island fire counts, beside the campfire")
	Clock.now = (floorf(Clock.now / Clock.DAY) + 1.2) * Clock.DAY       # the islander is at work
	var by := site.seat - site.seat_face * 0.7 + Vector3.UP * 0.2
	me().teleport(by)
	await wait(0.3)
	me().hold_item(Smores.RAW)
	Save.give({Smores.RAW: 1})
	await wait(0.2)
	face(site.seat + Vector3.UP * 0.3)
	await wait(0.6)
	check(me().hands.prompt.contains("Sit by the fire"), "with a marshmallow in the paw you can still sit on the log")
	await tap("interact")
	await wait(0.6)
	check(me().sitting and me().hands.keys.contains("Hold over the fire"), "sitting on the log by the island fire, the marshmallow can go over it")
	var toasted := Save.count(Smores.TOASTED)
	await _toast(Smores.GOLDEN + 0.5)
	check(await until(func() -> bool: return Save.count(Smores.TOASTED) == toasted + 1, 2.0) and me().sitting, "toasting while sitting by an islander's fire")
	# The islander toasts too, in the evening by the fire.
	var day := floorf(Clock.now / Clock.DAY) + 1.0
	while posmod(int(day) + 1 + site.index * 2, 5) in [1, 4]:
		day += 1.0                               # those evenings are for the flute, see Pastimes
	var start := (day + 0.6) * Clock.DAY
	var phase := fposmod(start + site.index * 7.3, Toasting.FIRESIDE_EVERY)
	Clock.now = start + 6.0 - phase
	world.isles._rain = false
	await get_tree().process_frame
	await get_tree().process_frame
	var actor := site.actor
	# They walk over from wherever the afternoon left them, then the next one goes on the stick.
	check(await until(func() -> bool: return actor.job == 3 and actor.stick.visible, 45.0), "the islander holds a marshmallow over their fire at dusk")
	Clock.now = start + Toasting.FIRESIDE_EAT + 3.0 - phase
	world.isles._rain = false
	await get_tree().process_frame
	await get_tree().process_frame
	check(not actor.stick.visible, "and then it's eaten")
	me().stand_up()


# ------------------------------------------------------------------ host and guest

func _host() -> void:
	Net.profile_folder = sync.path_join("packs")
	DirAccess.make_dir_recursive_absolute(Net.profile_folder)
	var port := coop_port(PORT)
	check(Net.host({"port": port}).is_empty(), "opened a host for toasting")
	await wait(0.3)
	_calm()
	b.load_state([row(1, "campfire", FIRE)])
	Save.give({Smores.RAW: 2})
	_signal("port", str(port))
	if not await _await_signal("joined"):
		check(false, "the guest never came")
		return
	var guest: Player = world.players.values().filter(func(who: Player) -> bool: return not who.local)[0]
	check(await until(func() -> bool: return t._seconds_of(guest) > 0.5 and t._sticks.has(guest.id) and t._sticks[guest.id].visible, 10.0), "the host sees the guest's stick over the fire")
	check(await until(func() -> bool: return t._finished.has(guest.id), 10.0), "the host checked and answered the guest's toast")
	if not await _await_signal("guest-toasted"):
		return
	await _by_fire(FIRE, Smores.RAW)
	press("reel")
	await until(func() -> bool: return t.seconds >= 2.0, 4.0)
	_signal("host-out")
	await _await_signal("guest-saw")
	await until(func() -> bool: return t.seconds >= Smores.GOLDEN + 0.4, 4.0)
	press("reel", false)
	check(await until(func() -> bool: return Save.count(Smores.TOASTED) + Save.count(Smores.BURNT) == 1, 3.0), "the host toasts one too")
	_signal("host-done")
	await _await_signal("guest-done")


func _guest() -> void:
	if not await until(func() -> bool: return _seen("port"), 20.0):
		check(false, "no host port")
		return
	var address := "127.0.0.1:" + FileAccess.get_file_as_string(sync.path_join("port"))
	check(Net.join(address).is_empty(), "joined the toasting host")
	if not await until(func() -> bool: return b.pieces.has(1) and is_instance_valid(me()), 14.0):
		check(false, "never saw the campfire")
		return
	_calm()
	Save.give({Smores.RAW: 3, "chocolate": 1})
	await _by_fire(FIRE, Smores.RAW)
	_signal("joined")
	check(me().hands.keys.contains("Hold over the fire"), "the guest sees the toasting hint by the host's campfire")
	await _toast(Smores.GOLDEN + 0.8)
	check(await until(func() -> bool: return Save.count(Smores.TOASTED) == 1, 4.0) and Save.count(Smores.RAW) == 2, "the host accepts the guest's golden marshmallow")
	check(Save.count("chocolate") == 1, "no biscuit, so no s'more and the chocolate stays")
	# Far from the fire the host says no, and the marshmallow comes back.
	await wait(Toasting.RATE)
	me().teleport(FIRE + Vector3(0, 0.05, 12.0))
	await wait(0.3)
	t._went_out.rpc_id(1)
	await wait(0.3)
	t.seconds = 4.0
	t._pull_back()
	check(Save.count(Smores.RAW) == 1, "the guest pays when asking")
	check(await until(func() -> bool: return t._pending.is_empty(), 3.0) and Save.count(Smores.RAW) == 2 and Save.count(Smores.TOASTED) == 1, "a refused toast far from the fire gives the marshmallow back")
	_signal("guest-toasted")
	if not await _await_signal("host-out"):
		return
	var host: Player = world.players.get(1)
	check(await until(func() -> bool: return host != null and t._seconds_of(host) > 1.5 and t._sticks.has(1) and t._sticks[1].visible, 6.0), "a guest sees another player's stick, browning as it goes")
	var shade: float = t._shade.get(1, 0.0)
	check(shade > 1.5 and Smores.tint(shade) != Smores.tint(0.0), "the marshmallow on it has started to brown")
	_signal("guest-saw")
	await _await_signal("host-done")
	check(await until(func() -> bool: return not t._sticks[1].visible, 3.0), "and it goes away when they pull it back")
	_signal("guest-done")


func _await_signal(name: String) -> bool:
	return await until(func() -> bool: return _seen(name), 25.0)


func _seen(name: String) -> bool:
	return FileAccess.file_exists(sync.path_join(name))


func _signal(name: String, value := "ready") -> void:
	var f := FileAccess.open(sync.path_join(name), FileAccess.WRITE)
	f.store_string(value)
	f.close()
