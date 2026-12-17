extends "res://tests/base.gd"
## Mods, mod lists, voice quality and the menu pages. Run with tools/mods_test.sh,
## which puts up a little web server with good and bad mods on it.


func _ready() -> void:
	await start()
	b = world.base
	_codec()
	_garbage()
	await _shop()
	await _play()
	await _menu()
	finish()


func _codec() -> void:
	# Speech-like sound through the codec, then how much of it is left.
	var frame_in := PackedFloat32Array()
	var out := PackedFloat32Array()
	var state := [0, 0]
	var noise := 0.0
	var power := 0.0
	var t := 0.0
	var took := Time.get_ticks_usec()
	for f in 50:
		var frame := PackedFloat32Array()
		for i in Voice.FRAME:
			t += 1.0 / Voice.RATE
			var pitch := 140.0 + 30.0 * sin(t * 5.0)
			frame.append((sin(TAU * pitch * t) * 0.3 + sin(TAU * pitch * 3.0 * t) * 0.15 + sin(TAU * pitch * 7.0 * t) * 0.06) * (0.5 + 0.5 * sin(t * 11.0)))
		var back := Voice.unpack(Voice.pack(frame, state))
		for i in frame.size():
			power += frame[i] * frame[i]
			noise += (frame[i] - back[i].x) * (frame[i] - back[i].x)
	took = Time.get_ticks_usec() - took
	var db := 10.0 * log(power / noise) / log(10.0)
	check(db > 18.0, "voice comes through clearly, %.0f dB over the noise" % db)
	check(took < 400_000, "and costs %.1f%% of one core to send and hear" % (took / 2_000_000.0 * 100.0))
	check(Voice.unpack(PackedByteArray([1, 2])).is_empty() and Voice.unpack(PackedByteArray([0, 0, 255, 0, 255, 255])).size() == 4, "broken sound packets do no harm")


func _garbage() -> void:
	var list := ServerStatus.tidy_public({"servers": [{"name": "Public", "address": "203.0.113.5"}, {"name": "x".repeat(200), "address": "fish.example.com:9894"}, {"name": "evil", "address": "a b; rm"}, {"address": "203.0.113.6"}, 7, null]})
	check(list.size() == 2 and list[0].address == "203.0.113.5" and list[1].name.length() == 40 and ServerStatus.tidy_public([1]).is_empty() and ServerStatus.tidy_public(null).is_empty(), "the public list only lets real addresses in")
	check(Net.web_way("Fishing.r3dwolfie.com") == "wss://fishing.r3dwolfie.com/play" and Net.web_way("fish.example.com").is_empty() and Net.same_place("fishing.r3dwolfie.com:9894", "wss://fishing.r3dwolfie.com/play") and not Net.same_place("fish.example.com", "fishing.r3dwolfie.com"), "the website's name leads to the game")
	check(Net.valid_join_address("wss://fish.example.com/play") and Net.valid_join_address("ws://127.0.0.1:3142/play") and not Net.valid_join_address("wss://fish.example.com/play?a=b c") and not Net.valid_join_address("wss://"), "web addresses are checked too")
	var web_list := ServerStatus.tidy_public({"servers": [{"name": "Web", "address": "wss://fish.example.com/play", "direct": "203.0.113.9"}, {"name": "Odd", "address": "203.0.113.8", "direct": "a b"}]})
	check(web_list.size() == 2 and web_list[0].direct == "203.0.113.9" and not web_list[1].has("direct"), "a public server can have two doors")
	var near := ServerStatus.neighbours(["192.168.1.30", "fe80::1", "127.0.0.1", "100.66.1.2", "192.168.1.31", "10.0.0.7", "10.9.9.9"])
	check(near.size() == 506 and near.has("192.168.1.40") and near.has("10.0.0.1") and not near.has("192.168.1.30") and not near.has("10.9.9.1"), "asks the neighbours on two home networks, nobody else")
	var two: Array = []
	for at: Array in [["10.0.0.5:9894", "Bay"], ["192.168.1.5:9894", "Bay"], ["192.168.1.5:9894", "Bay"], ["192.168.1.9:9894", "Cove"]]:
		ServerStatus._note(two, {"address": at[0], "name": at[1], "card": {"name": at[1]}})
	check(two.size() == 2 and two[0].address == "192.168.1.5:9894" and two[1].name == "Cove", "one server on two networks is listed once, at home")
	var dir := Mods.folder.path_join("oops")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("mod.json"), FileAccess.WRITE)
	f.store_string('{\n"id": "oops",\n"name": "Oops"\n"version": "1"\n}')
	f.close()
	Mods.scan()
	check(Mods.broken.has("oops") and not Mods.found.has("oops") and Mods.broken.oops.contains("line 4"), "a mod with a missing comma says where: %s" % Mods.broken.get("oops", "nothing"))
	DirAccess.remove_absolute(dir.path_join("mod.json"))
	DirAccess.remove_absolute(dir)
	Mods.scan()
	check(Mods.broken.is_empty(), "and is quiet again once it's gone")
	for raw: Dictionary in [{}, {"id": 5}, {"id": "../../etc"}, {"id": "A B"}, {"id": ""}]:
		if not Mods.clean(raw).is_empty():
			check(false, "let in a mod called %s" % raw)
	var wild := Mods.clean({"id": "wild", "name": "x".repeat(5000), "needs": "nope", "items": {"ok": {"name": 7, "food": -99999, "model": "nope", "crop": ["x"]}, "BAD ID": {}, "also": "text"},
		"recipes": [{"at": "hand", "gives": "ok", "cost": {"plank": 1e30, "../x": 1}, "seconds": -5}, "junk", {"at": 1}], "fish": [{"id": "f", "depth": ["a", {}], "count": 1e12, "weight": [5, 1], "body": 99, "colors": "red"}, 4],
		"pieces": {"p": {"size": [1e9, -5, "z"], "cost": [], "slot": "volume", "model": [{"box": [1e9, 0, 0], "size": [1, 1, 1]}, {"blob": "x"}, 5, {"rod": [0, 0, 0], "to": [0, 0, 0]}], "tab": "Nowhere"}}, "rules": {"hunger": "lots", "evil": true, "scary": "yes"}, "crops": {"c": {"seconds": 0, "gives": {"ok": 3}}}})
	check(wild.name.length() <= 40 and wild.items.size() == 1 and wild.recipes.size() == 1 and wild.fish.size() == 1 and wild.fish[0].count <= 40 and wild.pieces.p.size.x <= 12.0 and not wild.rules.has("evil"), "a nonsense mod gets cut down to size")
	Mods.use([wild])
	Net.settings.mods = []
	check(ModModel.build(wild.pieces.p.model).get_surface_count() == 1 and FishMesh.get_mesh(7).get_surface_count() == 1 and Items.mesh_of("ok").get_surface_count() == 1, "and still draws")
	var again := Mods.from_host(str_to_var(var_to_str(Mods.for_guests())))
	check(again.size() == 1 and again[0].fish[0].top == wild.fish[0].top and again[0].pieces.p.size == wild.pieces.p.size and not again[0].has("path"), "survives the trip to a guest unchanged")
	Mods.use([])


func _shop() -> void:
	var url := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shop="):
			url = arg.trim_prefix("--shop=")
	var shop := ModShop.new()
	add_child(shop)
	var list := await shop.browse(url)
	check(list.get("mods", []).size() >= 6, "read a mod list: %s, %d mods" % [list.get("name", list.get("error", "")), list.get("mods", []).size()])
	var by_id := {}
	for m: Dictionary in list.get("mods", []):
		by_id[m.id] = m
	check(await shop.fetch(by_id.strawberry_bay) == "" and Mods.found.has("strawberry_bay"), "installed Strawberry Bay")
	check(await shop.fetch(by_id.party_server) == "" and Mods.found.party_server.server_code, "and Party Server, marked as having code")
	for bad: Array in [["wrong_sum", "checksum"], ["climber", "get out"], ["liar", "different mod"], ["not_zip", "zip"]]:
		var why := await shop.fetch(by_id[bad[0]])
		check(why.contains(bad[1]) and not Mods.found.has(bad[0]), "refused %s: %s" % [bad[0], why])
	check(not FileAccess.file_exists(Mods.folder.path_join("../escaped.json")) and not FileAccess.file_exists(Mods.folder.get_base_dir().path_join("escaped.json")), "nothing got out of the mods folder")
	check((await shop.browse(url + ".nope")).has("error") and (await shop.browse("file:///etc/passwd")).has("error"), "bad addresses just say so")
	check(DirAccess.get_files_at(Mods.folder).is_empty(), "no leftovers")


func _play() -> void:
	Save.mods_on = ["strawberry_bay"]
	Net.play_solo()
	open_test_ideas()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	check(Pieces.LIST.has("picnic_table") and Items.RECIPES.any(func(r: Dictionary) -> bool: return r.gives == "strawberry_cake"), "mod is on")
	check(world.shoal.fish.values().any(func(f: Shoal.Fish) -> bool: return FishDB.LIST[f.species].id == "berry_bream"), "its fish are in the sea")
	me().teleport(Vector3(0, 1.4, -45))
	stock({"plank": 20, "strawberry": 5, "coconut": 2})
	var table := await stand("picnic_table", Vector3(0.0, 1.3, -48.0))
	check(table != null, "its furniture stands")
	var bed := await stand("planter", Vector3(0.25, 1.3, -52.0))
	me().teleport(bed.pos + Vector3(0, 0.1, 1.3))
	await wait(0.22)
	me().hands.garden.order(bed, 4, "plant", "strawberry")
	await wait(0.22)
	for i in 5:
		bed.data.moisture = 0.60
		b._run(60.0, true)
	me().hands.garden.order(bed, 4, "pick")
	await wait(0.2)
	var berries := Save.count("strawberry")
	check(berries > 5, "its crop grows: %s" % Save.pack)
	bed.data.plots[1] = Garden.plant("strawberry", 2, 0.49, 0.32)

	var bream := FishDB.ids().find("berry_bream")
	Save.bag = [{"species": bream, "weight": 1.0, "value": 20}, {"species": 2, "weight": 5.0, "value": 30}]
	Save.log_book = {str(bream): {"count": 1, "best": 1.0}}
	Save.store()
	Net.leave()
	await wait(0.2)
	# Play without it, then with it again.
	Save.mods_on = []
	Save.load_file()
	Save.mods_on = []
	check(Save.bag.size() == 1 and int(Save.bag[0].species) == 2, "without the mod, its fish aren't mixed up with others")
	check(not Save.pack.has("strawberry") and Save.strangers.get("strawberry", 0) == berries, "strawberries wait aside")
	Net.play_solo()
	await wait(0.4)
	check(b.pieces.size() == 1 and b.strangers.size() == 1, "the table waits too, the planter is fine")
	check(is_equal_approx(b.pieces[bed.id].data.plots[1].grown, 0.49), "the strawberry keeps its age while the mod is away")
	Net.leave()
	await wait(0.2)
	Save.mods_on = ["strawberry_bay"]
	Net.play_solo()
	await wait(0.4)
	check(b.pieces.size() == 2 and b.strangers.is_empty(), "and it's back with the mod")
	check(b.pieces[bed.id].parts.garden_plants.has(1), "the strawberry wakes up with the mod")
	Net.leave()
	await wait(0.2)
	ModShop.remove("party_server")
	check(not Mods.found.has("party_server") and DirAccess.dir_exists_absolute(Mods.folder.path_join("strawberry_bay")), "removing one leaves the others")


func _menu() -> void:
	var menu: Menu = main.menu
	var sizes := {}
	var tall := PackedStringArray()
	Save.servers = [{"address": "127.0.0.1:1", "name": "A very long server name that goes on and on and never really stops"}]
	for page: Array in [["title", menu._title], ["play", menu._play], ["servers", menu._servers], ["mods", menu._mods], ["pause", menu._pause]]:
		page[1].call()
		await wait(0.3)
		var frame: Control = menu._root.get_child(0).get_child(0)
		sizes.get_or_add(frame.size, []).append(page[0])
		if frame.size.y > 640:
			tall.append("%s %s" % [page[0], frame.size])
	menu._tab = "Browse"
	menu._mods()
	await wait(0.3)
	sizes.get_or_add(menu._root.get_child(0).get_child(0).size, []).append("browse")
	check(sizes.size() == 1, "every menu page is the same size: %s" % [sizes.keys() if sizes.size() == 1 else sizes])
