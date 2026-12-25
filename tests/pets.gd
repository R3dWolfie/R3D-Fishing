extends Bot

const PORT := 24666
const SEA := Vector3(20, -4.1, -97)
const LAND := Vector3(0, 1.3, -51)

var pets: Pets
var _phase := 0
var _scene := ""


func _ready() -> void:
	await start()
	pets = world.pets
	world.base.said.connect(func(words: String) -> void: print("NOTE ", words))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--sync="):
			_scene = arg.trim_prefix("--sync=")
	if "--role=host" in OS.get_cmdline_user_args():
		await _host()
	elif "--role=guest" in OS.get_cmdline_user_args():
		await _guest()
	else:
		await _solo()
	finish()


func _ready_world() -> void:
	world.lurker.set_physics_process(false)
	world.base.animals.set_physics_process(false)
	world.sealife.set_physics_process(false)
	Net.set_rule("rain", 0)
	world.clock._set_now.rpc(Clock.DAY * 0.29)


func _home_rows(owned := true) -> Array:
	var duck := AnimalHome.fresh("duck_house")
	duck.pets = [AnimalHome.pet(-3.0, 39)]
	var otter := AnimalHome.fresh("otter_den")
	otter.pets = [AnimalHome.pet(-3.0, 44)]
	var aquarium := Cute.fresh_tank()
	aquarium.fish = [{"id": 1, "species": 1, "weight": 0.67}]
	var tank := {"species": 0, "weight": 0.20}
	if owned:
		for d: Dictionary in [duck, otter, aquarium, tank]:
			PetTarget.mark_home(d, 1)
	return [
		[1, "duck_house", Vector3i.ZERO, 0, LAND, 0.0, duck],
		[2, "otter_den", Vector3i.ZERO, 0, Vector3(3.1, 1.3, -51), 0.0, otter],
		[3, "aquarium", Vector3i.ZERO, 0, Vector3(-3.0, 1.3, -51), 0.0, aquarium],
		[4, "tank", Vector3i.ZERO, 0, Vector3(-5.2, 1.3, -51), 0.0, tank],
	]


func _sea_card(kind: String, span := 3.5) -> Vector3i:
	Save.companion = Companion.tidy({"kind": kind}) if kind == "turtle" 		else Companion.tidy({"kind": kind, "span": span, "look_seed": 423578})
	if me().companion == null:
		me().set_companion(Save.companion, SEA, Vector3.FORWARD)
	me().companion.set_physics_process(false)
	me().companion.position = SEA
	me().companion.heading = Vector3.FORWARD
	world.share_companion()
	return Vector3i(PetTarget.SEA, me().id, 0)


func _place_at(key: Vector3i, offset := Vector3(0, 0, 1.8)) -> void:
	var pet := PetTarget.read(world, key)
	if pet.is_empty():
		return
	var at := PetTarget.origin(pet)
	var feet := at + offset - Vector3.UP * Player.EYE
	if key.x != PetTarget.SEA and at.y >= 0.0:
		feet.y = maxf(feet.y, float(pet.piece.pos.y) + 0.09)
	me().teleport(feet)
	if key.x == PetTarget.SEA:
		me().swimming = true
	await get_tree().physics_frame
	face(at)


func _hold_nothing() -> void:
	Save.hotbar[Save.hot] = ""
	me()._take_up()


func _command(key: Vector3i, action: String, item := "", words := "") -> void:
	pets.request(key, action, item, words)
	await wait(0.26)


func _solo() -> void:
	_fit_every_hat()
	var legacy := FileAccess.open(World.world_path(Save.world_slot), FileAccess.WRITE)
	legacy.store_var({"version": World.SAVE_VERSION, "now": 94.0, "garden_recipes": true,
		"fish_ids": FishDB.ids(), "pieces": _home_rows(false), "gone": {},
		"goal": world.goal.save_state(), "ideas": ["ducks", "otter"]})
	legacy.close()
	Net.play_solo()
	await wait(0.3)
	_ready_world()
	var duck := Vector3i(PetTarget.HOME, 1, 39)
	var otter := Vector3i(PetTarget.HOME, 2, 44)
	var aquarium := Vector3i(PetTarget.GLASS, 3, 1)
	var tank := Vector3i(PetTarget.GLASS, 4, 0)
	check(Save.pet_care.get("hat", "") == "" and world.base.pieces[3].data.fish[0].id == 1, "loading an old world keeps its displayed fish and starts with no hat")
	for key: Vector3i in [duck, otter, aquarium, tank]:
		await _place_at(key, Vector3(0.0, 0.15, 1.68))
		await _pet_three(key)
		await _command(key, "name", "", "Pip")
		check(PetTarget.read(world, key).record.get("name", "") == "Pip", "name saved on %s" % PetTarget.read(world, key).kind)
	await _finger_at_glass(aquarium)
	get_window().content_scale_size = Vector2i(900, 600)
	await _place_at(duck, Vector3(0, 0.2, 1.6))
	_hold_nothing()
	face(PetTarget.origin(PetTarget.read(world, duck)))
	await tap("pick_piece")
	check(pets.choices == duck and pets._menu == ["follow", "hat", "name"], "right mouse opens the small duck choices")
	await get_tree().process_frame
	var dialog: IsleDialog = main.hud.find_child("IslandTalk", true, false)
	var box: PanelContainer = dialog._box
	check(box != null and box.size.x <= 900.0 and box.size.y <= 600.0
		and box.position.y >= 0.0, "pet choices fit within 900 by 600")
	pets.close()
	await wait(0.23)
	await _command(duck, "follow")
	check(world.base.pieces[1].data.duck_order == "follow", "duck can come along")
	await _command(duck, "stay")
	check(world.base.pieces[1].data.duck_order == "stay", "duck can go home")
	for kind: String in ["stingray", "turtle", "manta"]:
		var sea := _sea_card(kind, 14.0 if kind == "manta" else 1.8)
		await _place_at(sea, Vector3(0, 0.65, 1.5))
		await _pet_three(sea)
		if kind == "manta":
			_manta_zones()
		await _round_hat(sea, "pet_propeller")
	await _place_at(duck, Vector3(0.0, 0.3, 1.64))
	await _round_hat(duck, "pet_frog")
	await _place_at(aquarium, Vector3(0.0, 0.37, 1.59))
	await _round_hat(aquarium, "pet_crown")
	await _place_at(tank, Vector3(0.0, 0.35, 1.6))
	await _round_hat(tank, "pet_sleep")
	await _place_at(otter, Vector3(0.0, 0.4, 1.49))
	await _round_hat(otter, "pet_teapot")
	await _treat(otter)
	await _dives(Vector3i(PetTarget.SEA, 1, 0))
	await _otter_trip(otter)
	await _reload(duck, aquarium)
	await _hat_travels()


func _pet_three(key: Vector3i) -> void:
	var reactions := []
	for i in 3:
		await _command(key, "pet")
		var seen: Dictionary = pets._touched.get(key, {})
		reactions.append(seen.get("reaction", -1))
		await wait(0.28)
		Clock.now += 0.8
		if key.x == PetTarget.HOME or key.x == PetTarget.GLASS:
			face(PetTarget.origin(PetTarget.read(world, key)))
	check(reactions == [0, 1, 2], "%s answers petting three ways" % PetTarget.read(world, key).kind)


func _finger_at_glass(key: Vector3i) -> void:
	await _place_at(key, Vector3(0.0, 0.24, 1.43))
	_hold_nothing()
	var pet := PetTarget.read(world, key)
	var original := PetTarget.origin(pet)
	await wait(0.52)
	face(PetTarget.origin(pet))
	await tap("interact")
	await wait(0.28)
	var aimed: bool = me().hands.pets._finger == key
	var first: Dictionary = pets._touched.get(key, {})
	var finger: Vector3 = first.get("finger", Vector3.ZERO)
	var p: Base.Piece = pet.piece
	face(p.pos + Vector3(0.65, 0.95, 0.4))
	await wait(0.6)
	var after: Vector3 = pets._touched.get(key, {}).get("finger", Vector3.ZERO)
	check(aimed and finger.distance_squared_to(after) > 0.008 and PetTarget.origin(pet).distance_squared_to(original) > 0.0004,
		"E on the aquarium starts a fish following a moving paw at the glass")


func _manta_zones() -> void:
	var animal := me().companion
	var at := animal.global_position
	animal.heading = Vector3.FORWARD
	animal.bank = 0.0
	var back := PetTarget.sea_contact(animal, at + Vector3(0.0, 2.2, 0.39), Vector3.DOWN, at)
	var wing := PetTarget.sea_contact(animal, at + Vector3(5.7, 3.0, 0.44), Vector3.DOWN, at)
	var head := PetTarget.sea_contact(animal, at + Vector3(0.0, 2.2, -2.21), Vector3.DOWN, at)
	check(back.get("mount", false) and not wing.is_empty() and not wing.mount and not head.is_empty() and not head.mount,
		"a 14 m manta keeps a saddle and lets you pet its head and wing")


func _round_hat(key: Vector3i, hat: String) -> void:
	var old := Save.count(hat)
	Save.give({hat: 1})
	me().hold_item(hat)
	await _command(key, "dress", hat)
	var wore: bool = PetTarget.read(world, key).record.get("hat", "") == hat and Save.count(hat) == old
	await _command(key, "unhat")
	check(wore and PetTarget.read(world, key).record.get("hat", "").is_empty() and Save.count(hat) == old + 1,
		"%s wears and gives back one %s" % [PetTarget.read(world, key).kind, Items.name_of(hat)])


func _treat(key: Vector3i) -> void:
	Save.give({"treat": 2})
	me().hold_item("treat")
	var before: int = PetTarget.read(world, key).record.get("bond", 0)
	await _command(key, "feed", "treat")
	await _command(key, "feed", "treat")
	check(Save.count("treat") == 1 and PetTarget.read(world, key).record.bond == before + 8, "a treat grows friendship and a full pet refunds the second")
	Clock.now += Clock.DAY * 0.22
	Save._bag_fish(0, 0.21)
	me().hold_item("catch:sprat")
	var bag := Save.bag.size()
	await _command(key, "feed", "catch:sprat")
	check(Save.bag.size() == bag - 1 and PetTarget.read(world, key).record.bond == before + 12, "holding a small catch feeds it once")


func _dives(key: Vector3i) -> void:
	var animal := me().companion
	if animal == null:
		return
	world.clock._set_now.rpc((Clock.day() + 0.07) * Clock.DAY)
	for i in 4:
		animal.global_position = SEA
		animal.heading = Vector3.FORWARD
		await _place_at(key, Vector3(0, 0.8, 1.8))
		await _command(key, "hunt")
		var job := animal.trip
		check(not job.is_empty(), "trip %d starts in open water" % (i + 1))
		if job.is_empty():
			return
		if i == 0:
			var left := PetHunt.pose(world, job, float(job.start) + 3.0).origin
			check(left.distance_to(SEA) > 7.0 and float(job.time) >= 60.0 and float(job.time) <= 180.0, "manta actually swims away for one to three minutes")
			await _command(Vector3i.ZERO, "recall")
			check(animal.trip.get("recalled", false) and animal.trip.gift.is_empty(), "call turns a departing pet around")
			Clock.now = float(animal.trip.start) + float(animal.trip.time) + 0.4
			await wait(0.8)
			check(animal.trip.is_empty(), "recalled pet comes back without a find")
		else:
			Clock.now = float(job.start) + float(job.time) + 0.2
			await wait(0.1)
			await _place_at(key, Vector3(0, 0.8, 1.8))
			var earned: Dictionary = job.gift
			if i == 1 and earned.has("fish"):
				var f: Dictionary = earned.fish[0]
				var species := FishDB.ids().find(f.id)
				var size_: Vector2 = FishDB.get_species(species).weight
				check(float(f.weight) <= (size_.x + size_.y) * 0.5, "hunt catches a fish in the lower half of its sizes")
				while Save.fish_room() > 0:
					Save._bag_fish(0, 0.25)
				await _command(key, "take")
				check(animal.trip.get("gift", {}) == earned, "full tackle box leaves the find with the pet")
				Save.bag.clear()
			await _command(key, "take")
			check(animal.trip.is_empty(), "returned find transfers once")
	var token := Pets.owner_token(1)
	check(pets._days.get(token, {}).get(Clock.day(), 0) == 4, "host counts four trips on the same day")
	animal.global_position = SEA
	await _place_at(key, Vector3(0, 0.8, 1.8))
	await _command(key, "hunt")
	check(animal.trip.is_empty(), "day limit refuses a fifth trip")
	world.clock._set_now.rpc((Clock.day() + 0.1) * Clock.DAY)
	await _command(key, "hunt")
	check(not animal.trip.is_empty(), "next day opens up more trips")
	if not animal.trip.is_empty():
		await _command(Vector3i.ZERO, "recall")
		Clock.now = float(animal.trip.start) + float(animal.trip.time) + 1.0
		await wait(0.8)


func _otter_trip(key: Vector3i) -> void:
	var coast := SEA
	for x in range(4, 62, 2):
		for z in range(-54, -12, 2):
			var high := world.terrain.height(x, z)
			if high < 0.05 or high > 0.7:
				continue
			var at := Vector3(x, high + 0.05, z)
			if PetHunt.plan(world, "otter", at, 1.0, 12, 57).has("coast"):
				coast = at
				break
		if coast != SEA:
			break
	var p: Base.Piece = world.base.pieces[2]
	p.data.trail = AnimalMotion._trail(coast, coast, Clock.now, AnimalMotion.Mode.WAIT, 0, AnimalMotion.STEP)
	me().teleport(coast + Vector3(0, 0.13, 0.95))
	await get_tree().physics_frame
	var eye_ := me().eye()
	face(coast + Vector3.UP * 0.26)
	await _command(key, "hunt")
	var job: Dictionary = p.data.get("pet_hunt", {})
	check(job.has("coast") and not job.get("gift", {}).is_empty(), "otter takes a route from its den to water at %s, eye %s" % [str(coast), str(eye_)])
	if job.is_empty():
		return
	Clock.now = float(job.start) + float(job.time) + 0.1
	me().teleport(coast + Vector3(0, 0.13, 0.95))
	await get_tree().physics_frame
	await _command(key, "take")
	check(not p.data.has("pet_hunt"), "otter gives up its catch")


func _reload(duck: Vector3i, aquarium: Vector3i) -> void:
	await _place_at(duck, Vector3(0, 0.3, 1.73))
	Save.give({"pet_bow": 1})
	me().hold_item("pet_bow")
	await _command(duck, "dress", "pet_bow")
	world.save_world()
	Save.store()
	Net.leave()
	await wait(0.12)
	Net.play_solo()
	await wait(0.38)
	var remembered := PetTarget.read(world, duck)
	var fish := PetTarget.read(world, aquarium)
	check(remembered.record.get("name", "") == "Pip" and remembered.record.get("hat", "") == "pet_bow", "world reload keeps a named duck with its hat")
	check(fish.record.get("name", "") == "Pip" and int(fish.record.species) == 1, "world reload keeps the named aquarium fish")
	check(Save.profile().has("pet_care") and Save.companion.kind == "manta", "companion care is in the player's saved profile")


func _hat_travels() -> void:
	var original := Save.world_slot
	var ea := Vector3i(PetTarget.SEA, 1, 0)
	var animal := me().companion
	if animal == null:
		check(false, "a companion travels between worlds")
		return
	animal.set_physics_process(false)
	animal.global_position = SEA
	await _place_at(ea, Vector3(0.0, 0.8, 1.5))
	var number := Save.count("pet_party")
	Save.give({"pet_party": 1})
	me().hold_item("pet_party")
	await _command(ea, "dress", "pet_party")
	var wore: bool = me().companion.care.get("hat", "") == "pet_party" and Save.count("pet_party") == number
	Net.leave()
	Save.world_slot = 2 if original != 2 else 3
	await wait(0.12)
	Net.play_solo()
	if not await until(func() -> bool: return me() != null and me().companion != null, 4.0):
		check(false, "a companion travels between worlds")
		return
	var brought: bool = me().companion.care.get("hat", "") == "pet_party"
	me().companion.set_physics_process(false)
	me().companion.global_position = SEA
	await _place_at(ea, Vector3(0.0, 0.8, 1.5))
	await _command(ea, "unhat")
	Net.leave()
	Save.world_slot = original
	await wait(0.12)
	Net.play_solo()
	if not await until(func() -> bool: return me() != null and me().companion != null, 4.0):
		check(false, "a companion travels back to the first world")
		return
	await wait(0.15)
	check(wore and brought and me().companion.care.get("hat", "") == "" and Save.count("pet_party") == number + 1,
		"a companion wears the same single hat between worlds")


func _fit_every_hat() -> void:
	var counts := 0
	var failures: Array[String] = []
	var body := MeshInstance3D.new()
	var fits: Array = []
	for seed_: int in [0, 13, 297, 1417649, 19910131, 881078284]:
		for kind: String in ["manta", "stingray"]:
			var spans := [2.0, 2.7, 3.5, 6.3, 11.0, 14.0] if kind == "manta" else [0.6, 1.2, 2.7, 3.5]
			for wide: float in spans:
				var look := RayLook.saved(Companion.tidy({"kind": kind, "look_seed": seed_, "span": wide}))
				look.apply(body)
				fits.append([body.mesh, PetLooks.sea_hat(kind, look), "%s %s %s" % [kind, seed_, wide]])
	for kind: String in ["manta", "turtle"]:
		fits.append([Sealife.mesh_of(kind), PetLooks.sea_hat(kind, null), kind])
	for otter: bool in [false, true]:
		for young: bool in ([false] if otter else [false, true]):
			var k := MeshKit.new()
			if otter:
				AnimalModels.otter(k)
			else:
				AnimalModels.duck(k, 0, young)
			fits.append([k.commit(), PetLooks.land_hat(otter), "otter" if otter else ("duckling" if young else "duck")])
	for fish in FishDB.LIST.size():
		if FishDB.get_species(fish).has("legend"):
			continue                                   # the old ones go home again, they're nobody's pet
		fits.append([FishMesh.get_mesh(fish), PetLooks.fish_hat(fish), str(FishDB.get_species(fish).name)])
	for fit: Array in fits:
		var mount: Transform3D = fit[1]
		var top := _top(fit[0], mount.origin)
		for hat: String in PetCatalogue.HATS:
			var cap := PetHats.put(body, hat, mount.origin, mount.basis.x.length())
			var hem := cap.mesh.get_aabb().position.y * cap.scale.y + cap.position.y
			var fit_gap := (hem - top) / cap.scale.y
			if not is_finite(top) or fit_gap < -0.45 or fit_gap > 0.13:
				failures.append("%s %s %.3f" % [fit[2], hat, fit_gap])
			counts += 1
	body.free()
	check(failures.is_empty(), "%d hat and head fits touch the body %s" % [counts, failures.slice(0, 12)])


static func _top(model: Mesh, at: Vector3) -> float:
	var triangles := model.get_faces()
	var top := -INF
	for i in range(0, triangles.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(at + Vector3.UP * 3.0, Vector3.DOWN,
			triangles[i], triangles[i + 1], triangles[i + 2])
		if hit is Vector3:
			top = maxf(top, hit.y)
	return top


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "pet host starts")
	await wait(0.18)
	_ready_world()
	world.base.load_state(_home_rows())
	show_home()
	_mark("world")
	check(await until(func() -> bool: return _phase >= 1, 17.0), "guest completes friend interactions")
	var duck := Vector3i(PetTarget.HOME, 1, 39)
	var pet := PetTarget.read(world, duck)
	check(pets._touched.has(duck) and pet.record.get("hat", "") == "" and pet.record.name == "", "host accepts a friend's stroke and refuses dressing and renaming")
	check(await until(func() -> bool: return world.players.size() == 1, 13.0), "guest leaves during its hunt")
	var pending := {}
	for row: Dictionary in pets._companions.values():
		if not row.trip.is_empty():
			pending = row.trip
	check(not pending.is_empty() and not pending.gift.is_empty(), "host save retains an offline guest's job")
	if not pending.is_empty():
		world.clock._set_now.rpc(float(pending.start) + float(pending.time) + 0.5)
		world.save_world()
	_mark("return")
	check(await until(func() -> bool: return _phase >= 2, 17.0), "returning guest claims the same find")
	for row: Dictionary in pets._companions.values():
		check(row.trip.is_empty(), "guest's find gets removed once from the host")
	await wait(0.25)


func _guest() -> void:
	await until(func() -> bool: return _marked("world"), 10.0)
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest joins pet host")
	check(await until(func() -> bool: return world.base.pieces.has(4) and me() != null, 13.0), "guest gets the homes and fish")
	if me() == null or not world.base.pieces.has(4):
		return
	var duck := Vector3i(PetTarget.HOME, 1, 39)
	await _place_at(duck, Vector3(0, 0.35, 1.6))
	await wait(0.24)
	await tap("interact")
	await wait(0.4)
	check(pets._touched.has(duck), "guest E pets the host's duck")
	Save.give({"pet_bow": 1})
	me().hold_item("pet_bow")
	pets.request(duck, "dress", "pet_bow")
	var debit: Dictionary = Save.pet_payment.get(world.isles.world_id, {}).duplicate()
	await wait(0.51)
	if not debit.is_empty():
		pets.payments._pay.rpc_id(1, duck, "dress", "pet_bow", Vector3.ZERO, debit.seq, debit.ticket, -1.0)
	await wait(0.25)
	check(not debit.is_empty() and Save.pet_payment.is_empty() and Save.count("pet_bow") == 1 and PetTarget.read(world, duck).record.get("hat", "") == "", "refused dressing returns the guest's hat")
	await _command(duck, "name", "", "Nope")
	var sea := _sea_card("turtle")
	await _place_at(sea, Vector3(0, 0.9, 1.6))
	await wait(0.25)
	me().hold_item("pet_bow")
	await wait(0.2)
	await _command(sea, "dress", "pet_bow")
	check(me().companion.care.get("hat", "") == "pet_bow", "guest equips a hat on its own turtle")
	await _command(sea, "hunt")
	check(await until(func() -> bool: return not me().companion.trip.is_empty(), 3.0), "guest sends its own turtle hunting")
	_phase_seen.rpc_id(1, 1)
	await wait(0.35)
	Net.leave()
	check(await until(func() -> bool: return _marked("return"), 17.0), "host reaches the return time while the guest is gone")
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "guest rejoins")
	check(await until(func() -> bool: return me() != null and me().companion != null and not me().companion.trip.is_empty(), 12.0), "returning player gets its pending turtle find")
	if me() == null or me().companion == null or me().companion.trip.is_empty():
		return
	sea = Vector3i(PetTarget.SEA, me().id, 0)
	check(PetHunt.ready(me().companion.trip, Clock.now) and me().companion.care.get("hat", "") == "pet_bow", "turtle finishes the trip and keeps its hat while the owner is away")
	await _place_at(sea, Vector3(0, 0.8, 1.45))
	await wait(0.21)
	await _command(sea, "take")
	check(await until(func() -> bool: return me().companion.trip.is_empty(), 3.0), "guest can take the find")
	_phase_seen.rpc_id(1, 2)
	await wait(0.38)


func _mark(name_: String) -> void:
	var file := FileAccess.open(_scene.path_join(name_), FileAccess.WRITE)
	file.store_8(1)


func _marked(name_: String) -> bool:
	return FileAccess.file_exists(_scene.path_join(name_))


@rpc("any_peer", "reliable")
func _phase_seen(phase: int) -> void:
	_phase = maxi(_phase, phase)
