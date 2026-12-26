extends Bot
## tools/test.sh snug: snow, the barrel sauna and zip lines, part by part. With --coop a host and a
## guest who tries tricks, leaves and comes back.

const PORT := 24994
const C := Vector2(4.0, 8.0)             # the flat top of the hill at home

var b: Base
var snow: Snow
var sync := ""
var noted: Array[String] = []
var part := ""


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
	await start()
	b = world.base
	snow = world.outings.snow
	world.together.noted.connect(func(line: String) -> void: noted.append(line))
	match role:
		"host": await _host()
		"guest": await _guest()
		"server": await _server()
		_: await _solo()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _mark(name_: String) -> void:
	FileAccess.open(sync.path_join(name_), FileAccess.WRITE).store_8(1)


func _until_mark(name_: String, seconds := 60.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(name_)), seconds)


func _calm() -> void:
	world.lurker.set_physics_process(false)
	Controls.set_menu_open(false)


func _pack(items: Dictionary) -> void:
	Save.pack = {}
	Save.hotbar = ["rod", "", "", "", "", "", "", "", ""]
	Save.hot = 0
	Save.give(items)
	me().pick(0)


func _put(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var id := b._next_id
	b._add.rpc(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return b.pieces[id]


func _on(x: float, z: float, up := 0.05) -> Vector3:
	return Vector3(x, world.terrain.height(x, z) + up, z)


func _top(x: float, z: float) -> Vector3:
	return _on(C.x + x, C.y + z)


## A dry winter day.
func _winter(hour := 0.30, day := 3) -> void:
	for n in range(0, 60):
		var at := (21 + 28 * n + day - 1 + hour) * Clock.DAY
		if Weather.intensity(at) < 0.01 and Seasons.fog_bank(at, 1.0) < 0.01:
			Clock.now = at
			break
	world.seasons._tick()


func _spring(hour: float, day := 1) -> void:
	Clock.now = (28 * 3 + day - 1 + hour) * Clock.DAY
	world.seasons._tick()


func _solo() -> void:
	Save.player_name = "Clover"
	Net.play_solo()
	await wait(0.4)
	_calm()
	world.neighbours.set_process(false)
	open_test_ideas()
	_winter()
	me().teleport(_top(0, 0))
	await wait(0.4)
	match part:
		"things":
			_things()
			await _sits()
		"snow":
			await _where()
			await _boards()
			await _paws()
			await _rolls()
			await _animal()
			await _clothes()
		"spring": await _melts()
		"throws": await _throws()
		"tray": await _tray()
		"saves": await _saves()
		"sauna": await _sauna()
		"guests": await _guests()
		"zip": await _zip()
		"zip_folk": await _zip_folk()


## "Sit" on the wheel: onto the free stool beside us, else down where we stand.
func _sits() -> void:
	var stool := _put("stool", _top(0.0, 0.7))
	await wait(0.3)
	main.hud.emotes.do(Gestures.SIT)
	await wait(0.3)
	check(me().sitting and world.together.snug.row_of(me().id) == stool.id, "sit means the stool beside us")
	me().stand_up()
	await wait(0.4)
	world.together.snug.rows[stool.id] = [77, 0]
	me().teleport(_top(0, 0))
	await wait(0.4)
	main.hud.emotes.do(Gestures.SIT)
	await wait(0.3)
	check(me().sitting and world.together.snug.row_of(me().id) == 0, "somebody sits there: we sit down where we are")
	me().stand_up()
	world.together.snug.rows.erase(stool.id)
	b.pieces.erase(stool.id)
	stool.node.queue_free()
	await wait(0.4)
	me().teleport(_top(0, 0))
	await wait(0.3)
	main.hud.emotes.do(Gestures.SIT)
	await wait(0.2)
	check(me().sitting, "and without a stool on the grass, as before")
	me().stand_up()


func _things() -> void:
	for id: String in SnowThings.ITEMS:
		var recipe: Array = Items.RECIPES.filter(func(r: Dictionary) -> bool: return r.gives == id)
		check(Items.LIST.has(id) and Hotbar.fits(id) and recipe.size() == 1 and recipe[0].at == "hand", "%s can be made by hand and held" % Items.name_of(id))
		check(str(Items.LIST[id].about).length() < 100, "its line fits: %d letters" % str(Items.LIST[id].about).length())
		check(PackOrder.kind_of(id) == PackOrder.TOOLS, "it lies with the tools when the pack is tidied")
	# Whatever they say fits in one breath, or the bubble leaves words out.
	var long: Array = []
	var many := 0
	for lines: Array in [SnowFolk.HIT, SnowFolk.THROWS, SnowFolk.ANIMAL, SnowFolk.MELTS, SaunaWords.IN, SaunaWords.STEAM, SaunaWords.OUT]:
		for line: String in lines:
			var said := line % "snow rabbit" if "%s" in line else line
			many += 1
			for who: String in NeighbourPeople.PEOPLE:
				if Talk.phrase(said, NeighbourPeople.outfit(who)).skimmed or "!" in said or "—" in said:
					long.append(said)
					break
	check(long.is_empty() and many > 25, "%d lines, each in one breath %s" % [many, long])
	check(Snow.tidy(null).is_empty() and Snow.tidy({"id": 1, "at": Vector3(NAN, 0, 0)}).is_empty(), "nonsense from a file is no snowball")
	var row := Snow.tidy({"id": 3, "at": Vector3(1, 2, 3), "r": 99.0, "ears": 77, "head": INF, "nose": "yes", "hat": ["scarf", 1, "x"], "neck": ["scarf", 999, "Moss"], "names": [1, 2, 3, 4, 5]})
	check(row.r == Snow.MOST_R and row.ears == SnowLooks.EARS.size() - 1 and row.head == 0.0 and not row.nose and row.hat.is_empty() and row.neck[1] < Wardrobe.COLORS.size() and row.names.size() == 3, "and a strange one is put right: %s" % row)
	check(SnowLooks.NAMES.size() == SnowLooks.EARS.size(), "every pair of ears has a name")
	var fig := SnowFigure.new()
	for named: String in Wardrobe.CLOTHES:
		var slot: String = Wardrobe.CLOTHES[named].slot
		if slot in Snow.SLOTS:
			var mesh := SnowLooks.worn(slot, named, 1, 2)
			if mesh.get_surface_count() == 0:
				check(false, "%s can be seen on a snow animal" % named)
	check(fig.girth(0.36).x > 0.42, "hats and scarves are sewn round the snow")


# ------------------------------------------------------------------ snow

func _where() -> void:
	check(snow.lies(_top(0, 0)) and SeasonSky.snow >= 0.7, "in winter snow lies on the hill (%.2f)" % SeasonSky.snow)
	check(not snow.lies(_on(4, -27.0)) and not snow.lies(_on(0, -32.0)), "not on the beach or in the sea")
	check(snow.lies(Vector3(0, Scenery.DECK, -50)) and not snow.lies(Vector3(0, Scenery.DECK + 1.0, -50)), "on the pier too, but not in the air over it")
	var spots := 0
	for x in range(-25, 30, 5):
		for z in range(-20, 30, 5):
			spots += int(snow.lies(_on(x, z)))
	check(spots > 25, "a good part of the home island is white: %d of 110 places" % spots)
	Clock.now += 14 * Clock.DAY
	world.seasons._tick()
	check(not snow.lies(_top(0, 0)) and not snow.lies(Vector3(0, Scenery.DECK, -50)), "none in summer")
	me().pitch = -1.0
	await wait(0.3)
	check(not "snow" in me().hands.prompt, "and nothing about it at your feet")
	_winter()
	await wait(0.4)


## The pier and decks: a handful is all you get there, and the edge is still for sitting.
func _boards() -> void:
	_pack({})
	me().teleport(Vector3(0.0, Scenery.DECK + 0.05, -50.0))
	me().yaw = 0.0
	me().pitch = -1.1
	await wait(0.5)
	check(me().hands.prompt == "E  Pick up snow", "in the middle of the pier: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.3)
	check(snow.has_snow(1) and me().hands.prompt == "", "a handful, but no big ball to roll there: %s" % me().hands.prompt)
	var many := snow.balls.size()
	snow._ask_roll.rpc_id(1, Vector3(0, Scenery.DECK, -50.5))
	await wait(0.2)
	check(snow.balls.size() == many and snow.has_snow(1), "asked for all the same, nothing drops through the boards")
	await tap("take_down")
	me().teleport(Vector3(1.25, Scenery.DECK + 0.05, -55.0))
	me().yaw = -PI * 0.5
	me().pitch = -0.95
	check(await until(func() -> bool: return me().hands.prompt == "E  Sit on the edge", 2.0), "at its edge you can still sit down: %s" % me().hands.prompt)
	var cell := Vector3i(4, 0, -14)
	b._add.rpc(b._next_id, "floor", cell, 0, Vector3.ZERO, 0.0, {}, false)
	var on := Pieces.center(cell)
	b._add.rpc(b._next_id, "table", Vector3i.ZERO, 0, on, 0.0, {}, false)
	await wait(0.4)
	var top := on + Vector3.UP * 0.8
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top + Vector3.UP, on, World.SOLID))
	check(not hit.is_empty() and hit.position.y > on.y + 0.5 and not snow.lies(hit.position), "none to pick up from a table (%v)" % hit.get("position", Vector3.ZERO))
	check(snow.lies(on + Vector3(1.2, 0, 1.2)), "but beside it on the deck there is")
	for id: int in b.pieces.keys():
		b._remove.rpc(id)
	await wait(0.2)


func _look_down_at(at: Vector3) -> void:
	face(at)
	await wait(0.25)


func _paws() -> void:
	_pack({})
	me().teleport(_top(0, 0))
	me().yaw = 0.4
	me().pitch = -0.85
	await wait(0.4)
	check(me().hands.prompt == "E  Pick up snow", "looking down it says: %s" % me().hands.prompt)
	await tap("interact")
	await wait(0.2)
	check(snow.paws.get(1, 0) == Snow.HANDFULS and me().held == "hand", "three snowballs, and the rod is put away")
	check(me().hands.keys.begins_with("LMB  Throw it, 3 left"), "the keys say what they do: %s" % me().hands.keys)
	me().pitch = 0.1
	await wait(0.2)
	await tap("reel")
	await wait(0.15)
	check(snow.paws.get(1, 0) == 2 and snow._flying.size() == 1, "one flies")
	check(await until(func() -> bool: return snow._flying.is_empty(), 4.0), "and comes down")
	for n in 2:
		await wait(0.4)
		await tap("reel")
	await wait(0.2)
	check(not snow.has_snow(1) and me().held == "rod", "after the third the rod is back in the paw")
	check(int(Save.tally.get("snowballs", 0)) == 3, "three thrown")
	await wait(1.0)
	me().pitch = -0.85
	await wait(0.2)
	await tap("interact")
	await wait(0.2)
	await tap("take_down")
	await wait(0.2)
	check(not snow.has_snow(1) and me().held == "rod", "X drops it")
	await tap("interact")
	await wait(0.2)
	await tap("slot2")
	await wait(0.2)
	check(not snow.has_snow(1), "something else from the hotbar and it's gone too")
	# Nobody gets snow where there's none.
	me().teleport(Vector3(0.0, Scenery.DECK, -50.0))
	await wait(0.2)
	snow._ask_scoop.rpc_id(1, Vector3(0, Scenery.DECK + 1.2, -50.5))
	await wait(0.1)
	check(not snow.has_snow(1), "nobody picks it out of the air")
	me().teleport(_top(0, 0))
	await wait(0.2)


## Rolls one of about this size by walking, and leaves it. Returns its number.
func _roll_one(from: Vector3, yaw: float, seconds: float) -> int:
	me().teleport(from)
	me().yaw = yaw
	me().pitch = -0.85
	for word: String in ["E  Pick up snow", "E  Roll a big ball"]:
		for i in 6:
			if await until(func() -> bool: return me().hands.prompt == word, 0.6):
				break
			await tap("interact")                 # a flower in the way
		await tap("interact")
	await wait(0.2)
	var id := snow._mine
	if id == 0:
		check(false, "a ball is put down at %s, looking at %s, %s, %s" % [from, snow._ground, me().hands.prompt.replace("\n", " / "), noted.slice(-1)])
		return 0
	me().pitch = -0.3
	press("forward")
	await wait(seconds)
	press("forward", false)
	await wait(0.1)
	return id


func _rolls() -> void:
	_pack({})
	var from := _top(-4, -2)
	var id: int = await _roll_one(from, -PI / 2, 1.0)
	check(id != 0 and snow.balls.has(id) and snow.balls[id].by == 1, "E again and it's on the ground, both paws on it")
	if id == 0:
		return
	var r1: float = snow.balls[id].r
	check(me().hands.keys == Snow.ROLL_KEYS and me().held == "hand", "the keys while rolling: %s" % me().hands.keys)
	press("forward")
	await wait(2.2)
	press("forward", false)
	await wait(0.15)
	var r2: float = snow.balls[id].r
	var gap := ((me().global_position - (snow.balls[id].at as Vector3)) * Vector3(1, 0, 1)).length()
	check(r1 > Snow.FIRST_R and r2 > r1 + 0.1, "it grows while you push it: %.2f, then %.2f" % [r1, r2])
	check(gap > r2 + 0.15 and gap < r2 + 0.7, "and stays in front of you: %.2f" % gap)
	check(absf(snow.balls[id].at.y - world.terrain.height(snow.balls[id].at.x, snow.balls[id].at.z)) < 0.2, "on the ground")
	await tap("interact")
	await wait(0.3)
	check(snow._mine == 0 and snow.balls[id].by == 0 and me().held == "rod", "E lets go of it")
	check(snow.views[id].solid != null, "and then it's in the way like a stone")
	# Not through a wall.
	var wall := _put("chest", _on(from.x + 1.5, from.z - 4.0), 0.0)
	var other: int = await _roll_one(_on(from.x - 1.5, from.z - 4.0), -PI / 2, 2.6)
	check(other != 0 and snow.balls[other].at.x < wall.pos.x - 0.2, "a chest stops it (%.2f before it)" % (wall.pos.x - float(snow.balls[other].at.x)))
	b._remove.rpc(wall.id)
	press("back")
	await wait(0.9)
	press("back", false)
	await wait(0.2)
	check(snow._mine == 0 and snow.balls[other].by == 0, "a step back lets go as well")
	# On a slope it goes on by itself.
	me().teleport(_top(4, 4))
	await wait(0.2)
	snow.balls[other].at = _on(-3.0, 2.0, 0.0)
	snow._let_be(snow.balls[other])
	var top: float = snow.balls[other].at.y
	var was: float = snow.balls[other].r
	check(snow.balls[other].rolls, "let go on a slope it rolls on")
	check(await until(func() -> bool: return not snow.balls.has(other) or not snow.balls[other].rolls, 25.0), "until it has had enough")
	check(snow.balls[other].at.y < top - 4.0 and snow.balls[other].at.y > 0.3 and snow.balls[other].r > was + 0.05, "%.1f m lower, bigger, and not in the sea" % (top - float(snow.balls[other].at.y)))
	snow.balls.erase(other)
	snow._ball_is(other, {})


func _animal() -> void:
	_pack({"carrot": 2, "wood": 5, "stone": 6})
	for id: int in snow.balls.keys():
		snow._ball_is.rpc(id, {})
	var low: int = await _roll_one(_top(-4, 0), -PI / 2, 3.4)
	await tap("interact")
	await wait(0.2)
	var at: Vector3 = snow.balls[low].at
	var high: int = await _roll_one(at + Vector3(-5.2, 0.6, 0.0), -PI / 2, 1.0)
	press("forward")
	await until(func() -> bool: return "Put one" in me().hands.prompt, 4.0)
	press("forward", false)
	await wait(0.1)
	check("E  Put one on the other" == me().hands.prompt, "beside the first it says: %s" % me().hands.prompt)
	snow.balls[high].r = maxf(snow.balls[high].r, 0.26)
	await tap("interact")
	await wait(0.3)
	check(snow.balls.size() == 1 and snow.balls.has(low) and SnowAnimal.built(snow.balls[low]), "one on the other, and that's it")
	check("Now ears, a nose and a hat" in noted and me().held == "rod", "and what it wants next")
	var row: Dictionary = snow.balls[low]
	check(row.names == ["Clover"], "it knows who made it: %s" % [row.names])
	# Dressing it up, with the real keys.
	me().teleport(row.at + Vector3(0, 0.05, 2.0))
	face(row.at + Vector3.UP * 0.8)
	await wait(0.3)
	check(me().hands.prompt.begins_with("Snowman by Clover\n"), "looked at: %s" % me().hands.prompt.replace("\n", " / "))
	me().hold_item("carrot")
	await wait(0.3)
	check("LMB  Give it a carrot nose" in me().hands.prompt, "with a carrot in the paw: %s" % me().hands.prompt.get_slice("\n", 1))
	await tap("reel")
	await wait(0.3)
	check(row.nose and Save.count("carrot") == 1 and is_equal_approx(Save.food, Save.food), "it has a nose now, and one carrot is gone")
	if "LMB" in me().hands.prompt or not Controls.block():       # there the same click would lend it the scarf now
		await tap("reel")
	await wait(0.2)
	check(Save.count("carrot") == 1 and not "carrot" in me().hands.prompt, "a second one stays in the pack")
	me().hold_item("wood")
	await wait(0.2)
	await tap("reel")
	await wait(0.3)
	me().hold_item("stone")
	await wait(0.2)
	await tap("reel")
	await wait(0.3)
	check(row.arms and row.buttons and Save.count("wood") == 3 and Save.count("stone") == 3, "arms of wood, buttons of stone")
	# Two at once: only one carrot stays.
	Save.take({"carrot": 1})
	snow._ask_add.rpc_id(1, low, "nose")
	await wait(0.2)
	check(Save.count("carrot") == 1, "a carrot it can't use comes back")
	snow._paws_are.rpc(1, 3)
	snow._hot = Save.hot
	me().rest_paws()
	await wait(0.2)
	var seen := {}
	for n in 3:
		await tap("reel")
		await wait(0.35)
		seen[row.ears] = true
	check(seen.keys() == [1, 2, 3] and not snow.has_snow(1), "snow in the paw makes ears, a click for each kind: %s" % [seen.keys()])
	check(me().hands.prompt.begins_with("Snow rabbit by Clover"), "and now it's a %s" % SnowLooks.title(row))
	# Take it apart: everything back.
	_pack({})
	face(row.at + Vector3.UP * 0.8)
	await wait(0.2)


func _clothes() -> void:
	var id: int = snow.balls.keys()[0]
	var row: Dictionary = snow.balls[id]
	Save.owned.append("beanie")
	var look: Dictionary = Save.look_of_me.duplicate(true)
	look.wear = {"hat": ["beanie", 3], "neck": ["scarf", 10]}
	Save.set_look(look)
	await wait(0.3)
	me().pick(4)
	face(row.at + Vector3.UP * 0.8)
	await wait(0.3)
	check("E  Lend it your beanie" in me().hands.prompt, "with a hat on: %s" % me().hands.prompt.get_slice("\n", 1))
	await tap("interact")
	await wait(0.4)
	check(row.hat == ["beanie", 3, "Clover"] and not Save.look_of_me.wear.has("hat"), "it has the beanie, your head is bare")
	check(Save.can_wear("beanie"), "and it's still yours")
	await tap("interact")
	await wait(0.4)
	check(row.neck == ["scarf", 10, "Clover"] and not Save.look_of_me.wear.has("neck"), "then the scarf")
	check("E  Take your beanie back" in me().hands.prompt, "and then: %s" % me().hands.prompt.get_slice("\n", 1))
	await tap("interact")
	await wait(0.4)
	check(row.hat.is_empty() and Save.look_of_me.wear.get("hat") == ["beanie", 3], "back on your head in the same colour")
	await tap("interact")
	await wait(0.4)
	# Take it apart.
	check("X  Take it apart" in me().hands.prompt, "whoever made it can take it apart")
	await tap("take_down")
	await wait(0.4)
	check(snow.balls.is_empty() and Save.count("carrot") == 1 and Save.count("wood") == 2 and Save.count("stone") == 3, "and has everything back: %s" % Save.pack)
	check(Save.look_of_me.wear.has("hat") and Save.look_of_me.wear.has("neck"), "what they wear too")


## One that stands there, by us.
func _stands(id: int, at: Vector3, with := {}) -> Dictionary:
	var row := Snow._new_row(id, at, 0.46, 0)
	row.head = 0.33
	row.names = ["Clover"]
	row.merge(with, true)
	snow._keep[id] = {"makers": [Pets.owner_token(1)], "hat": Pets.owner_token(1), "neck": Pets.owner_token(1), "way": Vector2.ZERO}
	snow.balls[id] = row
	snow._ball_is.rpc(id, row)
	return row


func _melts() -> void:
	Save.owned.append("beanie")
	var look: Dictionary = Save.look_of_me.duplicate(true)
	look.wear = {"top": ["tshirt", 2]}
	Save.set_look(look)
	var row := _stands(50, _top(0, 2.5), {"ears": 2, "nose": true, "arms": true, "hat": ["beanie", 3, "Clover"], "neck": ["scarf", 10, "Clover"]})
	snow.balls[51] = Snow._new_row(51, _top(2.4, 2.5), 0.4, 0)
	snow._keep[51] = {"makers": [], "hat": "", "neck": "", "way": Vector2.ZERO}
	snow._ball_is.rpc(51, snow.balls[51])
	check(Snow.melting() == 0.0, "nothing melts in winter")
	var first := (21.0 + 0.05) * Clock.DAY
	check(Snow.melting(first) == 0.0, "not on its first morning either")
	var before := 0.0
	for hour: float in [0.05, 0.3, 0.5, 0.7]:
		_spring(hour)
		check(Snow.melting() > before, "the first day of spring, %d%% of it gone: %.2f melted" % [roundi(hour * 100), Snow.melting()])
		before = Snow.melting()
	_spring(0.36)
	await wait(0.6)
	me().teleport(row.at + Vector3(0, 0.05, 2.0))
	face(row.at + Vector3.UP * 0.7)
	await wait(0.4)
	check("It's melting" in me().hands.prompt and "Take your beanie back" in me().hands.prompt, "it says so: %s" % me().hands.prompt.replace("\n", " / "))
	check(snow.views[50]._head.rotation.z != 0.0, "and leans")
	var tall_: float = snow.views[50]._head.position.y
	_spring(0.62)
	await wait(0.6)
	check(snow.views[50]._head.position.y < tall_ - 0.1, "it gets smaller: its head is %.2f m up, not %.2f" % [snow.views[50]._head.position.y, tall_])
	_spring(0.95)
	await wait(0.6)
	check(not snow.balls.has(51), "a ball nobody dressed is just gone")
	check(snow.balls.has(50), "what the other one wore lies there")
	face(row.at + Vector3.UP * 0.05)
	await wait(0.4)
	check("E  Pick up your beanie" in me().hands.prompt, "and can be picked up: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.4)
	check(Save.look_of_me.wear.get("hat", []) == ["beanie", 3], "it's on your head again")
	_pack({})
	await wait(0.2)
	face(row.at + Vector3.UP * 0.05)
	await wait(0.2)
	await tap("interact")                 # the scarf
	await wait(0.4)
	await tap("interact")                 # the carrot and the sticks
	await wait(0.4)
	check(Save.count("carrot") == 1 and Save.count("wood") == 2 and not snow.balls.has(50), "then the carrot and the sticks, and nothing is left there: %s" % Save.pack)
	# Somebody who never comes back for it.
	look = Save.look_of_me.duplicate(true)
	look.wear = {}
	Save.set_look(look)
	_stands(60, _top(0, 2.5), {"hat": ["beanie", 3, "Clover"], "nose": true})
	noted.clear()
	_spring(0.3, 3)
	await wait(0.6)
	check(snow.balls.is_empty() and Save.look_of_me.wear.get("hat", []) == ["beanie", 3], "after two days it comes home by itself")
	check(noted.any(func(line: String) -> bool: return "has melted" in line), "with a word: %s" % [noted])
	check(not swept_in_winter(), "nothing is swept up in winter")


func swept_in_winter() -> bool:
	for day in range(1, 57):
		if Seasons.of(day) == Seasons.WINTER and Snow.swept(day):
			return true
	return false


## Somebody made up, standing here. Numbers start at 2.
func _friend(id: int, at: Vector3) -> Player:
	Net.roster[id] = {"name": ["Hazel", "Moss"][id % 2], "color": 1, "look": {"character": Wardrobe.plain(), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.people[id] = {"token": str(id).sha256_text()}
	Net.roster_changed.emit()
	var p: Player = world.players[id]
	p.net_position = at
	p.global_position = at
	return p


func _throws() -> void:
	var from := _top(0, 0) + Vector3.UP * 1.2
	var there := _top(4, 1)
	var friend := _friend(2, there)
	await wait(0.2)
	var way := Snow.aimed(from, there + Vector3.UP * 0.9)
	var end := snow.land(1, from, way)
	check(end.what == Snow.HIT_PLAYER and end.whom == 2 and end.t < 1.0, "a good throw hits a friend: %s" % end)
	snow._limited.rpc(2, Snow.NOBODY)
	end = snow.land(1, from, way)
	check(end.what == Snow.HIT_NOT_THEM and (end.at as Vector3).distance_to(there + Vector3.UP * 0.8) > 0.8, "who doesn't want it isn't hit: it comes apart %.2f m from them" % (end.at as Vector3).distance_to(there + Vector3.UP * 0.8))
	snow._limited.rpc(2, Snow.PAIR_ONLY)
	check(snow.land(1, from, way).what == Snow.HIT_NOT_THEM, "only their other half may")
	snow._limited.rpc(2, Snow.EVERYONE)
	var was := me().global_position
	snow.throw(2, there + Vector3.UP * 1.1, Snow.aimed(there + Vector3.UP * 1.1, me().global_position + Vector3.UP * 0.9))
	await wait(1.2)
	check(me().global_position.distance_to(was) < 0.05 and not me().frozen, "being hit moves nobody")
	Settings.now.snowballs = 0
	await wait(0.5)
	check(snow.limits.get(1, 2) == 0, "the setting is told to the host")
	Settings.now.snowballs = 2
	await wait(0.4)
	# A wall in between, and the sea.
	var wall := _put("chest", _top(2.0, 0.5))
	var low := _top(0, 0) + Vector3.UP * 0.5
	end = snow.land(1, low, (wall.pos + Vector3.UP * 0.45 - low).normalized() * 13.0)
	check(end.what == Snow.HIT_THING, "a chest catches it")
	b._remove.rpc(wall.id)
	end = snow.land(1, Vector3(0, 3.0, -60.0), Vector3(0, 0, -9.0))
	check(end.what == Snow.HIT_NOTHING and end.at.y <= 0.1, "the sea swallows it")
	# The ones who live here.
	var site: IsleSite = world.isles.sites.values()[0]
	me().teleport(site.actor.schedule(Clock.now).at + Vector3(4, 1.0, 0))
	await wait(0.6)
	var rows := snow.folk.around(site.home, 60.0)
	check(not rows.is_empty(), "there's somebody on the island")
	if not rows.is_empty():
		var who: int = rows[0][0]
		var at: Vector3 = rows[0][1]
		var paw := at + Vector3(3.0, 1.2, 0.0)
		end = snow.land(1, paw, Snow.aimed(paw, at + Vector3.UP * 0.7))
		check(end.what == Snow.HIT_FOLK and end.whom == who, "they can be hit: %s" % end)
		me().teleport(at + Vector3(4.0, 0.6, 0.0))
		await wait(0.3)
		snow.folk._back.append([Clock.now, who, 1])
		check(await until(func() -> bool: return snow._swing.has(who), 3.0), "and throw one back")
		Settings.now.snowballs = 0
		await wait(0.6)
		snow._swing.erase(who)
		snow.folk._back.append([Clock.now, who, 1])
		await wait(1.0)
		check(not snow._swing.has(who), "but never at somebody who doesn't want it")
		Settings.now.snowballs = 2
	Net.roster.erase(2)
	Net.roster_changed.emit()
	if friend != null:
		await wait(0.1)


func _tray() -> void:
	_pack({SnowThings.TRAY: 1})
	me().teleport(Vector3(0, Scenery.DECK, -50))
	me().hold_item(SnowThings.TRAY)
	await wait(0.4)
	await tap("reel")
	await wait(0.2)
	check(snow.sleds.trays.is_empty(), "not on the pier")
	var longest := 0.0
	var rides := 0
	var fastest := 0.0
	var worst := ""
	for n in 12:
		var yaw := TAU * n / 12.0
		var out := Vector3(-sin(yaw), 0, -cos(yaw))
		me().teleport(_on(C.x + out.x * 3.0, C.y + out.z * 3.0))
		me().yaw = yaw
		me().pitch = -0.2
		await wait(0.3)
		await tap("reel")
		await wait(0.2)
		if snow.sleds.on(1) == null:
			worst += " %d didn't sit" % n
			continue
		if n == 0:
			check(me().sitting and me().held == "hand" and "E  Get up" == me().hands.prompt, "sitting on it: %s, %s" % [me().hands.prompt, me().hands.keys])
			await wait(1.0)
			check(snow.sleds.on(1).pace == 0.0, "it waits until you push off")
		press("forward")
		var t := 0.0
		var top := 0.0
		var high := me().global_position.y
		var start_ := me().global_position
		while t < 30.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var tray := snow.sleds.on(1)
			if tray == null:
				worst += " %d fell off" % n
				break
			top = maxf(top, tray.pace)
			if t > 1.2:
				press("forward", false)
			var at := me().global_position
			if at.y < world.terrain.height(at.x, at.z) - 0.35 or not at.is_finite():
				worst += " %d in the ground" % n
				break
			if t > 3.0 and snow.sleds._still > 0.7:
				break
		var end := me().global_position
		if end.y < 0.1 or world.base.is_wet(end + Vector3.UP * 0.3):
			worst += " %d in the sea" % n
		print("  ride %d: %.1f s, %.1f m/s, %.1f m long, %.1f m down, ends at %.1f" % [n, t, top, (end - start_).slide(Vector3.UP).length(), high - end.y, end.y])
		if t < 29.0 and high - end.y > 4.0:
			rides += 1
			longest = maxf(longest, t)
		fastest = maxf(fastest, top)
		press("forward", false)
		await tap("interact")
		await wait(0.2)
		if snow.sleds.on(1) != null or me().sitting or me().held != "item":
			worst += " %d can't get up" % n
		var free := not me().test_move(me().global_transform.translated(Vector3.UP * 0.2), Vector3.ZERO)
		if not free:
			worst += " %d stuck in something" % n
	check(worst.is_empty(), "twelve ways down, all of them end well%s" % worst)
	check(rides >= 8, "%d of them go down the hill" % rides)
	check(fastest > 6.0 and fastest <= Sleds.FASTEST + 0.1, "as fast as %.1f m/s" % fastest)
	# Something built across the slope: it goes round or stops, never through.
	var fence: Array = []
	for i in 7:
		fence.append(_put("chest", _on(-13.5, C.y - 4.5 + 1.5 * i, 0.0), PI / 2))
	me().teleport(_on(C.x - 3.0, C.y))
	me().yaw = PI / 2
	await wait(0.4)
	await tap("reel")
	await wait(0.3)
	press("forward")
	var hit := ""
	for i in 600:
		await get_tree().physics_frame
		if i > 80:
			press("forward", false)
		for q: Base.Piece in fence:
			if ((me().global_position - q.pos) * Vector3(1, 0, 1)).length() < 0.55:
				hit = str(me().global_position)
	check(hit.is_empty(), "a row of chests across the slope: not through them %s" % hit)
	await tap("interact")
	await wait(0.2)
	for q: Base.Piece in fence:
		b._remove.rpc(q.id)
	# Put somewhere else in the middle of it.
	me().teleport(_on(C.x - 3.0, C.y))
	await wait(0.4)
	await tap("reel")
	await wait(0.3)
	me().teleport(Vector3(0, Scenery.DECK, -50))
	await wait(0.4)
	check(snow.sleds.trays.is_empty() and me().global_position.z < -48.0, "somebody who is put somewhere else stays there")
	# In summer it's only a tray.
	_winter()
	Clock.now += 14 * Clock.DAY
	world.seasons._tick()
	me().teleport(_top(0, 0))
	await wait(0.3)
	await tap("reel")
	await wait(0.2)
	check(snow.sleds.on(1) == null, "no snow, no ride")


func _saves() -> void:
	_stands(50, _top(0, 2.5), {"ears": 3, "nose": true, "hat": ["beanie", 3, "Clover"], "names": ["Hazel", "Clover"]})
	var id: int = await _roll_one(_top(-5, 0), -PI / 2, 1.2)
	check(snow.balls[id].by == 1, "saved while somebody pushes one")
	world.save_world()
	Net.leave()
	await wait(0.4)
	check(snow.balls.is_empty() and snow.views.is_empty() and snow._mine == 0, "leaving takes it all away")
	Net.play_solo()
	await wait(0.6)
	_calm()
	check(snow.balls.size() == 2 and snow.balls.has(50) and snow.balls[50].ears == 3 and snow.balls[50].hat == ["beanie", 3, "Clover"] and snow.balls[50].names == ["Hazel", "Clover"], "and it all stands there again")
	check(snow.balls[id].by == 0 and snow._mine == 0 and not me().sitting, "the ball lies where it was, nobody's paws on it")
	check(snow._keep[50].hat == Pets.owner_token(1), "it still knows whose hat that is")
	var next: int = await _roll_one(_top(-5, 3), -PI / 2, 0.4)
	check(next > id, "the next one has a number of its own")


# ------------------------------------------------------------------ the barrel

func _barrel(at := Vector3.INF, yaw := 0.0) -> Base.Piece:
	return _put(Sauna.KIND, at if at.is_finite() else _on(8.6, -22.0, 0.0), yaw)


func _sauna() -> void:
	var sauna := world.outings.sauna
	check(Pieces.LIST.has(Sauna.KIND) and Ideas.for_piece(Sauna.KIND) == "sauna", "there's an idea for it")
	check(Cabin.allowed(Sauna.KIND) == Sauna.ABOARD, "and it stays ashore: %s" % Cabin.allowed(Sauna.KIND))
	# How hot it is only depends on the clock.
	var d := {"heat": 0.0, "lit": 100.0, "until": 260.0}
	check(Sauna.heat(d, 100.0) == 0.0 and Sauna.heat(d, 126.0) > 0.6 and Sauna.heat(d, 200.0) > 0.95 and Sauna.heat(d, 260.0) > Sauna.heat(d, 345.0) and Sauna.heat(d, 900.0) < 0.01, "it warms up, stays hot and cools down")
	check(Sauna.heat({"heat": NAN, "lit": "x", "until": INF}) < 1.01 and Sauna.burns_for({"until": 1e12, "lit": 0.0}, 5.0) <= Sauna.FUEL_MOST, "nonsense from a file does no harm")
	# Set up by hand: on the beach, on a deck over the sea.
	_pack({"plank": 60, "stone": 30, "copper": 9, "glass": 4, "wood": 12})
	Save.tools = ["rod", "hammer", "can"]
	me().teleport(_on(8.6, -17.0))
	await wait(0.3)
	var at := _on(8.6, -21.6, 0.0)
	var why := b.build(Sauna.KIND, Vector3i.ZERO, 0, at, 0.0)
	await wait(0.3)
	var mine: Array = b.pieces.values().filter(func(x: Base.Piece) -> bool: return x.kind == Sauna.KIND)
	check(why.is_empty() and mine.size() == 1, "it can be built on the beach %s" % why)
	if mine.is_empty():
		return
	var p: Base.Piece = mine[0]
	# In through the door on our own feet.
	me().teleport(Sauna.door(p, 1.4) + Vector3.UP * 0.4)
	await wait(0.4)
	face(p.pos + Vector3.UP * 1.0)
	press("forward")
	await wait(1.5)
	press("forward", false)
	await wait(0.2)
	var inside := (me().global_position - p.pos).rotated(Vector3.UP, -p.yaw)
	check(absf(inside.x) < 0.5 and inside.z < SaunaLooks.FRONT - 0.3 and inside.y > 0.15, "you can walk in: %s" % inside)
	me().teleport(Sauna.door(p, 1.2) + Vector3.UP * 0.4)
	await wait(0.4)
	face(p.pos + Vector3(0, 1.0, 0.4))
	me().pick(7)
	await wait(0.3)
	check(me().hands.prompt == "Barrel sauna, cold, no fire. It wants wood in the stove\nE  Sit down", "cold it says: %s" % me().hands.prompt.replace("\n", " / "))
	me().hold_item("wood")
	await wait(0.3)
	check("LMB  Put wood in the stove" in me().hands.prompt, "with wood: %s" % me().hands.prompt.get_slice("\n", 1))
	for n in 3:
		await tap("reel")
		await wait(0.4)
	check(Sauna.burns_for(p.data) > 230.0 and Save.count("wood") == 9, "three logs burn for %d s" % roundi(Sauna.burns_for(p.data)))
	for n in 5:
		if "LMB" in me().hands.prompt or not Controls.block():   # there the same click sits down once it's full
			await tap("reel")
		await wait(0.4)
	check(Save.count("wood") == 6 and "The stove is full" in me().hands.prompt, "and when it's full it takes no more, %d logs left" % Save.count("wood"))
	# Water on cold stones does nothing.
	me().can_water = 3
	me().can_salt = true
	me().hold("can")
	await wait(0.3)
	check("The stones aren't hot enough yet" in me().hands.prompt, "too early for water: %s" % me().hands.prompt.get_slice("\n", 1))
	Clock.now += 60.0
	await wait(0.6)
	check("LMB  Pour water on the stones" in me().hands.prompt and "hot" in me().hands.prompt, "a minute later: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await wait(2.2)
	check(me().can_water == 2 and Sauna.steam(p.data) > 0.8 and "steam" in me().hands.prompt, "sea water will do, one splash from the can")
	# Sit down.
	Save.buffs.erase("warm")
	await tap("interact")
	await wait(0.5)
	check(me().sitting and sauna.piece_of(1) == p.id, "in we go")
	check(me().global_position.distance_to(p.pos) < 1.6, "on the bench: %s" % (me().global_position - p.pos))
	check(me().hands.prompt.ends_with("E  Get up"), "from in there: %s" % me().hands.prompt.replace("\n", " / "))
	await wait(4.0)
	var one := sauna.rosy(1)
	check(one > 0.05 and Save.buffs.get("warm", 0.0) > 5.0, "cheeks get red (%.2f) and it warms (%d s)" % [one, roundi(Save.buffs.get("warm", 0.0))])
	sauna._glow_is.rpc(1, 0.96, Clock.now, true)
	await wait(2.6)
	check(sauna.rosy(1) > 0.99 and "Warm right through. Now the sea" in noted and "into the sea" in me().hands.prompt, "warm right through: %s" % me().hands.prompt.get_slice("\n", 1))
	check(Save.buffs.warm > Sauna.WARM_IN - 10.0 and Save.buffs.warm <= Sauna.WARM_IN + 1.0, "%d s of warmth from sitting there" % roundi(Save.buffs.warm))
	await tap("interact")
	await wait(0.5)
	check(not me().sitting and sauna.piece_of(1) == 0 and me().global_position.distance_to(Sauna.door(p)) < 0.8, "up, and out in front of the door")
	me().teleport(Vector3(8.6, -0.6, -36.0))
	await wait(1.4)
	check(me().swimming and Save.buffs.warm > Sauna.WARM_SEA - 8.0, "then the sea: warm for %d s" % roundi(Save.buffs.warm))
	check(noted.any(func(line: String) -> bool: return line.begins_with("Brr")), "%s" % [noted.slice(-1)])
	Save.buffs.warm = 100.0
	me().teleport(_on(8.6, -26.0))
	await wait(0.6)
	me().teleport(Vector3(8.6, -0.6, -36.0))
	await wait(0.8)
	check(Save.buffs.warm < 101.0, "once is once")
	# Taken down with somebody in it, and what comes back.
	me().teleport(Sauna.door(p, 1.2) + Vector3.UP * 0.4)
	await wait(0.4)
	sauna._ask_sit.rpc_id(1, p.id, 2)
	await wait(0.5)
	var before := Save.count("wood")
	b._request_remove.rpc_id(1, p.id)
	await wait(1.2)
	check(not me().sitting and sauna.seats.is_empty(), "taken down round you, you stand there")
	check(Save.count("plank") == 60 and Save.count("wood") > before, "and everything comes back, with the wood that hadn't burned: %d" % (Save.count("wood") - before))
	# On a deck over the water: the way out is a jump.
	for x in 3:
		for z in 3:
			b._add.rpc(b._next_id, "floor", Vector3i(4 + x, 0, -14 + z), 0, Vector3.ZERO, 0.0, {}, false)
	await wait(0.3)
	var over := Pieces.center(Vector3i(5, 0, -13))
	me().teleport(over + Vector3(3.0, 0.1, 0.0))
	await wait(0.4)
	why = b.build(Sauna.KIND, Vector3i.ZERO, 0, over, PI)
	await wait(0.4)
	mine = b.pieces.values().filter(func(x: Base.Piece) -> bool: return x.kind == Sauna.KIND)
	check(why.is_empty() and mine.size() == 1, "on a deck over the sea too %s" % why)


func _guests() -> void:
	# A neighbour with a room, a warm barrel, and an afternoon.
	world.neighbours.set_process(true)
	var village := world.neighbours
	_winter(0.40)
	var p := _barrel(_on(8.6, -21.6, 0.0))
	p.data.merge({"heat": 0.9, "lit": Clock.now, "until": Clock.now + 400.0}, true)
	village.layout_changed()
	village.rooms.index()
	var home := village.walk.stand(NeighbourRoom.cell_at(_on(-6.0, -20.0)))
	village.homes[5] = {"who": NeighbourPeople.PEOPLE.keys()[0], "mat": 0, "at": home, "plan": NeighbourPose.still(home, NeighbourPose.WAIT), "phase": "", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "layout": village._layout, "welcome": ""}
	village.publish(5)
	village.set_process(false)
	check(world.outings.invite(5, "visit", home), "a warm one with room in it tempts them")
	check(world.outings.keeps(5) and not world.outings.invite(5, "visit", home), "once a day")
	me().teleport(Sauna.door(p, 2.0) + Vector3.UP * 0.4)
	check(await until(func() -> bool: return NeighbourPose.finished(village.homes[5].plan), 60.0), "they walk there")
	await wait(1.0)
	var actor: NeighbourActor = village.actors.get(5)
	var spot := world.outings.sauna._spot(p, 0).origin
	check(NeighbourPose.read(village.homes[5].plan).job == NeighbourPose.SIT and actor != null and actor.position.distance_to(spot) < 0.15 and actor.critter.sitting, "and sit down on a bench: %.2f m off" % (actor.position.distance_to(spot) if actor != null else 99.0))
	await wait(3.0)
	check(world.outings.sauna.rosy(-5) > 0.03, "their cheeks get red too")
	# Three more, but one place stays free.
	var row: Array = world.outings.sauna.seats[p.id].duplicate()
	row[1] = -6
	row[2] = -7
	world.outings.sauna.seats[p.id] = row
	village.homes[8] = village.homes[5].duplicate(true)
	check(not world.outings.invite(8, "visit", home), "the last place is kept for you")
	village.homes.erase(8)
	row = row.duplicate()
	row[1] = 0
	row[2] = 0
	world.outings.sauna._seats_are.rpc(p.id, row)
	world.outings.sauna._guests[5].until = Clock.now
	check(await until(func() -> bool: return not world.outings.keeps(5), 20.0), "after a while they've had enough and go")
	check(world.outings.sauna.seats.is_empty() and NeighbourPose.read(village.homes[5].plan).at.distance_to(Sauna.door(p)) < 3.0, "out through the door")
	p.data["until"] = Clock.now - 300.0
	p.data["lit"] = Clock.now - 600.0
	world.outings.sauna._said.clear()
	check(not world.outings.invite(5, "visit", home), "nobody comes to a cold one")


# ------------------------------------------------------------------ down the rope

## A place where a rope can go from the hill to somewhere low, clear of palms: [up, down].
func _free_line() -> Array:
	var zips := world.outings.zips
	var seen := {}
	# From the hill to the pier, as anybody would.
	for x: float in [4.0, 6.0, 2.0, 8.0, 0.0, 10.0]:
		for z: float in [-2.0, -3.0, -1.0, -4.0]:
			for far: float in [-44.0, -38.0, -50.0]:
				var up := _on(x, z, 0.0)
				var low := Vector3(0.0, Scenery.DECK, far)
				var why := zips.why_not(up, low, [])
				if why.is_empty():
					return [up, low]
				seen[why] = int(seen.get(why, 0)) + 1
	print("  no way for a rope: %s" % [seen])
	return []


func _posts() -> Array:
	return b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == ZipLines.KIND)


func _zip() -> void:
	var zips := world.outings.zips
	check(Ideas.for_piece(ZipLines.KIND) == "zip" and Cabin.allowed(ZipLines.KIND) == ZipLines.ABOARD, "there's an idea for it, and it stays ashore")
	# The shape of a ride.
	var c := ZipCourse.between(Vector3(0, 1.4, -50), Vector3(0, 13.0, 0))
	check(c.from.y > c.to.y and c.way.z < -0.99, "whichever end you set first, it goes from the higher one down")
	check(c.why_shape().is_empty() and c.seconds() > 5.0 and c.seconds() < 12.0, "from the hill to the pier: %.1f s for %d m" % [c.seconds(), roundi(c.long)])
	var top := 0.0
	var last := c.reached(0.0)
	var smooth := true
	for i in 200:
		var t := c.seconds() * i / 199.0
		top = maxf(top, c.pace(t))
		smooth = smooth and c.reached(t) >= last and c.reached(t) - last < 0.9
		last = c.reached(t)
	check(top > 7.0 and top <= ZipCourse.FASTEST + 0.1 and smooth, "as fast as %.1f m/s, without a jerk" % top)
	check(c.pace(c.seconds() - 0.15) < 3.0, "and slow at the end: %.1f m/s" % c.pace(c.seconds() - 0.15))
	check("Too flat" in ZipCourse.between(Vector3.ZERO, Vector3(20, 0.3, 0)).why_shape(), "too flat it says so")
	check("Too far" in ZipCourse.between(Vector3.ZERO, Vector3(120, 20, 0)).why_shape(), "too far: %s" % ZipCourse.between(Vector3.ZERO, Vector3(120, 20, 0)).why_shape())
	check("Too steep" in ZipCourse.between(Vector3.ZERO, Vector3(10, 14, 0)).why_shape() and "apart" in ZipCourse.between(Vector3.ZERO, Vector3(3, 1, 0)).why_shape(), "too steep and too close as well")
	check("hill" in zips.why_not(_on(-16, 5, 0.0), _on(17, 5, 0.0) + Vector3.UP * 3.0, []).to_lower(), "not through the hill: %s" % zips.why_not(_on(-16, 5, 0.0), _on(17, 5, 0.0) + Vector3.UP * 3.0, []))
	# Set it with the hammer.
	var line := _free_line()
	check(line.size() == 2, "there's a way down the hill for a rope")
	if line.is_empty():
		return
	_pack({"wood": 30, "rope": 12})
	Save.tools = ["rod", "hammer"]
	me().teleport(line[0] + (line[0] - line[1] as Vector3).slide(Vector3.UP).normalized() * 2.4 + Vector3.UP * 0.6)
	await wait(0.4)
	me().hold("hammer")
	me().hands.builder.choose(ZipLines.KIND)
	face(line[0])
	await wait(0.6)
	check(me().hands.prompt.begins_with("LMB  Set the first post"), "with the hammer: %s" % me().hands.prompt)
	await tap("reel")
	await wait(0.6)
	check(_posts().size() == 1 and zips._from == _posts()[0].id, "the first one stands, and the rope is in your paws")
	check("Now the other post, lower down" in noted, "it says what's next")
	var a: Base.Piece = _posts()[0]
	# Right beside it is too near.
	var beside := (line[1] - line[0] as Vector3).slide(Vector3.UP).normalized().cross(Vector3.UP)
	me().teleport(_on(line[0].x + beside.x * 2.6, line[0].z + beside.z * 2.6, 0.5))
	await wait(0.4)
	face(_on(line[0].x + beside.x * 5.0, line[0].z + beside.z * 5.0, 0.0))
	await wait(0.5)
	check(me().hands.prompt.begins_with("A bit further apart"), "right beside it: %s" % me().hands.prompt)
	await tap("reel")
	await wait(0.3)
	check(_posts().size() == 1, "and it isn't set there")
	me().teleport(line[1] + (line[1] - a.pos as Vector3).slide(Vector3.UP).normalized() * 2.4 + Vector3.UP * 0.5)
	await wait(0.5)
	face(line[1])
	await wait(0.6)
	check(me().hands.prompt.begins_with("LMB  Set the other post, "), "down here: %s" % me().hands.prompt)
	await tap("reel")
	check(await until(func() -> bool: return _posts().size() == 2 and zips.course(a) != null, 4.0), "the second one, and the rope ties itself")
	if zips.course(a) == null:
		return
	var low := zips.lower(a)
	check(Save.count("wood") == 20 and Save.count("rope") == 8 and zips._from == 0, "ten pieces of wood and four ropes went into it")
	# Down.
	me().pick(6)
	me().teleport(a.pos + zips.course(a).way * -1.3 + Vector3.UP * 0.3)
	await wait(0.4)
	face(a.pos + Vector3.UP * 1.2)
	await wait(0.4)
	check(me().hands.prompt.begins_with("E  Hang on\nZip line, "), "at the upper post: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.4)
	check(zips.riders.has(1) and me().hands.prompt == "W  Off you go", "hanging there: %s" % me().hands.prompt)
	var waits := me().global_position
	await wait(0.5)
	check(me().global_position.distance_to(waits) < 0.01, "and it waits for the push")
	press("forward")
	await wait(0.15)
	press("forward", false)
	var course := zips.course(a)
	var most := 0.0
	var off := 0.0
	var was := me().global_position
	var inside := ""
	while zips.riders.has(1):
		await get_tree().physics_frame
		var now := me().global_position
		if zips.riders.has(1):
			most = maxf(most, now.distance_to(was) / get_physics_process_delta_time())
			off = maxf(off, absf((now - course.from).dot(course.side)))
			if me().test_move(me().global_transform.translated(Vector3.UP * 0.1), Vector3.ZERO):
				inside = str(now)
		was = now
	check(most > 5.0 and off < 0.05, "down it goes at %.1f m/s, straight along the rope" % most)
	check(inside.is_empty(), "through nothing on the way %s" % inside)
	check(me().global_position.distance_to(low.pos) < 4.5, "to the other post: %.1f m from it" % me().global_position.distance_to(low.pos))
	await wait(1.0)
	check(me().is_on_floor() and int(Save.tally.get("zipped", 0)) == 1, "back on our feet")
	face(low.pos + Vector3.UP * 1.0)
	me().teleport(low.pos + course.way * 1.6 + Vector3.UP * 0.3)
	await wait(0.3)
	face(low.pos + Vector3.UP * 1.2)
	await wait(0.3)
	check("The end of the zip line" in me().hands.prompt, "from below it says: %s" % me().hands.prompt)
	# Letting go half way.
	zips._ask_hang.rpc_id(1, a.id)
	await wait(0.1)
	check(not zips.riders.has(1), "nobody hangs on from down here")
	me().teleport(a.pos + course.way * -1.3 + Vector3.UP * 0.3)
	await wait(0.4)
	zips._ask_hang.rpc_id(1, a.id)
	await wait(0.2)
	zips._ask_go.rpc_id(1)
	await wait(1.6)
	await tap("up")
	await wait(0.1)
	check(not zips.riders.has(1) and me().velocity.length() > 2.0, "Space lets go, with some of the speed")
	await wait(1.4)
	# Something built in its way.
	var mid := course.rope(course.long * 0.5)
	var ground := _on(mid.x, mid.z, 0.0)
	b._add.rpc(b._next_id, "chest", Vector3i.ZERO, 0, course.feet(course.long * 0.5) + Vector3.UP * 0.3, 0.0, {}, false)
	await wait(0.4)
	check(zips.in_the_way(a) == "The chest", "a chest in its way: %s" % zips.in_the_way(a))
	me().teleport(a.pos + course.way * -1.3 + Vector3.UP * 0.3)
	await wait(0.4)
	face(a.pos + Vector3.UP * 1.2)
	await wait(0.4)
	check(me().hands.prompt == "The chest is in the way", "and it says so: %s" % me().hands.prompt)
	zips._ask_hang.rpc_id(1, a.id)
	await wait(0.2)
	check(not zips.riders.has(1), "nobody goes then")
	for p: Base.Piece in b.pieces.values():
		if p.kind == "chest":
			b._remove.rpc(p.id)
	await wait(0.3)
	check(zips.in_the_way(a).is_empty() and ground.y < mid.y, "take it away and it's fine again")
	# Taken down while somebody flies.
	zips._ask_hang.rpc_id(1, a.id)
	await wait(0.2)
	zips._ask_go.rpc_id(1)
	await wait(1.0)
	b._remove.rpc(low.id)
	await wait(0.5)
	check(not zips.riders.has(1) and zips.course(a) == null, "the other post goes, and so does the rope")
	await wait(1.0)
	me().teleport(a.pos + Vector3(1.4, 0.4, 0))
	await wait(0.4)
	face(a.pos + Vector3.UP * 1.2)
	await wait(0.3)
	check("no rope yet" in me().hands.prompt, "the lonely one says: %s" % me().hands.prompt)
	# Saved with the base.
	b._add.rpc(b._next_id, ZipLines.KIND, Vector3i.ZERO, 0, line[1], 0.0, {}, false)
	zips._ask_tie.rpc_id(1, a.id, b._next_id - 1)
	await wait(0.3)
	var before := zips.course(a) != null
	if not before:
		print("  %s" % zips.why_not(a.pos, line[1], [a.id, b._next_id - 1]), b.pieces.get(b._next_id - 1))
	world.save_world()
	Net.leave()
	await wait(0.4)
	Net.play_solo()
	await wait(0.6)
	_calm()
	check(before and _posts().any(func(p: Base.Piece) -> bool: return zips.course(p) != null), "and it hangs there again after a break")


func _zip_folk() -> void:
	world.neighbours.set_process(false)
	var zips := world.outings.zips
	var village := world.neighbours
	var line := _free_line()
	if line.is_empty():
		check(false, "a way for a rope")
		return
	var a := _put(ZipLines.KIND, line[0])
	var q := _put(ZipLines.KIND, line[1])
	a.data["zip_to"] = q.id
	village.layout_changed()
	village.rooms.index()
	var c := zips.course(a)
	var from := village.walk.stand(NeighbourRoom.cell_at(a.pos - c.way * 2.0))
	var to := village.walk.stand(NeighbourRoom.cell_at(q.pos + c.way * 6.0))
	if not to.is_finite():
		to = village.walk.stand(NeighbourRoom.cell_at(q.pos + c.side * 6.0))
	var plan := zips.shortcut(from, to, NeighbourPose.WAIT, 0, Vector3.FORWARD)
	if plan.is_empty():
		print("  from %s to %s, up %s, land %s, long %.1f" % [from, to, village.walk.stand(NeighbourRoom.cell_at(a.pos - c.way * 1.1)), village.walk.stand(NeighbourRoom.cell_at(c.feet(c.long - ZipCourse.STOP))), c.long])
	check(not plan.is_empty(), "somebody who wants to go down takes the rope")
	check(zips.shortcut(to, from, NeighbourPose.WAIT, 0, Vector3.FORWARD).is_empty(), "nobody goes up on it")
	if plan.is_empty():
		return
	village.homes[5] = {"who": NeighbourPeople.PEOPLE.keys()[0], "mat": 0, "at": from, "plan": plan, "phase": "", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "", "layout": village._layout, "welcome": ""}
	village.publish(5)
	me().teleport(a.pos + Vector3(2.0, 0.5, 1.0))
	check(await until(func() -> bool: return ZipLines.flies(village.homes[5].plan), 40.0), "they walk up to it")
	await wait(0.7 + c.seconds() * 0.5)
	var actor: NeighbourActor = village.actors.get(5)
	var where := NeighbourPose.read(village.homes[5].plan).at as Vector3
	check(actor != null and absf((where - c.from).dot(c.side)) < 0.1 and where.y > world.terrain.height(where.x, where.z) + 0.2, "and hang on it")
	check(await until(func() -> bool: return NeighbourPose.finished(village.homes[5].plan), 40.0), "then they walk on")
	check((NeighbourPose.read(village.homes[5].plan).at as Vector3).distance_to(to) < 0.5, "to where they wanted to go")


## A server with nobody at it: no eyes, no paws, but the same world.
func _server() -> void:
	check(world.me == null and Net.dedicated, "a server without anybody at it")
	_winter()
	await wait(0.4)
	var there := _top(4, 1)
	_friend(2, there)
	check(snow.lies(_top(0, 0)), "it knows where there's snow")
	var row := Snow._new_row(5, _on(-3.0, 2.0, 0.0), 0.2, 0)
	snow.balls[5] = row
	snow._keep[5] = {"makers": [], "hat": "", "neck": "", "way": Vector2.ZERO}
	snow._let_be(row)
	check(await until(func() -> bool: return not row.rolls, 25.0) and row.at.y < 8.0 and row.r > 0.22, "a ball rolls down the hill and grows: %.2f" % row.r)
	var from := _top(0, 0) + Vector3.UP * 1.2
	check(snow.land(3, from, Snow.aimed(from, there + Vector3.UP * 0.9)).what == Snow.HIT_PLAYER, "and it sees whom a snowball hits")
	snow.throw(-10, from, Snow.aimed(from, there))
	var p := _barrel()
	p.data.merge({"heat": 0.9, "lit": Clock.now, "until": Clock.now + 300.0}, true)
	world.players[2].net_position = world.outings.sauna._spot(p, 1).origin
	world.outings.sauna._seats_are.rpc(p.id, [0, 2, 0, 0])
	await wait(3.0)
	check(world.outings.sauna.rosy(2) > 0.05, "red cheeks in the barrel: %.2f" % world.outings.sauna.rosy(2))
	var line := _free_line()
	if line.size() == 2:
		var a := _put(ZipLines.KIND, line[0])
		a.data["zip_to"] = _put(ZipLines.KIND, line[1]).id
		var zips := world.outings.zips
		zips._hangs.rpc(2, a.id, Clock.now, 0)
		await wait(1.0)
		check(zips.riders.has(2) and zips._along(2) > 1.5, "somebody on the rope")
		check(await until(func() -> bool: return not zips.riders.has(2), 20.0), "and off it at the end")
	check(world.save_world(), "it saves")
	check(snow.fx._crumbs.multimesh == null and world.outings.sauna._made.is_empty() and world.outings.zips._ropes.is_empty() and snow._flying.is_empty(), "nothing is drawn here")
	_spring(0.5, 3)
	check(await until(func() -> bool: return snow.balls.is_empty(), 3.0), "and in spring it's all gone")


# ------------------------------------------------------------------ two of them

func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "max_players": 4}).is_empty(), "the world opens")
	await wait(0.4)
	_calm()
	open_test_ideas()
	world.neighbours.set_process(false)
	_winter()
	me().teleport(_top(0, 0))
	_stands(70, _top(3, 2), {"ears": 1, "names": ["Hazel"]})
	if not await until(func() -> bool: return world.players.size() == 2, 60.0):
		check(false, "a friend joins")
		return
	var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	await _host_snow(guest)
	await _host_sauna()
	await _host_zip()
	_mark("host_done")
	await _until_mark("guest_done", 60.0)


func _host_snow(guest: Player) -> void:
	await _until_mark("has_snow")
	check(snow.paws.get(guest.id, 0) == Snow.HANDFULS, "Moss has snow in her paws")
	me().teleport(_top(0, 3.0))
	await wait(0.4)
	_mark("throw_at_me")
	check(await until(func() -> bool: return snow.fx._dabs.has(me()._critter) or DisplayServer.get_name() == "headless" and not snow._flying.is_empty(), 10.0), "one of hers flies")
	Settings.now.snowballs = 0
	await wait(0.6)
	_mark("not_me")
	await _until_mark("rolled")
	var ball: Dictionary = snow.balls.values().filter(func(r: Dictionary) -> bool: return int(r.by) == guest.id)[0] if snow.balls.values().any(func(r: Dictionary) -> bool: return int(r.by) == guest.id) else {}
	check(not ball.is_empty() and float(ball.r) > 0.2, "she rolls a ball, and it's %.2f big here" % float(ball.get("r", 0.0)))
	_mark("rolled_seen")
	await _until_mark("tricks")
	await wait(0.6)
	check(snow.balls.size() <= 3 and snow.balls.values().all(func(r: Dictionary) -> bool: return (r.at as Vector3).distance_to(_top(0, 0)) < 40.0 and float(r.r) <= Snow.MOST_R), "her tricks change nothing: %d balls" % snow.balls.size())
	check(snow.balls[70].hat.is_empty() and snow.balls.has(70), "nobody else takes it apart or lends it what they don't wear")
	_mark("tricks_seen")
	# Down the hill together.
	_pack({SnowThings.TRAY: 1})
	me().teleport(_top(-4, -3))
	me().yaw = PI / 2
	me().pitch = -0.2
	me().hold_item(SnowThings.TRAY)
	await wait(0.5)
	await tap("reel")
	await wait(0.4)
	check(snow.sleds.on(1) != null, "Hazel sits on her tray")
	_mark("sit_behind")
	check(await until(func() -> bool: return snow.sleds.on(guest.id) != null and snow.sleds.on(guest.id).back == guest.id, 15.0), "Moss sits down behind her")
	_mark("ride")
	press("forward")
	var far := 0.0
	var from := me().global_position
	for i in 420:
		await get_tree().physics_frame
		var t := snow.sleds.on(1)
		if t != null and i > 60:
			far = maxf(far, guest.net_position.distance_to(me().global_position))
		if i > 90:
			press("forward", false)
	check(from.y - me().global_position.y > 4.0, "down they go: %.1f m" % (from.y - me().global_position.y))
	check(far < 4.0, "and stay together: %.2f m apart at most, as the packets come in" % far)
	_mark("rode")
	await tap("interact")
	await wait(0.4)
	check(snow.sleds.trays.is_empty() and not me().sitting, "up again")
	# She leaves with her paws on a ball and a scarf on the animal.
	await _until_mark("leaving")
	check(snow.balls[70].neck.size() == 3 and snow.balls[70].neck[2] == "Moss", "it wears Moss's scarf")
	await until(func() -> bool: return world.players.size() == 1, 20.0)
	await wait(0.5)
	check(snow.balls.values().all(func(r: Dictionary) -> bool: return int(r.by) == 0), "she's gone and the ball she pushed lies there")
	_mark("come_back")
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "she comes back")
	await _until_mark("back_seen")
	_spring(0.95)
	world.clock.send_to(world.players.keys().filter(func(id: int) -> bool: return id != 1)[0])
	await _until_mark("scarf", 30.0)
	check(snow.balls.get(70, {}).get("neck", []).is_empty(), "when it has melted she takes her scarf")
	_winter()
	world.clock.send_to(world.players.keys().filter(func(id: int) -> bool: return id != 1)[0])


func _join() -> bool:
	for i in 24:
		if Net.join("127.0.0.1:%d" % coop_port(PORT)) == "" and await until(func() -> bool: return Net.active and world.players.size() == 2 and me() != null, 5.0):
			_calm()
			return true
		await wait(0.5)
	check(false, "she gets in")
	return false


func _guest() -> void:
	Save.player_name = "Moss"
	Save.owned.append("beanie")
	await wait(1.2)
	if not await _join():
		return
	await _guest_snow()
	await _guest_sauna()
	await _guest_zip()
	_mark("guest_done")
	await _until_mark("host_done", 60.0)


## Picks up snow, and first any flower that's in the way.
func _grab() -> bool:
	for i in 8:
		me().pitch = -0.85 - 0.03 * i
		if await until(func() -> bool: return me().hands.prompt == "E  Pick up snow", 0.7):
			await tap("interact")
			return await until(func() -> bool: return snow.has_snow(me().id), 4.0)
		await tap("interact")
	return false


func _guest_snow() -> void:
	check(await until(func() -> bool: return snow.balls.has(70) and SeasonSky.snow > 0.5, 10.0), "she sees what stands on the hill")
	check(snow.views.has(70) and snow.balls[70].names == ["Hazel"], "and who made it")
	me().teleport(_top(0, -1.0))
	await wait(0.8)
	me().yaw = 0.0                         # with her back to Hazel, or E is for a paw
	check(await _grab(), "she picks up snow")
	_mark("has_snow")
	await _until_mark("throw_at_me")
	await wait(0.4)
	var host: Player = world.players[1]
	face(host.global_position + Vector3.UP * 0.9)
	me().pitch += 0.06
	await wait(0.2)
	var landed: Array = []
	var catch_ := func() -> void:
		if not snow._flying.is_empty():
			landed.append(snow._flying[-1][5])
	await tap("reel")
	await until(func() -> bool:
		catch_.call()
		return not landed.is_empty(), 3.0)
	check(landed.has(Snow.HIT_PLAYER), "and hits Hazel %s" % [landed])
	await _until_mark("not_me")
	await wait(0.6)
	landed.clear()
	await until(func() -> bool: return snow._flying.is_empty(), 4.0)
	await tap("reel")
	await until(func() -> bool:
		catch_.call()
		return not landed.is_empty(), 3.0)
	check(landed.has(Snow.HIT_NOT_THEM), "Hazel has had enough, so the next one comes apart before her %s" % [landed])
	# A ball of her own.
	me().teleport(_top(-3, 1.0))
	me().yaw = -PI / 2
	me().pitch = -0.85
	await wait(0.6)
	if not snow.has_snow(me().id):
		await _grab()
	await until(func() -> bool: return me().hands.prompt == "E  Roll a big ball", 2.0)
	await tap("interact")
	check(await until(func() -> bool: return snow._mine != 0, 4.0), "she puts it down and pushes")
	press("forward")
	await wait(2.6)
	press("forward", false)
	await wait(0.4)
	var mine := snow._mine
	check(mine != 0 and float(snow.balls[mine].r) > 0.2, "it grows for her too: %.2f" % float(snow.balls.get(mine, {"r": 0.0}).r))
	_mark("rolled")
	await _until_mark("rolled_seen")
	await tap("interact")
	await until(func() -> bool: return snow._mine == 0, 4.0)
	# Tricks.
	_pack({"carrot": 1})
	snow._push.rpc_id(1, mine, _on(-200, -200))
	snow._push.rpc_id(1, 70, _top(0, 0))
	snow._ask_push.rpc_id(1, 70)
	snow._ask_scoop.rpc_id(1, Vector3(0, 1.4, -50))
	snow._ask_roll.rpc_id(1, _on(0, -28))
	snow._ask_throw.rpc_id(1, Vector3(NAN, 0, 0), 0.0, 0.0)
	snow._ask_stack.rpc_id(1, 70, mine)
	snow._ask_apart.rpc_id(1, 70)
	snow._ask_lend.rpc_id(1, 70, "hat")
	snow._ask_lend.rpc_id(1, 70, "shoes")
	snow._ask_back.rpc_id(1, 70, "hat")
	snow._ask_rest.rpc_id(1, 70)
	Save.take({"carrot": 1})
	snow._ask_add.rpc_id(1, 999, "nose")          # gone in the meantime
	check(await until(func() -> bool: return Save.count("carrot") == 1, 4.0), "a carrot for something that's gone comes back")
	_mark("tricks")
	await _until_mark("tricks_seen")
	check(snow.balls.has(70), "it still stands")
	# Behind Hazel on the tray.
	await _until_mark("sit_behind")
	await until(func() -> bool: return snow.sleds.on(1) != null, 5.0)
	me().teleport(world.players[1].global_position + Vector3(1.3, 0.3, 1.2))
	await wait(0.7)
	face(world.players[1].global_position + Vector3.UP * 0.35)
	await wait(0.4)
	if me().hands.prompt != "E  Sit behind Hazel":
		var t := snow.sleds.on(1)
		print("  tray at %s, pace %.2f, us %s, free %s" % [t.at if t != null else Vector3.INF, t.pace if t != null else -1.0, me().global_position, snow._free(me())])
	check(me().hands.prompt == "E  Sit behind Hazel", "she can sit behind her: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return snow.sleds.on(me().id) != null, 5.0), "and does")
	await _until_mark("ride")
	var worst := 0.0
	var top := 0.0
	for i in 360:
		await get_tree().physics_frame
		var t := snow.sleds.on(me().id)
		if t != null and t.at.is_finite():
			worst = maxf(worst, me().global_position.distance_to(t.at))
			top = maxf(top, t.pace)
	check(worst < 1.6 and top > 3.0, "she stays on it at %.1f m/s: %.2f m from its middle" % [top, worst])
	await _until_mark("rode")
	check(await until(func() -> bool: return not me().sitting and snow.sleds.trays.is_empty(), 6.0), "when Hazel gets up, so does she")
	# A scarf for the bear, then off with a ball in her paws.
	me().teleport((snow.balls[70].at as Vector3) + Vector3(0, 0.1, 2.0))
	await wait(0.6)
	me().pick(5)
	face((snow.balls[70].at as Vector3) + Vector3.UP * 0.8)
	await wait(0.4)
	await tap("interact")
	check(await until(func() -> bool: return not Save.look_of_me.wear.has("neck") and not (snow.balls[70].neck as Array).is_empty(), 4.0), "the bear has her scarf")
	me().teleport((snow.balls[mine].at as Vector3) + Vector3(0, 0.3, 1.3))
	await wait(0.6)
	face((snow.balls[mine].at as Vector3) + Vector3.UP * 0.25)
	await wait(0.3)
	await tap("interact")
	await until(func() -> bool: return snow._mine == mine, 4.0)
	_mark("leaving")
	await wait(1.0)
	Net.leave()
	await _until_mark("come_back")
	await wait(0.5)
	if not await _join():
		return
	check(await until(func() -> bool: return snow.balls.has(70) and snow.balls[70].neck.size() == 3, 10.0), "back again, and the bear still wears it")
	_mark("back_seen")
	check(await until(func() -> bool: return snow._melted >= SnowAnimal.FLAT, 15.0), "spring")
	me().teleport((snow.balls[70].at as Vector3) + Vector3(0, 0.1, 1.6))
	await wait(0.6)
	face((snow.balls[70].at as Vector3) + Vector3.UP * 0.05)
	await wait(0.4)
	check("your scarf" in me().hands.prompt, "her scarf lies there: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	check(await until(func() -> bool: return Save.look_of_me.wear.has("neck"), 5.0), "and is hers again")
	_mark("scarf")


func _guest_player() -> Player:
	for p: Player in world.players.values():
		if not p.local:
			return p
	return null


func _host_sauna() -> void:
	var sauna := world.outings.sauna
	var p := _barrel(_on(8.6, -21.6, 0.0))
	p.data.merge({"heat": 0.9, "lit": Clock.now, "until": Clock.now + 300.0}, true)
	b._tell(p)
	me().teleport(Sauna.door(p, 1.2) + Vector3.UP * 0.5)
	await wait(0.6)
	_mark("barrel")
	await _until_mark("at_the_door")
	# Both want the same place at the same moment.
	sauna._ask_sit.rpc_id(1, p.id, 0)
	check(await until(func() -> bool: return sauna.piece_of(_guest_player().id) == p.id and sauna.piece_of(1) == p.id, 15.0), "both sit in the barrel")
	var row: Array = sauna.seats.get(p.id, [])
	check(row.count(0) == 2 and row.count(1) == 1, "on places of their own: %s" % [row])
	check(await until(func() -> bool: return Sauna.steam(p.data) > 0.3, 15.0), "Moss pours water on the stones")
	check(await until(func() -> bool: return sauna.rosy(1) > 0.10 and sauna.rosy(_guest_player().id) > 0.10, 15.0), "red cheeks for both")
	await _until_mark("wood_back")
	sauna._glow_is.rpc(_guest_player().id, 1.0, Clock.now, true)
	_mark("rosy")
	await _until_mark("plunged")
	check(sauna.piece_of(_guest_player().id) == 0 and sauna.rosy(_guest_player().id) > 0.2, "Moss is out and in the sea, and still red")
	sauna._ask_up.rpc_id(1)
	await wait(0.5)
	check(not me().sitting and sauna.seats.is_empty(), "and Hazel gets up too")


func _host_zip() -> void:
	var zips := world.outings.zips
	var line := _free_line()
	check(line.size() == 2, "there's room for a rope")
	if line.is_empty():
		return
	var a := _put(ZipLines.KIND, line[0])
	var q := _put(ZipLines.KIND, line[1])
	a.data["zip_to"] = q.id
	b._tell(a)
	me().teleport(a.pos + zips.course(a).way * -1.3 + Vector3.UP * 0.4)
	await wait(0.6)
	zips._ask_hang.rpc_id(1, a.id)
	await wait(0.3)
	check(zips.riders.has(1), "Hazel hangs on")
	_mark("hangs")
	check(await until(func() -> bool: return zips.riders.size() == 2, 20.0), "Moss hangs on beside her")
	check(zips.riders[1].beside == -1 and zips.riders[_guest_player().id].beside == 1, "one on either side")
	await _until_mark("beside")
	_mark("go")
	await wait(0.4)
	press("forward")
	await wait(0.2)
	press("forward", false)
	var apart := 0.0
	while zips.riders.has(1):
		await get_tree().physics_frame
		if zips.riders.size() == 2:
			apart = maxf(apart, absf(zips._along(1) - zips._along(_guest_player().id)))
	check(apart < 0.01, "down together, %.3f m apart along the rope" % apart)
	await wait(0.8)
	check(me().global_position.distance_to(q.pos) < 5.0, "and they both arrive")
	_mark("down")
	await _until_mark("zip_tricks")
	await wait(0.6)
	check(zips.riders.is_empty() and a.data.zip_to == q.id, "tricks don't tie or cut ropes")


func _guest_sauna() -> void:
	var sauna := world.outings.sauna
	await _until_mark("barrel")
	check(await until(func() -> bool: return b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == Sauna.KIND), 8.0), "she sees the barrel")
	var p: Base.Piece = b.pieces.values().filter(func(x: Base.Piece) -> bool: return x.kind == Sauna.KIND)[0]
	_pack({"wood": 3})
	Save.tools = ["rod", "can"]
	me().teleport(Sauna.door(p, 1.4) + Vector3(0.5, 0.5, 0))
	await wait(1.0)
	check(Sauna.heat(p.data) > 0.8, "as hot for her as for Hazel: %.2f" % Sauna.heat(p.data))
	_mark("at_the_door")
	sauna._ask_sit.rpc_id(1, p.id, 0)
	check(await until(func() -> bool: return me().sitting and sauna.piece_of(me().id) == p.id, 8.0), "she has a place")
	await until(func() -> bool: return sauna.piece_of(1) == p.id, 8.0)
	me().hold("can")
	await wait(0.4)
	sauna._ask_pour.rpc_id(1, p.id)                 # the can is empty, and the host knows
	await wait(0.6)
	check(Sauna.steam(p.data) == 0.0, "no steam from an empty can")
	b.water.ask(0, "scoop", Vector3(0, -0.2, -36))         # too far away to fill it
	await wait(0.4)
	_mark("needs_water")
	await _fill(p)
	check(Sauna.steam(p.data) > 0.3, "with water there is")
	# Wood for something that isn't there comes back.
	Save.take({"wood": 1})
	sauna._ask_wood.rpc_id(1, 99999, "wood")
	check(await until(func() -> bool: return Save.count("wood") == 3, 5.0), "wood that has no stove comes back")
	sauna._ask_wood.rpc_id(1, p.id, "plank")
	_mark("wood_back")
	await _until_mark("rosy")
	check(await until(func() -> bool: return sauna.rosy(me().id) > 0.95, 8.0), "warm right through")
	await wait(0.7)
	check(float(Save.buffs.get("warm", 0.0)) > 200.0, "warm for %d s" % roundi(Save.buffs.get("warm", 0.0)))
	sauna._leave()
	await wait(0.6)
	me().teleport(Vector3(8.6, -0.6, -36.0))
	check(await until(func() -> bool: return float(Save.buffs.get("warm", 0.0)) > 800.0, 6.0), "then the sea: %d s" % roundi(Save.buffs.get("warm", 0.0)))
	_mark("plunged")


## Gets water out of the sea and comes back for it: she has to get up for that.
func _fill(p: Base.Piece) -> void:
	var sauna := world.outings.sauna
	sauna._leave()
	await wait(0.5)
	me().teleport(_on(8.6, -30.2))
	await wait(1.0)
	me().hold("can")
	await wait(0.4)
	b.water.ask(0, "scoop", Vector3(8.6, -0.1, -32.6))
	await until(func() -> bool: return me().can_water > 0, 5.0)
	check(me().can_water > 0, "a can of sea water: %d" % me().can_water)
	me().teleport(Sauna.door(p, 1.2) + Vector3.UP * 0.5)
	await wait(1.0)
	sauna._ask_sit.rpc_id(1, p.id, 0)
	await until(func() -> bool: return me().sitting, 5.0)
	sauna._ask_pour.rpc_id(1, p.id)
	await until(func() -> bool: return Sauna.steam(p.data) > 0.3, 6.0)


func _guest_zip() -> void:
	var zips := world.outings.zips
	await _until_mark("hangs")
	check(await until(func() -> bool: return zips.riders.has(1), 6.0), "she sees Hazel hang there")
	var a: Base.Piece = b.pieces.get(zips.riders[1].post) if zips.riders.has(1) else null
	if a == null:
		return
	var c := zips.course(a)
	check(c != null, "and the rope")
	me().teleport(a.pos + c.way * -1.0 + c.side * 1.2 + Vector3.UP * 0.4)
	await wait(1.0)
	face(world.players[1].global_position + Vector3.UP * 0.9)
	await wait(0.4)
	check(me().hands.prompt == "E  Hang on beside Hazel", "there's room beside her: %s" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return zips.riders.has(me().id), 6.0), "she hangs on")
	await wait(0.4)
	check(me().hands.prompt == "W  Off you go with Hazel", "%s" % me().hands.prompt)
	_mark("beside")
	await _until_mark("go")
	check(await until(func() -> bool: return zips.riders.has(me().id) and float(zips.riders[me().id].began) > 0.0, 8.0), "off they go")
	var far := 0.0
	var fast := 0.0
	while zips.riders.has(me().id):
		await get_tree().physics_frame
		if zips.riders.has(me().id) and zips.riders.has(1):
			fast = maxf(fast, zips._pace(me().id))
			far = maxf(far, absf(me().global_position.distance_to(world.players[1].global_position) - ZipLooks.APART * 2.0))
	check(fast > 5.0, "at %.1f m/s" % fast)
	check(far < 0.9, "Hazel is right beside her all the way: %.2f m off" % far)
	await _until_mark("down")
	# Tricks.
	zips._ask_hang.rpc_id(1, a.id)
	zips._ask_go.rpc_id(1)
	zips._ask_tie.rpc_id(1, a.id, a.id)
	zips._ask_tie.rpc_id(1, 99999, a.id)
	zips._ask_off.rpc_id(1)
	_mark("zip_tricks")
