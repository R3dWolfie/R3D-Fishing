extends Bot
## tools/test.sh character, or two copies with --role=host and --role=guest.

const PORT := 24631
var won: Array[String] = []


func _ready() -> void:
	var role := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	if role.is_empty():
		_old_save()
	await start()
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	else:
		await _solo()
	main.queue_free()
	await get_tree().process_frame
	finish()


func _old_save() -> void:
	var file := FileAccess.open(Save.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"color": 4, "money": 34, "log_book": {
		"0": {"count": 5, "best": 0.4}, "2": {"count": 3, "best": 6.4}}}))
	file.close()
	Save.load_file()
	check(Save.look_of_me.animal == "otter" and Save.look_of_me.fur == 4 and Save.color == 4, "old save becomes an otter in its old colour")
	check(Save.tally.caught == 8 and Save.tally.kinds == 2 and Save.tally.kilos == 6.4 and Save.tally["caught:grumpfish"] == 3, "old fish book fills all catch tallies")
	var clean := Wardrobe.tidy({"animal": "bad", "fur": 900, "mark": "bad", "eyes": NAN, "wear": {
		"hat": ["cap", -12], "top": ["scarf", 0], "feet": "boots", "back": ["cape", INF]}})
	check(clean.fur == Wardrobe.COLORS.size() - 1 and clean.mark == Wardrobe.plain().mark and clean.eyes == 6 and clean.wear == {"hat": ["cap", 0]}
		and Wardrobe.tidy(-3) == Wardrobe.plain() and Net._tidy_look({"character": 9, "charms": 7}).character == Wardrobe.plain(),
		"bad look values and mismatched clothing slots are tidied")


func _solo() -> void:
	Save.trophy_won.connect(func(id: String) -> void: won.append(id))
	var menu: Menu = main.menu
	var page := _open_character()
	var odd := Wardrobe.tidy({"animal": "fox", "ears": "wings", "tail": 4, "hair": ["bob"], "body": "ball", "voice": 99})
	check(odd.animal == "fox" and odd.ears == "own" and odd.tail == "own" and odd.hair == "own" and odd.body == "ball" and odd.voice == 3, "made-up shapes are ignored, real ones kept")
	page.select_tab("body")
	page._cards["ears:rabbit"].button.pressed.emit()
	page._cards["pattern:stars"].button.pressed.emit()
	page.select_tab("features")
	page._cards["eye_style:happy"].button.pressed.emit()
	page.select_tab("hair")
	page._paints.hair_color.pressed.emit()
	page._color(27)
	check(Save.look_of_me.ears == "rabbit" and Save.look_of_me.pattern == "stars" and Save.look_of_me.eye_style == "happy" and Save.look_of_me.hair_color == 27, "ears, markings, eyes and hair can be chosen and painted")
	page.select_tab("animal")
	page._cards.dragon.button.pressed.emit()
	check(Save.look_of_me.animal == "dragon" and Save.look_of_me.ears == "rabbit" and Save.look_of_me.mark == Wardrobe.ANIMALS.dragon.mark, "another animal keeps what you changed and brings its own colours")
	page.select_tab("voice")
	page._voice._high.value = 9
	check(Save.look_of_me.voice == 3, "the voice stays in its range")
	page.select_tab("animal")
	page._start_over()
	check(Save.look_of_me.ears == "own" and Save.look_of_me.wear == Wardrobe.plain().wear, "starting over keeps the clothes")
	for animal: String in Wardrobe.ANIMALS:
		for key: String in Wardrobe.SHAPES:
			for id: String in Wardrobe.SHAPES[key]:
				if animal in ["otter", "sheep"] or id == "own":
					var look := Wardrobe.of_animal(animal)
					look[key] = id
					page._model.dress(look)
	check(page._model._made.size() > 6, "every shape can be built")
	page._cards.otter.button.pressed.emit()
	var press_drag := InputEventMouseButton.new()
	press_drag.button_index = MOUSE_BUTTON_LEFT
	press_drag.pressed = true
	var angle := page._model.rotation.y
	page._turn(press_drag)
	var drag := InputEventMouseMotion.new()
	drag.relative.x = 30.0
	page._turn(drag)
	var turned := page._model.rotation.y
	press_drag.pressed = false
	page._turn(press_drag)
	await wait(0.2)
	check(not is_equal_approx(turned, angle) and is_equal_approx(page._model.rotation.y, turned), "dragging turns the model and holds it still after release")
	page.select_tab("hat")
	var initial := Save.look()
	page._cards.bucket_hat.button.mouse_entered.emit()
	check(page._model.look.wear.hat[0] == "bucket_hat" and Save.look() == initial, "pointing at locked clothes only changes the preview")
	page._cards.bucket_hat.button.mouse_exited.emit()
	check(not page._model.look.wear.has("hat"), "moving away restores the outfit")
	page._cards.bucket_hat.button.pressed.emit()
	check(not Save.can_wear("bucket_hat") and Save.look() == initial, "clicking locked clothes still can't wear them")
	menu._title()

	Net.play_solo()
	world.lurker.set_physics_process(false)
	Net.set_rule("free_building", true)
	Net.set_rule("free_ideas", true)
	var nightbloom := FishDB.ids().find("nightbloom")
	world.shoal._caught(-1, nightbloom, 2.0)
	world.shoal._caught(-1, nightbloom, 2.2)
	world.shoal._caught(-1, nightbloom, 2.5)
	check(Save.tally.caught == 11 and Save.tally["caught:nightbloom"] == 3 and Save.tally.kinds == 3, "landing fish counts each catch and each kind once")
	check(won.count("first_ten") == 1 and Save.can_wear("bucket_hat") and Save.unseen_clothes.has("bucket_hat"), "first trophy fires once and unlocks a new hat")

	var earned := Save.bag_value()
	var cash := Save.money
	check(Save.sell_all() == earned and Save.sell_all() == 0 and Save.tally.sold == earned
		and Save.tally.money == cash + earned, "selling counts money earned and peak cash once")

	await _glad_faces()
	_names_over_hats()
	await _build_progress()
	await _explore_progress()
	await _from_inside()

	menu.open_pause()
	page = _open_character()
	var hats := Save.new_clothes("hat")
	check(hats.has("bucket_hat") and page._dots.hat.visible and page._dots.hat.text == str(hats.size())
		and page._dots.face.visible == not Save.new_clothes("face").is_empty(), "Character shows which clothes have something new")
	page.select_tab("hat")
	await wait(0.8)
	var marked := page._cards.keys().filter(func(id: String) -> bool: return page._cards[id].button.get_children().any(func(c: Node) -> bool: return c is Label and c.text == "New"))
	marked.sort()
	hats.sort()
	check(marked == hats and not Save.new_clothes("hat").has(marked[0]), "the new hats themselves are marked, and once in sight they aren't counted any more %s" % [marked])
	for id: String in hats:
		page._scroll.ensure_control_visible(page._cards[id].card)
		await wait(0.1)
	check(Save.new_clothes("hat").is_empty() and not page._dots.hat.visible, "and when all have been, the tab's own mark is gone")
	page._cards.bucket_hat.button.pressed.emit()
	check(Save.look_of_me.wear.hat[0] == "bucket_hat", "clicking the earned hat wears it")
	page.select_tab("top")
	Save.money = Wardrobe.CLOTHES.hoodie.price - 1
	page._cards.hoodie.button.pressed.emit()
	page._color(1)
	check(page._buy.disabled and not Save.buy_clothes("hoodie", 1) and Save.money == Wardrobe.CLOTHES.hoodie.price - 1 and not Save.look().character.wear.has("top"),
		"trying on or dyeing unaffordable clothes spends and saves nothing")
	Save.money = Wardrobe.CLOTHES.hoodie.price
	Save.touch()
	page._buy.pressed.emit()
	check(Save.money == 0 and Save.owned.count("hoodie") == 1 and Save.look_of_me.wear.top == ["hoodie", 1]
		and not Save.buy_clothes("hoodie", 1), "buying charges once and wears the selected colour")
	page._cards.big_hoodie.button.pressed.emit()
	menu._pause()
	check(Save.look().character.wear.top == ["hoodie", 1], "leaving the page drops the fitting")

	page = _open_character()
	await _layout(page)
	page._surprise()
	var legal := true
	for worn: Array in Save.look_of_me.wear.values():
		legal = legal and Save.can_wear(worn[0])
	check(legal, "Surprise me only wears available clothes")
	menu.close()
	Net.leave()
	_pack_and_reload()


## Whatever somebody wears, their name is clear of it.
func _names_over_hats() -> void:
	var c := Critter.new()
	world.add_child(c)
	c.set_process(false)
	var hidden: Array[String] = []
	var most := 0.0
	for animal: String in Wardrobe.ANIMALS:
		for hat: String in [""] + Wardrobe.CLOTHES.keys().filter(func(id: String) -> bool: return Wardrobe.CLOTHES[id].slot == "hat"):
			var look := Wardrobe.of_animal(animal)
			look.wear = {"hat": [hat, 1]} if hat else {}
			c.dress(look)
			var top := 0.0
			for mesh in c._made:
				top = maxf(top, (mesh.global_transform * mesh.get_aabb()).end.y)
			most = maxf(most, top)
			if c.name_spot(c.global_position + Vector3(0, 1.3, 2), 0.0).y + c.global_position.y < top - 0.01:
				hidden.append("%s %s" % [animal, hat])
	c.queue_free()
	check(hidden.is_empty() and most > 2.0, "every name goes over every hat, the tallest is %.2f m up %s" % [most, hidden.slice(0, 6)])


## Everybody can beam, in anything they wear, and looks like before afterwards.
func _glad_faces() -> void:
	var glasses := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "face")
	var hats := Wardrobe.CLOTHES.keys().filter(func(c: String) -> bool: return Wardrobe.CLOTHES[c].slot == "hat")
	var bad: Array[String] = []
	var c := Critter.new()
	world.add_child(c)
	c.set_process(false)
	var n := 0
	for animal: String in Wardrobe.ANIMALS:
		for style: String in Wardrobe.SHAPES.eye_style:
			var look := Wardrobe.of_animal(animal)
			look.eye_style = style
			look.mouth = Wardrobe.SHAPES.mouth.keys()[n % Wardrobe.SHAPES.mouth.size()]
			look.wear = {"face": [glasses[n % glasses.size()], n % 12], "hat": [hats[n % hats.size()], n % 9]}
			n += 1
			c.dress(look)
			c._process(0.02)
			c._blink = 3.0
			var arms := [c._arms[0].scale, c._arms[1].rotation.z]
			var moods := CritterMoods.of(c)
			moods.laugh(0.5)
			moods.fall = 1.0
			for i in 20:
				c._blink = 3.0
				c._process(0.02)
			var beams: bool = moods.joy() == 1.0 and not c._eyes.visible and moods._face.visible and moods._smile.visible and moods._smile.scale.y > 0.7 and moods.paws_up() > 0.9
			moods.fall = 0.0
			for i in 90:
				c._blink = 3.0
				c._quiet = 0.0                  # no yawns in between
				c._process(0.02)
			var plain: bool = c._eyes.visible and not moods._face.visible and is_equal_approx(c._eyes.scale.y, 1.0) and c._arms[0].scale.is_equal_approx(arms[0]) and absf(c._arms[1].rotation.z - arms[1]) < 0.3 and c._body.scale.distance_to(Vector3.ONE * Critter.SCALE) < 0.06 \
				and c.head.rotation.length() < 0.001
			if not beams or not plain:
				bad.append("%s %s %s" % [animal, style, "after" if beams else "beaming"])
	check(bad.is_empty(), "%d faces beam and go back to what they were %s" % [n, bad.slice(0, 6)])
	var inks: Array[Color] = []
	for fur: int in [7, 6]:                    # white and charcoal
		var look := Wardrobe.of_animal("cat")
		look.fur = fur
		c.dress(look)
		inks.append(CritterMoods._ink(c, c.fig.on_head(0.42, -0.04, 0.004).origin))
	# Dark glasses on a light face are not dark fur.
	var fox := Wardrobe.of_animal("fox")
	fox.wear = {"face": ["round_glasses", 6]}
	c.dress(fox)
	inks.append(CritterMoods._ink(c, c.fig.on_head(0.42, -0.04, 0.004).origin))
	check(inks[2].get_luminance() < 0.2 and inks[0].get_luminance() < 0.2 and inks[1].get_luminance() > 0.7, "shut eyes are dark on light fur, whatever the glasses, and light on dark fur %s" % [inks])
	c.queue_free()


func _build_progress() -> void:
	var base := world.base
	var deck := Vector3(0, Scenery.DECK, -51)
	me().teleport(deck + Vector3(0.0, 0.05, 1.5))
	var planter_err := base.build("planter", Vector3i.ZERO, 0, deck, 0.0)
	check(planter_err.is_empty() and not base.pieces.is_empty(), "placed a planter through the builder")
	if planter_err.is_empty() and not base.pieces.is_empty():
		var planter: Base.Piece = base.pieces.values()[-1]
		Save.give({"seed_tomato": 2})
		me().hands.garden.order(planter, 4, "plant", "seed_tomato")
		me().hands.garden.order(planter, 4, "plant", "seed_tomato")
		check(Save.tally.get("planted", 0) == 1 and Save.count("seed_tomato") == 1, "only a successful crop counts and uses a seed")
	Save.give({"sapling_palm": 1})
	for i in 60:
		var at := Vector3(cos(i * 0.21) * 25.0, 0, sin(i * 0.21) * 25.0)
		at.y = world.terrain.height(at.x, at.z)
		if base.build("tree_palm", Vector3i.ZERO, 0, at, 0.0).is_empty():
			break
	check(Save.tally.get("planted", 0) == 2, "a tree counts even with free building and ideas")

	var why := base.build("castle", Vector3i.ZERO, Cute.bit(4), Vector3(0, Scenery.DECK, -54), 0.0)
	if why.is_empty():
		var castle: Base.Piece = base.pieces.values()[-1]
		var at := Vector3i(0, 1, 0)
		base.ask(castle.id, "mold", {"at": at, "shape": 0})
		base.ask(castle.id, "mold", {"at": at, "shape": 0})
		base.ask(castle.id, "scoop", {"at": at})
	check(why.is_empty() and Save.tally.get("castle", 0) == 2, "a castle start and one new shape count, failed molds and scoops don't")

	if base.build("aquarium", Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -57), 0.0).is_empty():
		var tank: Base.Piece = base.pieces.values()[-1]
		var caught: int = Save.tally.caught
		me().teleport(tank.pos + Vector3(0, 0.3, 1))
		Save.receive_fish(0, 0.2)
		base.display_fish(tank.id, "fish_in", Save.bag[-1])
		check(tank.data.fish.size() == 1, "the aquarium holds the donated fish")
		if not tank.data.fish.is_empty():
			base.ask(tank.id, "fish_out", {"fish_id": tank.data.fish[0].id})
		check(Save.tally.caught == caught and Save.bag.size() == 1, "fish taken back from a tank never count as catches")
	else:
		check(false, "placed a tank for the repeat catch test")
	var shelf := Vector3(15.0, world.terrain.height(15.0, -50.0), -50.0)
	if base.build("trap", Vector3i.ZERO, 0, shelf, 0.0).is_empty():
		var trap: Base.Piece = base.pieces.values()[-1]
		base._run(1800.0, true)
		var trapped: int = trap.data.fish.size()
		var caught: int = Save.tally.caught
		me().teleport(shelf + Vector3(0, 1.2, 1.0))
		base.ask(trap.id, "empty")
		base.ask(trap.id, "empty")
		check(trapped == Base.TRAP_ROOM and Save.tally.caught == caught + trapped, "new fish in a trap count once when emptied")
	else:
		check(false, "placed a fish trap for the catch test")
	await wait(0.1)


func _explore_progress() -> void:
	Clock.now = Clock.DAY - 0.02
	await wait(0.15)
	world.clock.sleep()
	world.clock._set_now.rpc(Clock.now + 0.1)
	check(Save.tally.get("days", 0) == 2, "dawn and sleeping count once each, clock sync doesn't count again")
	me().teleport(Vector3(100, -103, -50))
	me()._breathe(0.0)
	me().teleport(Scenery.SPAWN)
	me()._breathe(0.0)
	check(Save.tally.get("depth", 0) >= 100 and Save.trophies.has("deep"), "breathing records the deepest dive")
	for i in 4:
		# The host checks reach, so pick each piece up where it lies.
		me().teleport(world.goal._nodes[i].position - Vector3.UP * Player.EYE)
		world.goal.request_lens.rpc_id(1, i)
		world.goal.request_lens.rpc_id(1, i)
	me().teleport(Scenery.SPAWN)
	check(Save.tally.get("lens", 0) == 4 and won.count("lens") == 1, "the shared lens count comes from real pickups")
	var beast: Sealife.Beast = world.sealife.beasts.filter(func(b: Sealife.Beast) -> bool: return b.can_ride())[0]
	for i in 3:
		Save.receive_fish(0, 0.2)
	for i in 4:
		me().teleport(world.sealife.pose(beast, Clock.now).origin - Vector3.UP * Player.EYE)
		me().swimming = true
		world.feed_wild(beast)
		await wait(0.3)
	check(me().companion != null and Save.tally.get("friend", 0) == 1 and won.count("friend") == 1, "making friends counts once after the host accepts the gift")


## What you see of yourself: paws on what you hold, a body below, a shadow with ears.
func _from_inside() -> void:
	me().teleport(Scenery.SPAWN + Vector3.UP * 0.1)
	me().hold("rod")
	await wait(1.0)
	var paws: Paws = me()._paws
	var grip: Vector3 = me().view_rod.global_transform * Vector3(0, 0, 0.105)
	var paw := func(i: int) -> Vector3: return paws._arms[i].global_transform * Vector3(0, 0, -Paws.LONG * 1.06)
	check(paws._arms[1].visible and paw.call(1).distance_to(grip) < 0.03 and not paws._arms[0].visible, "one paw holds the rod, the other is down")
	check(me().camera.is_position_in_frustum(paw.call(1)), "and you can see it")
	check(me()._critter.visible and me()._critter.head.find_children("*", "MeshInstance3D", true, false).is_empty() and me()._critter._legs[0].get_child_count() > 0, "there's a body under you, without a head in the way")
	var shades: Array = me()._shadow.find_children("*", "MeshInstance3D", true, false)
	check(shades.size() > 8 and shades.all(func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY), "your shadow is all of you")
	me().line = Player.Line.FIGHT
	for i in 30:
		paws.reach(0.05, me(), me().view_rod, me()._view_tool)
	check(paws._arms[0].visible and paw.call(0).distance_to(me().view_rod.global_position) < 0.25, "the other one turns the reel")
	me().line = Player.Line.NONE
	var sleeve: int = paws._arms[1].mesh.get_faces().size()
	Save.owned.append("hoodie")
	var was := Save.look_of_me.duplicate(true)
	var look := was.duplicate(true)
	look.wear["top"] = ["hoodie", 4]
	Save.set_look(look)
	Net.show_look()
	await wait(0.2)
	check(paws._arms[1].mesh.get_faces().size() > sleeve and me()._critter.look.wear.top[0] == "hoodie" and me()._shadow.look.wear.top[0] == "hoodie", "a new hoodie has sleeves on your own paws too")
	Save.owned.erase("hoodie")
	Save.set_look(was)
	Net.show_look()
	me().teleport(Vector3(0, -4.0, -80))
	await wait(1.0)
	check(me().swimming and not me()._critter.visible and paws._arms[0].visible and paws._arms[1].visible, "under water both paws swim")
	me().teleport(Scenery.SPAWN + Vector3.UP * 0.1)
	await wait(0.5)


func _layout(page: CharacterPage) -> void:
	var frame: Control = main.menu._root.get_child(0).get_child(0)
	var spill := PackedStringArray()
	for tab: String in ["animal", "body", "features", "hair", "voice"] + Wardrobe.SLOTS.keys():
		page.select_tab(tab)
		await wait(0.12)
		if frame.size != Menu.SIZE or not frame.get_global_rect().encloses(page.get_global_rect()):
			spill.append("%s frame %s, page %s" % [tab, frame.size, page.size])
		for info: Dictionary in page._cards.values():
			var card: Control = info.get("card", info.button)
			for line: Control in card.find_children("*", "Label", true, false):
				if line.visible and not card.get_global_rect().grow(1.0).encloses(line.get_global_rect()):
					spill.append("%s %s" % [tab, line.text])
		if page._list.size.x > page._scroll.size.x:
			spill.append("%s has horizontal overflow" % tab)
	check(spill.is_empty(), "all the tabs fit in 900 x 600 %s" % [spill])


func _pack_and_reload() -> void:
	var home_money := Save.money
	var old_catches: int = Save.tally.caught
	Save.lend({"money": 120, "fish_ids": FishDB.ids(), "log_book": {"1": {"count": 200, "best": 44}}})
	check(Save.money == 120 and Save.owned.has("hoodie") and Save.tally.caught == old_catches, "a lent pack keeps the same wardrobe and lifetime tallies")
	Save.add_fish(FishDB.ids().find("echo"), 42.0)
	check(Save.buy_clothes("jeans", 13) and Save.money == 120 - Wardrobe.CLOTHES.jeans.price, "buying uses the lent pack's money")
	var what := Save.look_of_me.duplicate(true)
	Save.come_home()
	Save.store()
	check(Save.money == home_money and Save.look_of_me == what and Save.owned.has("jeans")
		and Save.tally.caught == old_catches + 1 and Save.tally.kilos == 42.0
		and Save.trophies.has("echo") and Save.trophies.has("big_one"), "coming home keeps the look, purchases and trophies")
	var fresh: Node = Save.get_script().new()
	fresh.path = Save.path
	var awarded: Array[String] = []
	fresh.trophy_won.connect(func(id: String) -> void: awarded.append(id))
	fresh.load_file()
	var same_tally: bool = fresh.tally.size() == Save.tally.size()
	for key: String in Save.tally:
		same_tally = same_tally and fresh.tally.has(key) and is_equal_approx(fresh.tally[key], Save.tally[key])
	check(fresh.look_of_me == what and fresh.owned == Save.owned and fresh.trophies == Save.trophies
		and same_tally and awarded.is_empty() and won.count("first_ten") == 1, "a new save instance reads the same wardrobe and tallies without awarding the trophy again")
	fresh.free()


func _page() -> CharacterPage:
	return main.menu._root.find_children("*", "CharacterPage", true, false)[0]


func _open_character() -> CharacterPage:
	for b: Button in main.menu._root.find_children("*", "Button", true, false):
		if b.text == "Character":
			b.pressed.emit()
			return _page()
	return null


func _set_animal(id: String, slot: String, piece: String) -> void:
	var look := CharacterPage.animal_look(id)
	look.wear[slot] = [piece, Wardrobe.CLOTHES[piece].dye]
	Save.set_look(look)


func _sees(peer: Player, animal: String, slot: String, piece: String) -> bool:
	if not is_instance_valid(peer):
		return false
	var look := peer._critter.look
	return look.animal == animal and look.wear.get(slot, [""])[0] == piece and Net.roster[peer.id].color == look.fur


func _other() -> Player:
	for peer: Player in world.players.values():
		if not peer.local:
			return peer
	return null


func _host() -> void:
	_set_animal("fox", "neck", "scarf")
	check(Net.host({"port": coop_port(PORT), "keep_packs": "server"}) == "", "host starts a world with server packs")
	Net.profile_folder = Save.path.get_base_dir()
	check(await until(func() -> bool: return _sees(_other(), "rabbit", "top", "tshirt"), 20.0), "host sees the guest's animal and shirt at spawn")
	var guest := _other()
	if guest == null:
		return
	var original := guest._critter
	Save.money = 100
	main.menu.open_pause()
	_open_character()
	_page()._cards.dragon.button.pressed.emit()
	_page().select_tab("hat")
	_page()._cards.cap.button.pressed.emit()
	_page()._buy.pressed.emit()
	check(await until(func() -> bool: return _sees(guest, "wolf", "feet", "boots"), 15.0), "host sees the guest's pause-screen changes")
	check(is_instance_valid(guest) and guest._critter == original, "the guest keeps the same player model node")
	if is_instance_valid(guest):
		var before := guest._critter.look
		Net.roster_changed.emit()
		check(is_same(guest._critter.look, before), "an unchanged roster leaves the model dressed as it was")
	world.clock.sleep()
	check(await until(func() -> bool: return _other() == null, 15.0), "guest leaves before joining again")
	check(await until(func() -> bool: return _sees(_other(), "wolf", "feet", "boots"), 15.0), "returning guest still wears the purchased boots")
	check(Save.tally.get("castle", 0) == 0, "the guest's castle does not count for the host")
	await until(func() -> bool: return _other() == null, 15.0)
	Net.leave()


func _guest() -> void:
	_set_animal("rabbit", "top", "tshirt")
	Save.money = 90
	await wait(1.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest connects")
	check(await until(func() -> bool: return Net.active and _sees(_other(), "fox", "neck", "scarf"), 15.0), "guest sees the host's animal and scarf on joining")
	if not Net.active:
		return
	check(Save.guest and Save.money == 0, "guest uses a server pack with its own money")
	check(await until(func() -> bool: return _sees(_other(), "dragon", "hat", "cap"), 15.0), "guest sees the host's pause-screen changes")
	for i in 3:
		Save.add_fish(2, 5.0)
	Save.sell_all()
	world.base.build("castle", Vector3i.ZERO, 0, Vector3(0, Scenery.DECK, -53), 0.0)
	main.menu.open_pause()
	_open_character()
	_page()._cards.wolf.button.pressed.emit()
	_page().select_tab("feet")
	_page()._cards.boots.button.pressed.emit()
	_page()._buy.pressed.emit()
	check(await until(func() -> bool: return Save.tally.get("days", 0) == 1 and Save.tally.get("castle", 0) == 1, 10.0), "sleep and accepted sand placement reach the guest once")
	Net.leave()
	check(Save.money == 90 and Save.owned.has("boots") and Save.tally.get("castle", 0) == 1, "guest brings purchased clothes and progress home")
	await wait(0.8)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and _sees(_other(), "dragon", "hat", "cap"), 15.0), "a later join receives the host's current outfit")
	check(Save.guest and Save.money > 0 and Save.money < 90 and Save.owned.has("boots"), "rejoining restores server cash and keeps personal clothes")
	Net.leave()
