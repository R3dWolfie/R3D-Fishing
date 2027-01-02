extends Bot
## The Hazelnut, its branch, and the fittings every submarine shares: alone, then a host
## and a guest. Hazel hosts, Moss joins.

const PORT := 24731
const CELL := Vector3i(1, 0, -18)
const SEA := Vector3(22, 0, -86)

var yard: Shipyard
var nut: Ship
var branch: Base.Piece
var role := ""
var sync := ""
var heard: Array[String] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
		elif arg in ["--snug", "--roomy"]:
			role = arg.trim_prefix("--")
	await start()
	yard = world.shipyard
	yard.said.connect(func(words: String) -> void: heard.append(words))
	if role == "host":
		await _host()
	elif role == "guest":
		await _guest()
	elif role == "snug":
		_measure()
	elif role == "roomy":
		Net.play_solo()
		world.shoal.set_physics_process(false)
		await wait(0.3)
		_roomy()
	else:
		await _solo()
	Net.leave()
	await get_tree().process_frame
	finish()


## Looks at somebody else on board once everybody has been drawn for this frame.
var watched := 0
var leaned := 0.0
var off := 0.0


func _process(_delta: float) -> void:
	process_priority = 1000
	var rider: Player = world.players.get(watched) if watched > 0 and world != null else null
	if rider != null and nut != null and nut.rider(watched) >= 0 and nut.berth == Ship.Berth.FREE:
		leaned = maxf(leaned, absf(nut._body.rotation.z))
		off = maxf(off, _off(rider))


func _solo() -> void:
	Save.player_name = "Hazel"
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	world.lurker.set_physics_process(false)
	world.shoal.set_physics_process(false)
	await wait(0.3)
	_ideas()
	_data()
	_recipes()
	if not await _buy():
		return
	await _window()
	await _drive()
	await _leaps()
	await _riders()
	_roomy()
	await _whistle()
	await _fittings()
	await _by_paw()
	await _sparks()
	await _tools()
	await _echo()
	await _company()
	await _other_docks()
	await _saving()
	await _old_ships()


## Everybody there can be: each animal, each kind of ears, horns, hair and tail, each hat,
## and everything that goes on a back.
static func everybody() -> Dictionary:
	var out := {}
	for animal: String in Wardrobe.ANIMALS:
		out[animal] = Wardrobe.of_animal(animal)
	for key: String in ["ears", "horns", "hair", "tail", "body"]:
		for shape: String in Wardrobe.SHAPES[key]:
			var look := Wardrobe.of_animal("rabbit" if key == "body" else "cat")
			look[key] = shape
			out["%s %s" % [key, shape]] = look
	for id: String in Wardrobe.CLOTHES:
		var slot: String = Wardrobe.CLOTHES[id].slot
		if slot in ["hat", "back"]:
			for animal: String in ["cat", "rabbit", "dragon"]:
				var look := Wardrobe.of_animal(animal)
				look.wear = {slot: [id, 1]}
				out["%s %s" % [animal, id]] = look
	var most := Wardrobe.of_animal("rabbit")
	most.merge({"horns": "antlers", "tail": "squirrel", "body": "rounder", "wear": {"hat": ["witch_hat", 1], "back": ["moth_wings", 5]}}, true)
	out["everything at once"] = most
	return out


func _measure() -> void:
	for seat: Array in [[Ship.HAZELNUT, 0], [Ship.WALNUT, 0]]:
		var list: Array = []
		var began := Time.get_ticks_usec()
		var all := everybody()
		for who: String in all:
			var fit := SubSnug.fit(seat[0], seat[1], all[who])
			list.append([fit.size, who, fit])
		print("%s: %d looks, %.1f ms each" % [seat[0], list.size(), (Time.get_ticks_usec() - began) / 1000.0 / list.size()])
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for row: Array in list:
			print("  %.3f  %-24s low %.2f ears %.2f back %.2f tail %.2f" % [row[0], row[1], row[2].low, row[2].ears, row[2].back, row[2].tail])


func _ideas() -> void:
	var idea: Dictionary = Ideas.LIST.hazelnut
	check(int(idea.price) < int(Ideas.LIST.walnut.price) / 2 and not idea.has("needs"), "the Hazelnut's idea costs $%d and needs nothing first" % idea.price)
	check(world.base.why_not(ShipDock.HAZEL, CELL, 2) == "Idea: Hazelnut submarine, $95", "the branch waits for its idea")
	check(SubFittings.ORDER.size() <= 12, "%d fittings, each with one thing to say" % SubFittings.ORDER.size())
	for id: String in SubFittings.ORDER:
		check(SubFittings.sentence(id).length() < 36, "%s: %s" % [SubFittings.spec(id).name, SubFittings.sentence(id)])
	for id: String in ["fit_jar", "fit_echo", "fit_moss"]:
		check(not Ideas.for_recipe(id).is_empty(), "%s belongs to an idea" % id)
	for id: String in SubFittings.OLD:
		check(Ideas.for_recipe("fit_" + id).is_empty(), "%s needs no new idea" % id)


func _data() -> void:
	for id: String in SubFittings.ORDER:
		var item := SubFittings.item_of(id)
		var mesh := Items.mesh_of(item)
		check(Items.LIST.has(item) and mesh != null and mesh.get_aabb().get_longest_axis_size() > 0.4 and mesh.get_aabb().get_longest_axis_size() < 1.6, "%s has an item about one unit big (%.2f)" % [id, mesh.get_aabb().get_longest_axis_size()])
		check(SubFittings.of_item(item) == id and str(Items.LIST[item].about).length() < 130, "%s is known by its item" % id)
	for kind: String in Ship.KINDS:
		var spec: Dictionary = Ship.KINDS[kind]
		if kind == "tractor":
			continue                           # goes like a ship, but lives in a shed
		check(not (spec.berth as Array).is_empty() and (spec.berth as Array).all(func(d: String) -> bool: return ShipDock.is_dock(d)), "%s has a berth" % kind)
		if spec.dives:
			check(int(spec.sockets) > 0 and (spec.safe as Array).size() == 3 and spec.hull is Vector3 and int(spec.dry) <= (spec.seats as Array).size() and SubFittingModels.MOUNTS.has(kind), "%s has sockets, depths, a hull and places for fittings" % kind)
	check(int(Ship.KINDS.walnut.sockets) >= SubFittings.OLD.size(), "an old Walnut with everything keeps everything")


func _buy() -> bool:
	Net.set_rule("free_ideas", true)
	me().teleport(Vector3(0.67, 1.34, -54))
	Save.pack = Base.price(ShipDock.HAZEL, 0).duplicate()
	await wait(0.3)
	var why := world.base.build(ShipDock.HAZEL, CELL, 2, Vector3.ZERO, 0.0)
	await wait(0.3)
	branch = world.base.piece_in(Base.key(CELL, 1))
	check(why.is_empty() and branch != null and branch.kind == ShipDock.HAZEL and Save.pack.is_empty(), "paid for a hazel branch beside the pier (%s)" % why)
	if branch == null:
		return false
	# As a new player: walk up, look, press. Every press is counted.
	presses = 0
	Save.pack = {"plank": 10, "glass": 3, "copper": 3, "rope": 2}
	await _look_at(ShipDock.control_at(branch))
	check(me().hands.prompt == "E  Build the Hazelnut: 10 plank, 5 glass, 3 copper, 3 rope", "the branch says what E does and what it takes (%s)" % me().hands.prompt)
	var told: Array[String] = []
	me().angler.message.connect(func(words: String) -> void: told.append(words))
	await tap("interact")
	await wait(0.3)
	check(yard.moored(branch.id) == null and told.has("Still missing 2 glass, 1 rope"), "and what's still missing (%s)" % [told])
	Save.pack = Ship.KINDS.hazelnut.cost.duplicate()
	await _press("interact")
	await wait(0.3)
	nut = yard.moored(branch.id)
	check(nut != null and nut.kind == Ship.HAZELNUT and Save.pack.is_empty() and main.hud.panels.kind.is_empty(), "one press builds it, without a window")
	if nut == null:
		return false
	check(me().hands.prompt.begins_with("Hazelnut, "), "it counts down (%s)" % me().hands.prompt)
	check(await until(func() -> bool: return nut.berth == Ship.Berth.HELD, 11.0), "it's ready in ten seconds")
	await wait(0.2)
	check(heard.has("The Hazelnut is ready. Go and climb in"), "and says so")
	await _first_dive()
	var triangles := 0
	for node: Node in nut._body.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = (node as MeshInstance3D).mesh as ArrayMesh
		if mesh != null:
			triangles += mesh.surface_get_array_len(0) / 3
	check(triangles <= 18000, "the Hazelnut uses %d triangles" % triangles)
	check(is_equal_approx(nut.depth_limit(), 40.0) and nut.crew.size() == 2, "safe to 40 m, for one and a friend")
	return true


var presses := 0


func _press(key: String) -> void:
	presses += 1
	await tap(key)


func _look_at(at: Vector3) -> void:
	await wait(0.1)
	face(at)
	await wait(0.15)


## From the branch to the first dive, and home again, by looking and pressing only.
func _first_dive() -> void:
	await _look_at(nut.global_position + Vector3.UP * 0.5)
	check(me().hands.prompt.begins_with("E  Board Hazelnut"), "looking at it says how to get in (%s)" % me().hands.prompt)
	await _press("interact")
	await until(func() -> bool: return nut.rider(me().id) == 0, 1.0)
	await wait(0.2)
	check(me().hands.keys.begins_with("W  Set off    Ctrl  Dive"), "the first two keys are all it takes (%s)" % me().hands.keys)
	presses += 1
	press("down")
	var under := await until(func() -> bool: return nut.berth == Ship.Berth.FREE and nut.global_position.y < -3.0, 9.0)
	press("down", false)
	check(under and presses == 3, "%d presses from the branch to the first dive: build, get in, hold Ctrl" % presses)
	presses = 0
	await _press("interact")
	check(await until(func() -> bool: return nut.rider(me().id) < 0, 1.0) and presses == 1, "and one to get out down there")
	me().teleport(Vector3(0.67, 1.34, -54))
	await _look_at(ShipDock.control_at(branch))
	check(me().hands.prompt == "E  Ring for Hazelnut", "at the branch E rings for it (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return nut.berth == Ship.Berth.HELD, 1.0) and main.hud.panels.kind.is_empty(), "and it's home, without a window")


func _window() -> void:
	for page: String in ["dock", "ship_looks"]:
		main.hud.panels.open(page, branch.id)
		await wait(0.15)
		var card: Control = main.hud.panels.get_child(0).get_child(0)
		check(main.hud.panels.kind == page and card.size.x <= 901 and card.size.y <= 601, "the %s page fits in 900 x 600 (%v)" % [page, card.size])
		main.hud.panels.close()
	yard.order(nut.id, "looks", {"part": "hull", "pick": 5})
	await wait(0.25)
	check(ShipLooks.pick_of(nut.looks, "hull") == 5, "it can be painted")


func _board(ship := nut) -> bool:
	if ship.rider(me().id) >= 0:
		return true
	await wait(0.2)
	yard.order(ship.id, "board")
	return await until(func() -> bool: return ship.rider(me().id) == 0, 1.0)


func _drive() -> void:
	face(nut.global_position + Vector3.UP * 0.5)
	await wait(0.1)
	check(me().hands.prompt.begins_with("E  Board Hazelnut"), "looking at it offers to board (%s)" % me().hands.prompt)
	await tap("interact")
	check(await until(func() -> bool: return nut.rider(me().id) == 0, 1.0) and me()._critter.sitting, "climbed in and sat down")
	await wait(0.25)
	yard.order(nut.id, "leave")
	await wait(0.35)
	check(nut.rider(me().id) < 0 and me().global_position.y > 1.0 and not me().swimming, "steps out onto the pier with dry feet (%.2v)" % me().global_position)
	check(await _board(), "and climbs in again")
	await wait(0.2)
	await tap("forward")
	check(await until(func() -> bool: return nut.berth == Ship.Berth.FREE, 4.0), "the branch lets it down into the water")
	var from := nut.global_position
	press("forward")
	await wait(2.0)
	var calm := Vector2(nut.motion.x, nut.motion.z).length()
	press("sprint")
	var top := 0.0
	for i in 40:
		await get_tree().physics_frame
		top = maxf(top, Vector2(nut.motion.x, nut.motion.z).length())
	await wait(1.4)
	var steady := Vector2(nut.motion.x, nut.motion.z).length()
	press("sprint", false)
	check(nut.global_position.distance_to(from) > 10.0 and calm > Ship.BASE_SPEED + 0.6, "quicker than a Walnut: %.1f m/s" % calm)
	check(top > calm + 2.4 and steady < top - 0.8, "Shift gives a burst to %.1f, then %.1f" % [top, steady])
	var yaw := nut.rotation.y
	press("right")
	await wait(0.8)
	var lean := absf(nut._body.rotation.z)
	press("right", false)
	press("forward", false)
	check(absf(angle_difference(yaw, nut.rotation.y)) > 0.95 and lean > 0.2, "turns %.2f rad in 0.8 s and leans %.2f" % [absf(angle_difference(yaw, nut.rotation.y)), lean])
	press("down")
	await wait(1.6)
	press("down", false)
	check(nut.global_position.y < -3.4 and not me().under, "dives with dry fur (%.1f m)" % nut.global_position.y)
	yard._snap(nut, Vector3(SEA.x, -38.0, SEA.z) if world.terrain.height(SEA.x, SEA.z) < -44.0 else _deep(), 0.0)
	await wait(0.1)
	press("down")
	await wait(4.0)
	press("down", false)
	check(nut.global_position.y > -41.5, "holds at what its shell is safe to (%.1f)" % nut.global_position.y)
	check(DepthWords.further(nut).contains("40 m"), "and says so: %s" % DepthWords.further(nut))


func _deep() -> Vector3:
	for r in range(90, 260, 6):
		for i in 24:
			var at := Vector3(sin(TAU * i / 24.0) * r, 0, cos(TAU * i / 24.0) * r)
			if world.terrain.height(at.x, at.z) < -50.0:
				return Vector3(at.x, -38.0, at.z)
	return SEA


func _leaps() -> void:
	yard._snap(nut, Vector3(SEA.x, -5.0, SEA.z), 0.0)
	nut.diving = true
	await wait(0.1)
	press("forward")
	press("sprint")
	press("up")
	var high := -10.0
	var flew := false
	for i in 200:
		await get_tree().physics_frame
		high = maxf(high, nut.global_position.y - nut.waterline(nut.global_position))
		flew = flew or nut.aloft
		if flew and not nut.aloft:
			break
	press("up", false)
	check(flew and high > 0.8 and high < SubDrive.LEAP + 0.1, "leaps %.2f m out of the water" % high)
	await wait(0.8)
	high = -10.0
	await tap("up")
	for i in 60:
		await get_tree().physics_frame
		high = maxf(high, nut.global_position.y - nut.waterline(nut.global_position))
	check(high > 0.3, "Space hops over a wave at speed (%.2f m)" % high)
	press("forward", false)
	press("sprint", false)
	await wait(2.0)
	await tap("up")
	await wait(0.3)
	check(not nut.aloft and nut.at_surface(), "standing still it just floats")


## Which part of somebody sticks out of the round room of their ship the most: the real
## meshes, where they really are, in the space of the hull as it's drawn.
func _furthest(c: Critter, ship: Ship) -> Array:
	var home := ship.drawn().affine_inverse()
	var worst := 0.0
	var where := ""
	for mi: MeshInstance3D in c._made:
		var to_hull := home * mi.global_transform
		var points: PackedVector3Array = to_hull * (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var step := 1 if mi.get_parent() in [c.head, c._back, c._tail] or mi.get_parent() in c._ears else 3
		for i in range(0, points.size(), step):
			var far := SubSnug.out(ship.kind, points[i], SubSnug.RIB)
			if far > worst:
				worst = far
				where = str(mi.get_parent().get_index()) + " %v" % points[i]
	return [worst, where]


## Left and right at full lean, nose up and nose down.
const LEANS := [["hard left", -1.0, 0.0], ["hard right", 1.0, 0.0], ["nose up", 0.3, 5.0], ["nose down", -0.3, -5.0]]


func _lean(ship: Ship, how: Array) -> void:
	for f in 45:
		ship.spin = float(ship.spec.turn) * how[1]
		ship.motion = ship.basis * Vector3(0, how[2], -float(ship.spec.speed) * 1.2)
		await get_tree().process_frame


## Everybody the wardrobe can make, in every seat behind glass, at every lean.
func _riders() -> void:
	yard.set_physics_process(false)
	me().set_physics_process(false)
	var big := yard._new_ship(yard._next_id, Vector3(SEA.x + 12, -4.0, SEA.z), 0.4)
	big.look_finished()
	nut.global_position.y = -4.0
	var c := Critter.new()
	world.add_child(c)
	var crowd := everybody()
	for ship: Ship in [nut, big]:
		for seat in int(ship.spec.dry):
			var worst := 0.0
			var who_worst := ""
			var smallest := 1.0
			var over := 0.0
			var who_over := ""
			var n := 0
			for who: String in crowd:
				if ship == big and seat == 1 and n % 6 != 0:
					n += 1
					continue
				c.dress(crowd[who])
				SubSnug.settle(c, ship, seat, ship.rotation.y + 2.0 * (n % 3 - 1), 0.9 * (n % 2 * 2 - 1))
				if n % 24 == 0:
					await _lean(ship, LEANS[(n / 24) % 4])
				c._process(0.5)
				SubSnug.settle(c, ship, seat, ship.rotation.y + 2.0 * (n % 3 - 1), 0.9 * (n % 2 * 2 - 1))
				var far := _furthest(c, ship)
				# A head is about 0.42 round before it's made bigger or smaller. Whiskers don't count.
				var across: float = 0.42 * Critter.SCALE * float(c.snug.size) - absf(ship.spec.seats[seat].x + c.snug.aside)
				if ship == big and across > over:
					over = across
					who_over = who
				smallest = minf(smallest, c.snug.size)
				if far[0] > worst:
					worst = far[0]
					who_worst = "%s, %s" % [who, far[1]]
				n += 1
			check(worst < 1.0, "%s seat %d: all %d kinds of somebody fit inside at every lean (%.3f of the way out: %s, smallest %.2f)" % [ship.title, seat + 1, n, worst, who_worst, smallest])
			if ship == big:
				check(over < 0.06, "and leave the seat beside them free (%.3f m over, %s)" % [over, who_over])
	# Fixed to the hull: the same spot in it at every lean, for those inside and those behind.
	for ship: Ship in [nut, big]:
		c.dress(crowd["fox"])
		for seat in ship.crew.size():
			var spots: Array[Vector3] = []
			var upright: Array[float] = []
			for how: Array in LEANS:
				await _lean(ship, how)
				SubSnug.settle(c, ship, seat, ship.rotation.y, 0.0)
				spots.append(ship.drawn().affine_inverse() * c.global_position)
				upright.append((ship.drawn().basis.orthonormalized().y).dot(c.global_basis.orthonormalized().y))
			var moved := 0.0
			for spot in spots:
				moved = maxf(moved, spot.distance_to(spots[0]))
			check(moved < 0.001 and upright.min() > 0.9999, "%s seat %d leans, tips and bobs with the hull (%.4f m apart)" % [ship.title, seat + 1, moved])
	# Our own eyes: inside the glass at any lean, with the view tipping less than the hull.
	for ship: Ship in [nut, big]:
		var clear := 1.0
		for how: Array in LEANS:
			await _lean(ship, how)
			for seat in int(ship.spec.dry):
				var high := Player.EYE - (0.13 if ship == nut else 0.0)
				clear = minf(clear, 1.0 - SubSnug.out(ship.kind, ship.drawn().affine_inverse() * ship.eye_at(seat, high)))
		check(clear > 0.1, "%s: our eyes stay well inside the glass (%.2f to spare)" % [ship.title, clear])
	await _lean(nut, LEANS[1])
	var sway: float = Settings.now.sway
	Settings.now.sway = 1.0
	var full := nut.view_lean().get_euler().length()
	Settings.now.sway = 0.0
	var none := nut.view_lean().get_euler().length()
	Settings.now.sway = sway
	check(absf(nut._body.rotation.z) > 0.35 and full > 0.05 and full < absf(nut._body.rotation.z) * 0.6 and none < 0.0001, "the view leans %.2f of the hull's %.2f, and not at all with Sway off" % [full, absf(nut._body.rotation.z)])
	c.queue_free()
	yard.ships.erase(big.id)
	big.queue_free()
	# And as the game draws us, with our real shadow in the seat.
	for how: Array in LEANS:
		nut.spin = float(nut.spec.turn) * how[1]
		nut.motion = nut.basis * Vector3(0, how[2], -7.0)
		await get_tree().process_frame
		await get_tree().process_frame
	check(me()._shadow.global_position.distance_to(nut.rider_pose(0, me()._shadow.snug).origin) < 0.02 and me()._shadow.global_basis.get_scale().x < 0.73, "the game seats us the same way")
	check(me().camera.global_position.distance_to(nut.eye_at(0, Player.EYE - 0.13)) < 0.12, "and looks out from the same eyes")
	yard.set_physics_process(true)
	me().set_physics_process(true)


# ------------------------------------------------------------------ do the fittings fit

const GRAIN := 0.02                     # two things this close to each other count as touching
const SUNK := 0.075                     # how deep a foot or bracket may sit in the wood
const HIDDEN := 0.16                    # and under the floor, where nobody can see it from inside

## Everything a node draws, as little cells of the hull's space.
func _cells(nodes: Array, home: Transform3D, into: Dictionary) -> void:
	for top: Node in nodes:
		var all: Array = top.find_children("*", "MeshInstance3D", true, false)
		if top is MeshInstance3D:
			all.append(top)
		for mi: MeshInstance3D in all:
			if mi.mesh == null or not mi.is_visible_in_tree() or mi.has_meta("aim"):
				continue
			var points: PackedVector3Array = (home * mi.global_transform) * (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for i in range(0, points.size(), 3):
				var a := points[i]
				var u := points[i + 1] - a
				var v := points[i + 2] - a
				var steps := mini(24, ceili(maxf(u.length(), v.length()) / (GRAIN * 0.8)))
				for x in steps + 1:
					for y in steps + 1 - x:
						var p := a + u * (float(x) / maxi(steps, 1)) + v * (float(y) / maxi(steps, 1))
						into[Vector3i((p / GRAIN).floor())] = true


func _nodes_of(ship: Ship, id: String) -> Array:
	match id:
		"arm": return [ship.rig._arm]
		"drill": return [ship.rig._drill, ship.rig._brackets.drill]
		"bowl": return [ship.rig._bowl, ship.rig._brackets.bowl]
	return ship.outfit._parts[id]


## All the room a fitting ever takes: the leaf open, half and rolled up, the twirl all
## the way round, the paddles through their whole stroke.
func _takes(ship: Ship, id: String) -> Dictionary:
	var cells := {}
	var home := ship.drawn().affine_inverse()
	match id:
		"jar":
			for open: float in [0.0, 0.35, 0.7, 1.0]:
				for hinge: Node3D in ship.outfit._leaflets:
					hinge.rotation.x = lerpf(1.36, 0.14, open)
				_cells(_nodes_of(ship, id), home, cells)
		"whirl":
			for i in 10:
				ship.outfit._rotor.rotation.z = PI * i / 10.0
				_cells(_nodes_of(ship, id), home, cells)
		"moss":
			for f in 14:
				_stroke(ship, f / 14.0)
				_cells(_nodes_of(ship, id), home, cells)
		_:
			_cells(_nodes_of(ship, id), home, cells)
	return cells


## The paddles at one point of their stroke, at full speed.
func _stroke(ship: Ship, part: float) -> void:
	ship._paddle = TAU * part
	ship.motion = ship.basis * Vector3(0, 0, -6.0)
	ship.spin = 0.0
	ship._process(0.0001)


## How deep a point is under the glass, or under the wood. [metres, is it glass]
func _depth(ship: Ship, p: Vector3) -> Array:
	var glass := false
	var middle := Vector3(0, 0.23, 0)
	var size := Vector3(0.83, 0.91, 1.13)
	if ship.kind == Ship.HAZELNUT:
		middle = HazelnutModel.MIDDLE
		size = HazelnutModel.SIZE
		glass = ((p - middle) / size).angle_to(HazelnutModel.gaze()) < HazelnutModel.OPEN
	elif p.y > 0.30:
		glass = true
		middle = Vector3(0, 0.30, -0.11)
		size = Vector3(0.73, 1.13, 0.86)
	elif p.y > 0.22:
		return [0.0, false]
	var way := (p - middle) / size
	return [(p - middle).length() * (1.0 / maxf(way.length(), 0.001) - 1.0), glass]


func _clearances(ship: Ship) -> PackedStringArray:
	var wrong := PackedStringArray()
	for id: String in SubFittings.ORDER:
		ship.put_fit(id, true)
	ship.berth = Ship.Berth.FREE
	ship.look_finished()
	ship.look_finished()
	var home := ship.drawn().affine_inverse()
	var takes := {}
	for id: String in SubFittings.ORDER:
		takes[id] = _takes(ship, id)
	# What else is there: rails, pipes, husk and step, the paddles, each hat, whoever rides outside.
	var others := {"rails": {}, "paddles": {}, "periscope": {}, "riders": {}}
	_cells([ship._model.fixed], home, others.rails)
	for f in 14:
		_stroke(ship, f / 14.0)
		_cells(ship._model.fins, home, others.paddles)
	for hat in range(1, ShipLooks.HATS.size()):
		ship.looks = {"periscope": hat}
		ship.look_finished()
		_cells([ship._model.extras], home, others.periscope)
	ship.looks = {}
	ship.look_finished()
	var c := Critter.new()
	world.add_child(c)
	var heads := {}
	for who: String in Wardrobe.ANIMALS:
		c.dress(Wardrobe.of_animal(who))
		for seat in range(int(ship.spec.dry), ship.crew.size()):
			SubSnug.settle(c, ship, seat, ship.rotation.y, 0.0)
			c._process(0.5)
			_cells(c._made, home, others.riders)
			_cells([c.head], home, heads)
	c.queue_free()
	var pressed := 0
	var against := 0
	var press_at := Vector3.ZERO
	for cell: Vector3i in others.riders:
		var p := (Vector3(cell) + Vector3.ONE * 0.5) * GRAIN
		var d := _depth(ship, p)
		if d[1] and d[0] > 0.004 or heads.has(cell) and (d[0] > 0.0 or others.rails.has(cell)):
			pressed += 1
			press_at = p
			against += int(others.rails.has(cell))
	if pressed > 0:
		wrong.append("somebody riding outside is in the glass, or their head in the hull or its leaves (%d cells, %d on rails, %.2v)" % [pressed, against, press_at])
	var pierced := 0
	var bumped := 0
	var bump_at := Vector3.ZERO
	for cell: Vector3i in others.periscope:
		var d := _depth(ship, (Vector3(cell) + Vector3.ONE * 0.5) * GRAIN)
		pierced += int(d[1] and d[0] > 0.004)
		if others.riders.has(cell):
			bumped += 1
			bump_at = (Vector3(cell) + Vector3.ONE * 0.5) * GRAIN
	if pierced + bumped > 0:
		wrong.append("the periscope cuts the glass (%d cells) or a rider (%d, %.2v)" % [pierced, bumped, bump_at])
	for id: String in SubFittings.ORDER:
		var deep := 0.0
		var in_glass := 0
		var at := Vector3.ZERO
		for cell: Vector3i in takes[id]:
			var p := (Vector3(cell) + Vector3.ONE * 0.5) * GRAIN
			var d := _depth(ship, p)
			if d[1] and d[0] > 0.004:
				in_glass += 1
				at = p
			elif not d[1] and d[0] * (SUNK / HIDDEN if p.y < (0.05 if ship.kind == Ship.HAZELNUT else 0.22) else 1.0) > deep:
				deep = d[0] * (SUNK / HIDDEN if p.y < (0.05 if ship.kind == Ship.HAZELNUT else 0.22) else 1.0)
				if in_glass == 0:
					at = p
		if in_glass > 0:
			wrong.append("%s cuts the glass (%d cells, %.2v)" % [id, in_glass, at])
		if deep > SUNK and not id in ["shell", "hearth"]:
			wrong.append("%s sits %.3f deep in the hull (%.2v)" % [id, deep, at])
		var place := SubFittingModels.mount(ship.kind, id)
		for other: String in SubFittings.ORDER.slice(SubFittings.ORDER.find(id) + 1) + others.keys():
			var with: Dictionary = takes.get(other, others.get(other, {}))
			var shared := 0
			var where := Vector3.ZERO
			for cell: Vector3i in takes[id]:
				if with.has(cell):
					var p := (Vector3(cell) + Vector3.ONE * 0.5) * GRAIN
					if other == "rails" and (_depth(ship, p)[0] > -0.055 or place.has("at") and p.distance_to(place.at) < 0.13 or id == "jar" and p.distance_to(SubFittingModels.mount(ship.kind, "leaf").at) < 0.13):
						continue               # its foot stands on the ship somewhere
					if id == "moss" and other == "paddles":
						continue               # it grows there
					shared += 1
					where += p
			if shared > 0:
				wrong.append("%s runs into %s (%d cells, %.2v)" % [id, other, shared, where / shared])
	return wrong


func _roomy() -> void:
	yard.set_physics_process(false)
	var small := yard._new_ship(yard._next_id, Vector3(SEA.x, -4.0, SEA.z), 0.0, Ship.HAZELNUT)
	var big := yard._new_ship(yard._next_id, Vector3(SEA.x + 14, -4.0, SEA.z), 0.0)
	for ship: Ship in [small, big]:
		var wrong := _clearances(ship)
		check(wrong.is_empty(), "%s: no fitting cuts into the glass, the hull, another fitting or a rider%s" % [ship.title, "" if wrong.is_empty() else ":\n        " + "\n        ".join(wrong)])
		yard.ships.erase(ship.id)
		ship.queue_free()
	yard.set_physics_process(true)


func _whistle() -> void:
	yard._snap(nut, Vector3(SEA.x, -6.0, SEA.z), 0.0)
	nut.diving = true
	await wait(0.2)
	yard.order(nut.id, "leave")
	await wait(0.3)
	check(yard.aboard(me().id) == null, "got out under water")
	var at := nut.global_position
	await wait(1.0)
	check(nut.global_position.distance_to(at) < 0.3, "it waits where it was left")
	me().teleport(at + Vector3(24, 1, 6))
	await wait(0.4)
	check(me().hands.keys.contains("Call Hazelnut"), "the hint says it can be called (%s)" % me().hands.keys)
	await tap("call")
	check(await until(func() -> bool: return nut.global_position.distance_to(me().global_position) < 3.6, 14.0), "it comes over when called (%.1f m)" % nut.global_position.distance_to(me().global_position))
	check(nut.lamp and heard.has("Hazelnut heard you"), "with its lamps on")
	await wait(1.0)
	check(nut.global_position.distance_to(me().global_position) > 1.2 and nut.coming_to == 0, "and stops beside us")
	check(await _board(), "climbed back in under water")


func _home() -> void:
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.3)
	if nut.berth != Ship.Berth.HELD:
		yard.order(branch.id, "bell")
		await wait(0.4)
	check(nut.berth == Ship.Berth.HELD and nut.dock == branch.id, "home on its branch")


func _fittings() -> void:
	yard.order(nut.id, "leave")
	await wait(0.4)
	await _home()
	Save.pack.clear()
	var before := heard.size()
	yard.buy(nut.id, "jar", SubFittings.NEW.jar.cost)
	await wait(0.2)
	check(not nut.has_fit("jar"), "a fitting has to be paid for")
	for id: String in ["shell", "jar"]:
		Save.give(SubFittings.spec(id).cost)
		check(yard.buy(nut.id, id, SubFittings.spec(id).cost).is_empty(), "asked for %s" % id)
		await wait(0.25)
	check(nut.shell and nut.has_fit("jar") and Save.pack.is_empty(), "made a thicker shell and a jar at the dock")
	check(is_equal_approx(nut.depth_limit(), 75.0) and nut.sparks() == 0.0, "safe to 75 m now, and the jar starts empty")
	Save.give(SubFittings.spec("jar").cost)
	yard.buy(nut.id, "jar", SubFittings.spec("jar").cost)
	await wait(0.25)
	check(Save.count("copper") == 5 and heard.slice(before).has("That's already fitted"), "a second jar is refused and the materials come back")
	Save.pack.clear()
	for id: String in ["moss", "whirl"]:
		Save.give(SubFittings.spec(id).cost)
		yard.buy(nut.id, id, SubFittings.spec(id).cost)
		await wait(0.25)
	check(nut.fitted.size() == 4, "all four places are used")
	Save.give({"fit_echo": 1})
	yard.buy(nut.id, "fit", {"fit_echo": 1}, {"part": "echo"})
	await wait(0.25)
	check(not nut.has_fit("echo") and Save.count("fit_echo") == 1, "a fifth fitting comes back to the pack")
	yard.order(nut.id, "unfit", {"part": "whirl"})
	await wait(0.25)
	check(not nut.has_fit("whirl") and Save.count("fit_whirl") == 1, "the twirl comes out into the pack")
	yard.order(nut.id, "unfit", {"part": "whirl"})
	await wait(0.25)
	check(Save.count("fit_whirl") == 1, "and only once")
	yard.buy(nut.id, "fit", {"fit_whirl": 1}, {"part": "echo"})
	await wait(0.25)
	check(not nut.has_fit("echo") and Save.count("fit_whirl") == 1, "paying with one fitting for another is refused")
	Save.pack.clear()


func _by_paw() -> void:
	me().teleport(branch.at() + ShipDock.turn(branch) * Vector3(0.3, 0.1, -1.75))
	Save.give({"fit_echo": 1})
	await wait(0.4)
	# Straight from the pack, whatever is in our paws.
	me().hold("hand")
	await _look_at(nut.global_position + Vector3.UP * 0.5)
	check(me().hands.prompt == "LMB  Fit the echo shell, 4 of 4", "what we carry goes in with a click (%s)" % me().hands.prompt)
	presses = 0
	await _press("reel")
	await wait(0.4)
	check(nut.has_fit("echo") and Save.count("fit_echo") == 0 and presses == 1, "one click from pack to ship, and it works by itself")
	await _look_at(nut.outfit.spot("moss", me().eye()))
	if SubFittings.looked_at(nut, me().eye(), me().look_basis() * Vector3.FORWARD) != "moss":
		await _look_at(nut.outfit.spot("whirl", me().eye()))
	var seen := SubFittings.looked_at(nut, me().eye(), me().look_basis() * Vector3.FORWARD)
	check(seen in ["moss", "whirl", "echo", "jar", "shell"] and me().hands.prompt.contains("X  Take out the %s" % SubFittings.spec(seen).name.to_lower()), "looking at one says how to take it out (%s)" % me().hands.prompt)
	await _press("take_down")
	await wait(0.4)
	check(not nut.has_fit(seen) and Save.count("fit_" + seen) == 1, "X takes it out into the pack")
	check(not me().hands.prompt.contains("LMB  Fit"), "and it isn't offered right back (%s)" % me().hands.prompt)
	me().hold_item("fit_" + seen)
	await wait(0.3)
	check(me().hands.prompt.contains("LMB  Fit the"), "until we take it in our paws")
	await tap("reel")
	await wait(0.4)
	check(nut.has_fit(seen), "and click again")
	me().hold("hand")


## At the workbench they're only there once there's a submarine.
func _recipes() -> void:
	check(Items.RECIPES.filter(func(rec: Dictionary) -> bool: return not SubFittings.of_item(rec.gives).is_empty() and rec.at == "workbench").size() == SubFittings.ORDER.size(), "every fitting is made at a workbench")
	check(SubFittings.hidden(world, "fit_jar") and SubFittings.hidden(world, "fit_shell") and not SubFittings.hidden(world, "rope"), "they wait until there's a submarine")


class HalfGrid:
	static var asked := 0.0
	static func take(_id: int, amount: float) -> float:
		asked += amount
		return amount * 0.5


func _sparks() -> void:
	nut.jar = 0.0
	Clock.now = Clock.DAY * 0.62
	await wait(1.2)
	check(nut.sparks() == 0.0, "a dock without a grid gives nothing")
	var power: Callable = yard._take_power
	yard._take_power = HalfGrid.take
	await wait(3.0)
	yard._take_power = power
	check(nut.sparks() > 4.0 and absf(nut.sparks() - HalfGrid.asked * 0.5) < 0.6, "the grid fills the jar with what it gave (%.1f)" % nut.sparks())
	check(is_equal_approx(yard.fittings.pour(nut, 500.0), SubFittings.JAR - HalfGrid.asked * 0.5) or nut.jar == 1.0, "a jar holds no more than it holds")
	check(yard.fittings.pour(nut, 5.0) == 0.0 and yard.fittings.pour(nut, NAN) == 0.0 and yard.fittings.draw(nut, -3.0) == 0.0, "odd amounts do nothing")
	# The sun, near the surface and further down.
	yard._empty_cradle(nut)
	nut.berth = Ship.Berth.FREE
	Clock.now = Clock.DAY * 0.31
	var top := Vector3(SEA.x, -1.5, SEA.z)
	yard._snap(nut, top, 0.0)
	nut.jar = 0.2
	await wait(0.1)
	var sun: float = yard.fittings.inflow(nut)[0]
	yard._snap(nut, top + Vector3.DOWN * 7.0, 0.0)
	var dim: float = yard.fittings.inflow(nut)[0]
	yard._snap(nut, top + Vector3.DOWN * 16.0, 0.0)
	var dark: float = yard.fittings.inflow(nut)[0]
	check(sun > 1.8 and dim > 0.5 and dim < sun - 0.8 and dark == 0.0, "the jar's leaf makes %.1f at the top, %.1f lower, nothing deep" % [sun, dim])
	yard._snap(nut, top, 0.0)
	var before := nut.sparks()
	await wait(3.0)
	check(nut.sparks() > before + 4.0, "and the jar fills (%.1f to %.1f)" % [before, nut.sparks()])
	# Warm water by the smokers.
	var smoker: Vector3 = world.scenery.chimneys[0].origin
	check(SubFittings.warm_at(world, smoker + Vector3(1.5, 2, 0)) > 0.9 and SubFittings.warm_at(world, smoker + Vector3(60, 90, 0)) == 0.0, "a smoker is a warm place")
	var spring := func(at: Vector3) -> float: return 1.0 if at.distance_to(Vector3(5, -9, 5)) < 3.0 else 0.0
	SubFittings.warm_places.append(spring)
	check(SubFittings.warm_at(world, Vector3(5, -9, 6)) == 1.0, "other warm places can add themselves")
	SubFittings.warm_places.erase(spring)
	# Using them: lamp, and Shift.
	Clock.now = Clock.DAY * 0.8
	me().teleport(nut.global_position + Vector3(0, -0.3, 1.6))
	await wait(0.3)
	check(await _board(), "aboard with a full jar")
	nut.jar = 1.0
	nut.lamp = true
	await wait(2.0)
	check(nut.sparks() < SubFittings.JAR - 0.2 and nut.sparks() > SubFittings.JAR - 2.5, "the lamp sips from it (%.1f)" % nut.sparks())
	var full := nut.sparks()
	check(nut.top_speed(true) > 6.3 * Ship.RUSH + 0.5, "Shift goes faster on sparks (%.1f)" % nut.top_speed(true))
	press("forward")
	press("sprint")
	await wait(3.0)
	press("sprint", false)
	check(nut.sparks() < full - 3.0, "and drinks more (%.1f)" % nut.sparks())
	nut.jar = 0.0
	await wait(1.0)
	press("forward", false)
	check(Vector2(nut.motion.x, nut.motion.z).length() > 5.0, "with an empty jar the pedals still take us home")


func _tools() -> void:
	yard.order(nut.id, "leave")
	await wait(0.3)
	for id: String in SubFittings.ORDER:
		nut.put_fit(id, id in ["arm", "drill", "jar", "bowl"])
	nut.look_finished()
	var h := world.harvest
	var i := -1
	for n in h.spots.size():
		if h.kinds[n] == "copper" and h.is_there(n) and h.spots[n].y < -4.0 and h.spots[n].y > -38.0 and not world.caves.is_inside(h.spots[n] + Vector3.UP * 1.5):
			i = n
			break
	var at := h.middle(i)
	for n in 16:
		var turn := TAU * n / 16.0
		var spot := at + Basis(Vector3.UP, turn) * Vector3(0, 1.1, 1.75)
		if nut.fits(spot):
			yard._snap(nut, spot, turn)
			break
	nut.diving = true
	me().teleport(nut.global_position + Vector3(0, 0.4, 1.6))
	await wait(0.3)
	check(await _board(), "aboard by a lump of copper")
	yard.tools.chosen[nut.id] = "drill"
	nut.jar = 0.0
	check(is_equal_approx(SubTools.drill_every(nut), SubTools.DRILL_EVERY), "by hand the drill has its old pace")
	nut.jar = 1.0
	check(SubTools.drill_every(nut) < SubTools.DRILL_EVERY * 0.7, "on sparks it turns faster")
	face(at)
	press("reel")
	var got := await until(func() -> bool:
		face(at)
		return not h.is_there(i), 5.0)
	press("reel", false)
	check(got and nut.items.get("copper_ore", 0) >= 3 and nut.sparks() < SubFittings.JAR - 1.0, "the drill works on a Hazelnut and uses sparks (%s)" % nut.items)
	check(SubFittings.why_keep(nut, "bowl").is_empty(), "an empty bowl can come out")
	nut.rig.fish = [{"species": 0, "weight": 0.2}]
	check(not SubFittings.why_keep(nut, "bowl").is_empty(), "a bowl with a fish in it stays")
	nut.rig.fish = []


func _echo() -> void:
	nut.put_fit("echo", true)
	nut.look_finished()
	var echo := yard.echo
	echo.answers = []
	check(await until(func() -> bool: return not echo.answers.is_empty(), 16.0), "with an echo shell aboard, %d places answer by themselves" % echo.answers.size())
	var near := true
	for a: Array in echo.answers:
		near = near and nut.global_position.distance_to(a[0]) <= SubEcho.REACH + 1.0
	await wait(3.0)
	var named := echo._labels.filter(func(l: Label3D) -> bool: return l.visible).map(func(l: Label3D) -> String: return l.text)
	check(near and not named.is_empty() and " m" in named[0], "only near ones, and the nearest have names (%s)" % [named])
	var mouth: Vector3 = world.caves.runs[1][1]
	var caves := 0
	for run: PackedVector3Array in world.caves.runs:
		for end: Vector3 in [run[0], run[-1]]:
			if end.y < -2.0 and world.caves.cover(end) < 0.75:
				caves += 1
				mouth = end
	check(caves > 2 and SubEcho.listen(world, mouth + Vector3(0, 3, 0)).any(func(a: Array) -> bool: return a[1] == "cave"), "a cave answers too (%d ways in)" % caves)


## Moss slippers and the bubble pot.
func _company() -> void:
	nut.put_fit("echo", false)
	nut.put_fit("bowl", false)
	nut.put_fit("bubbles", true)
	yard._snap(nut, Vector3(SEA.x, -7.0, SEA.z), 0.0)
	yard.order(nut.id, "leave")
	await wait(0.4)
	me().teleport(nut.global_position + Vector3(1.8, -0.6, 0))
	me().oxygen = 12.0
	await wait(2.0)
	check(me().under and me().oxygen > 16.0, "a diver by the bubble pot breathes in (%.1f)" % me().oxygen)
	me().teleport(nut.global_position + Vector3(9, 0, 0))
	await wait(0.2)
	var left := me().oxygen
	await wait(1.0)
	check(me().oxygen < left, "further off they don't")
	var f := Shoal.Fish.new()
	f.id = 5
	f.species = 0
	f.pos = nut.global_position + Vector3(2.0, 0, 0)
	f.goal = f.pos
	yard.fittings.stirring = [{"at": nut.global_position, "loud": true, "charm": false, "heading": Vector3.ZERO}] as Array[Dictionary]
	yard.fittings.stir(f, world.shoal)
	check(f.mode == Shoal.Mode.FLEE, "a fish darts away from a ship in a hurry")
	f.mode = Shoal.Mode.SWIM
	f.pos = nut.global_position + Vector3(6.0, 0, 0)
	yard.fittings.stirring = [{"at": nut.global_position, "loud": false, "charm": true, "heading": Vector3.ZERO}] as Array[Dictionary]
	yard.fittings.stir(f, world.shoal)
	check(f.mode == Shoal.Mode.SWIM and f.goal.distance_to(nut.global_position) < 3.6, "with moss slippers it comes along")


func _other_docks() -> void:
	me().teleport(Vector3(-0.6, 1.34, -51))
	await wait(0.3)
	Save.give(Base.price(ShipDock.HOUSE, 0))
	var why := world.base.build(ShipDock.HOUSE, Vector3i(-1, 0, -17), 0, Vector3.ZERO, 0.0)
	await wait(0.3)
	var house := world.base.piece_in(Base.key(Vector3i(-1, 0, -17), 1))
	check(why.is_empty() and house != null, "a submarine dock on the other side (%s)" % why)
	if house == null:
		return
	yard._snap(nut, ShipDock.released_at(house) + ShipDock.turn(house) * Vector3(0.4, 0, 2.6), yard._yaw_of(house))
	await wait(0.2)
	check(yard.dock_for(nut) == house, "it can use the big dock too")
	check(yard._start_lift(nut, house) and await until(func() -> bool: return nut.berth == Ship.Berth.HELD, 12.0), "and is lifted there")
	check(not ShipDock.takes(ShipDock.HAZEL, Ship.WALNUT) and not ShipDock.takes(ShipDock.SLIP, Ship.HAZELNUT) and ShipDock.takes(ShipDock.POOL, Ship.HAZELNUT), "a Walnut doesn't fit the branch, a Hazelnut fits a pool")
	yard._lower(nut)
	await until(func() -> bool: return nut.berth == Ship.Berth.FREE, 5.0)


func _saving() -> void:
	for id: String in SubFittings.ORDER:
		nut.put_fit(id, id in ["jar", "echo", "shell", "moss"])
	nut.jar = 0.4
	nut.title = "Little Clover"
	var id := nut.id
	world.save_world()
	world.load_world()
	await wait(0.4)
	nut = yard.ships.get(id)
	check(nut != null and nut.kind == Ship.HAZELNUT and nut.title == "Little Clover" and nut.fitted.size() == 4 and nut.has_fit("echo") and nut.has_fit("moss") and absf(nut.jar - 0.4) < 0.05, "kind, name, fittings and sparks come back from the save (%s)" % [nut.fitted if nut != null else []])
	branch = world.base.piece_in(Base.key(CELL, 1))
	check(branch != null and yard.home_ship(branch.id) == nut, "and its branch is still home")


## What a world from before the sockets wrote down.
func _old_ships() -> void:
	var state := yard.save_state()
	var old := {"id": 90, "kind": "walnut", "fast": false, "at": Vector3(40, -0.1, -90), "yaw": 0.0, "title": "Old friend", "paint": 2, "items": {"plank": 3},
		"reserved": 0, "shell": true, "hearth": true, "bright": true, "roomy": true, "scuffed": false, "lamp": true, "jar": 0.6, "home": 0, "dock": 0, "berth": 0, "left": 0.0,
		"looks": {}, "arm": true, "drill": true, "bowl": true, "tools": {"held": {}, "fish": [{"species": 0, "weight": 0.2}]}}
	var sail := old.duplicate(true)
	sail.merge({"id": 91, "kind": "acorn", "fast": true, "shell": false, "hearth": false, "arm": false, "drill": false, "bowl": false, "title": "Sail"}, true)
	yard.load_state(state + [old, sail])
	await wait(0.3)
	var ship: Ship = yard.ships.get(90)
	check(ship != null and ship.shell and ship.hearth and ship.bright and ship.roomy and ship.arm and ship.drill and ship.bowl and ship.fitted.size() == 7, "a Walnut from an old world keeps all seven (%s)" % [ship.fitted])
	check(is_equal_approx(ship.depth_limit(), 200.0) and ship.slots() == 24 and ship.rig.fish.size() == 1 and ship.items.get("plank") == 3, "with its depth, basket and fish")
	check(ship.sparks() == 0.0 and absf(ship.jar - 0.6) < 0.02, "its lantern jar is still only a lantern's")
	var boat: Ship = yard.ships.get(91)
	check(boat.fast and boat.bright and boat.roomy and boat.fitted.size() == 3, "an old Acorn keeps its sail, lantern and basket")
	check(SubFittings.why_not(ship, "jar").is_empty(), "and there's a place left for a jar")
	ship.put_fit("jar", true)
	check(SubFittings.why_not(ship, "moss").begins_with("All 8 places"), "but not for two")
	var tidy := {"fits": ["jar", "jar", "nonsense", 7, "hearth", "whirl", "echo", "moss", "bubbles"]}
	var small: Ship = yard.ships.values().filter(func(s: Ship) -> bool: return s.kind == Ship.HAZELNUT)[0]
	check(SubFittings.from_card(small, tidy)== ["jar", "hearth", "whirl", "echo"], "odd lists from a save are tidied")


# ------------------------------------------------------------------ two players

func _mark(stage: String) -> void:
	FileAccess.open(sync.path_join(stage), FileAccess.WRITE).store_string(stage)


func _seen(stage: String) -> bool:
	return FileAccess.file_exists(sync.path_join(stage))


func _host() -> void:
	Save.player_name = "Hazel"
	check(Net.host({"port": coop_port(PORT), "rules": {"free_building": true, "scary": false}}) == "", "host starts")
	world.lurker.set_physics_process(false)
	await wait(0.3)
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.2)
	world.base.build(ShipDock.HAZEL, CELL, 2, Vector3.ZERO, 0.0)
	await wait(0.3)
	branch = world.base.piece_in(Base.key(CELL, 1))
	yard.buy(branch.id, "build", {})
	await wait(0.3)
	nut = yard.moored(branch.id)
	nut.build_left = 0.1
	check(await until(func() -> bool: return nut.berth == Ship.Berth.HELD, 3.0), "a Hazelnut hangs ready")
	nut.put_fit("jar", true)
	nut.jar = 0.5
	yard._publish(nut)
	_mark("ready")
	check(await until(func() -> bool: return Net.roster.size() == 2, 20.0), "Moss joins")
	check(await until(func() -> bool: return nut.has_fit("echo"), 14.0), "Moss puts a fitting in")
	check(await until(func() -> bool: return _seen("aboard") and nut.crew[0] > 1, 14.0), "and takes the helm")
	var guest := nut.crew[0]
	me().teleport(nut.global_position + ShipDock.turn(branch) * Vector3(0.2, 0.6, -1.7))
	await wait(0.4)
	yard.order(nut.id, "board")
	check(await until(func() -> bool: return nut.crew[1] == 1, 3.0), "Hazel holds on behind")
	_mark("behind")
	var high := -5.0
	var far := 0.0
	var from := nut.global_position
	var until_ms := Time.get_ticks_msec() + 25000
	watched = guest
	while not _seen("drove") and Time.get_ticks_msec() < until_ms:
		if nut.berth == Ship.Berth.FREE:
			high = maxf(high, nut.global_position.y - nut.waterline(nut.global_position))
			far = maxf(far, nut.global_position.distance_to(from))
		await get_tree().process_frame
	check(far > 8.0, "the guest drives it %.0f m" % far)
	check(high > 0.35, "and the host lets it leap (%.2f m)" % high)
	check(me().global_position.distance_to(nut.seat_pose(1).origin) < 0.5, "the friend behind stays on")
	var pilot: Player = world.players[guest]
	check(leaned > 0.12 and off < 0.02, "on Hazel's screen Moss leans with the hull (%.2f lean, %.3f m off)" % [leaned, off])
	check(pilot._critter.holding == 0.0 and pilot._critter.sitting, "and sits inside")
	# A cheating guest: out of reach, someone else's fitting, a ship that isn't docked.
	check(await until(func() -> bool: return _seen("tried"), 8.0), "Moss tries things that aren't allowed")
	check(not nut.has_fit("whirl") and nut.fitted.size() == 2, "nothing goes in or out at sea (%s)" % [nut.fitted])
	_mark("checked")
	check(await until(func() -> bool: return nut.crew[0] == 0, 8.0), "Moss got out")
	yard.order(nut.id, "leave")
	await wait(0.4)
	check(await until(func() -> bool: return _seen("called"), 8.0), "Moss whistles")
	var them: Player = world.players[guest]
	check(await until(func() -> bool: return nut.global_position.distance_to(them.net_position) < 4.2, 14.0), "and the Hazelnut goes to Moss (%.1f m)" % nut.global_position.distance_to(them.net_position))
	_mark("came")
	await until(func() -> bool: return _seen("done"), 8.0)


## How far somebody's drawn body is from where the hull, as it's drawn, has their seat.
func _off(p: Player) -> float:
	var want := nut.rider_pose(nut.rider(p.id), p._critter.snug)
	return p._critter.global_position.distance_to(want.origin) + (p._critter.global_basis.orthonormalized().y - want.basis.orthonormalized().y).length()


func _guest() -> void:
	Save.player_name = "Moss"
	if not await until(func() -> bool: return _seen("ready"), 24.0):
		check(false, "found the host")
		return
	check(Net.join("127.0.0.1:%d" % coop_port(PORT)) == "", "joining")
	if not await until(func() -> bool: return Net.active and me() != null and yard.ships.size() == 1, 14.0):
		check(false, "got the world")
		return
	nut = yard.ships.values()[0]
	branch = yard.dock_piece(nut.home)
	check(nut.kind == Ship.HAZELNUT and nut.has_fit("jar") and branch != null and branch.kind == ShipDock.HAZEL, "a late joiner sees the Hazelnut, its jar and its branch")
	check(await until(func() -> bool: return absf(nut.jar - 0.5) < 0.1, 3.0), "and how full it is")
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.5)
	Save.give({"fit_echo": 1, "fit_jar": 1})
	yard.buy(nut.id, "fit", {"fit_jar": 1}, {"part": "jar"})
	await wait(0.5)
	check(Save.count("fit_jar") == 1 and nut.fitted.size() == 1, "a second jar comes back over the network")
	yard.buy(nut.id, "fit", {"fit_echo": 1}, {"part": "echo"})
	check(await until(func() -> bool: return nut.has_fit("echo"), 4.0) and Save.count("fit_echo") == 0, "the echo shell goes in")
	await wait(0.4)
	yard.order(nut.id, "board")
	check(await until(func() -> bool: return nut.crew[0] == me().id, 4.0), "Moss takes the helm")
	_mark("aboard")
	check(await until(func() -> bool: return _seen("behind") and nut.crew[1] == 1, 10.0), "Hazel holds on behind")
	await wait(0.3)
	yard.order(nut.id, "launch")
	check(await until(func() -> bool: return nut.berth == Ship.Berth.FREE, 6.0), "down into the water")
	press("forward")
	await wait(1.0)
	press("down")
	await wait(1.2)
	press("down", false)
	press("sprint")
	press("up")
	var high := -5.0
	for i in 160:
		await get_tree().physics_frame
		high = maxf(high, nut.global_position.y - nut.waterline(nut.global_position))
	press("up", false)
	press("sprint", false)
	var friend: Player = world.players[1]
	watched = 1
	press("right")
	await wait(1.5)
	press("right", false)
	press("forward", false)
	check(high > 0.4, "leaps %.2f m with a friend on" % high)
	check(leaned > 0.2 and off < 0.02 and friend._critter.holding > 1.0, "on Moss' screen Hazel holds on and leans with the hull (%.2f lean, %.3f m off)" % [leaned, off])
	await wait(1.0)
	_mark("drove")
	Save.give({"fit_whirl": 1})
	yard._request.rpc_id(1, nut.id, "fit", {"part": "whirl", "paid": {"fit_whirl": 1}, "from": {}}, 0)
	await wait(0.3)
	yard._request.rpc_id(1, nut.id, "unfit", {"part": "jar"}, 0)
	await wait(0.3)
	yard._request.rpc_id(1, nut.id, "fit", {"part": 7, "paid": 3}, 0)
	await wait(0.3)
	check(Save.count("fit_jar") == 1, "no jar out of thin air")
	_mark("tried")
	await until(func() -> bool: return _seen("checked"), 8.0)
	yard.order(nut.id, "leave")
	check(await until(func() -> bool: return nut.rider(me().id) < 0, 3.0), "got out at sea")
	await until(func() -> bool: return nut.crew[1] == 0, 4.0)
	me().teleport(nut.global_position + Vector3(16, -1.0, 4))
	await wait(0.8)
	await tap("call")
	_mark("called")
	check(await until(func() -> bool: return nut.global_position.distance_to(me().global_position) < 4.5, 14.0), "it comes to whoever calls")
	await until(func() -> bool: return _seen("came"), 5.0)
	_mark("done")
