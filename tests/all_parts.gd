extends Newcomer
## The new parts together, the way a home on the sea floor ends up: a restaurant in a dome lit by
## a leaf, a crab and a basket line that fill its icebox, a bed for two, a submarine at the pool.

const C := Vector3i(2, -4, 30)            # the Kelp Shelf, sand at 11 m
var b: Base
var ids := {}
var only: PackedStringArray = []


func _ready() -> void:
	quiet = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	await start()
	b = world.base
	Save.player_name = "Hazel"
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_building": true, "free_ideas": true}
	Net.play_solo()
	await wait(0.5)
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 3.15
	begin_watch()
	await home()
	for part: String in ["mussels", "cafe", "remove", "kick", "neighbour", "window"]:
		if only.is_empty() or part in only:
			print("-- ", part)
			await call("_" + part)
	Net.leave()
	await get_tree().process_frame
	finish()


## Builds one thing the way the hammer would, standing close by. The id, or 0.
func make(name_: String, kind: String, at: Variant, turn := 0.0, dir := 0, near := Vector3.INF) -> int:
	var cell: Vector3i = at if at is Vector3i else Vector3i.ZERO
	var pos: Vector3 = at if at is Vector3 else Vector3.ZERO
	var where: Vector3 = Pieces.center(cell) if at is Vector3i else pos
	me().teleport(near if near != Vector3.INF else where + Vector3(0, 0.3, 1.6))
	await get_tree().physics_frame
	await wait(0.3)
	me().teleport(near if near != Vector3.INF else where + Vector3(0, 0.3, 1.6))
	var id := b._next_id
	var why := b.build(kind, cell, dir, pos, turn)
	await get_tree().physics_frame
	var p: Base.Piece = null
	for i in range(id, b._next_id):
		if b.pieces.has(i) and b.pieces[i].kind == kind:
			p = b.pieces[i]
	check(p != null, "%s stands%s" % [name_, "" if p != null else ": %s | %s" % [why, main.hud._note.text]])
	ids[name_] = p.id if p != null else 0
	return ids[name_]


## Nothing built, and everybody who keeps lists of pieces has heard.
func empty() -> void:
	b.load_state([])
	world.neighbours.rooms.dirty = true
	world.neighbours.reset()
	world.cafe.reset()
	await wait(0.3)


func piece(name_: String) -> Base.Piece:
	return b.pieces.get(ids.get(name_, 0))


func inside(x: float, z: float, c := C) -> Vector3:
	return Pieces.center(c) + Vector3(x, 0.0, z)


func sand(x: float, z: float) -> Vector3:
	var at := Pieces.center(C) + Vector3(x, 0, z)
	at.y = world.terrain.height(at.x, at.z)
	return at


func home() -> void:
	await make("dome", "big_dome", C, 0.0, 0, Pieces.center(C) + Vector3(0, 2.0, 7.0))
	await make("hall", "pod", C + Vector3i(2, 0, 0), 0.0, 0, Pieces.center(C) + Vector3(0, 0.3, 0))
	await make("bedroom", "pod", C + Vector3i(3, 0, 0))
	await make("sign", "cafe_sign", inside(-1.0, 2.6), PI)
	await make("table", "table", inside(-2.4, 0.4))
	await make("stool", "stool", inside(-2.4, -0.55))
	await make("stool2", "stool", inside(-2.4, 1.35))
	await make("stove", "stove", inside(0.6, -2.9))
	await make("icebox", "cafe_icebox", inside(2.6, -2.2), -PI / 4)
	await make("jar", "granny_jar", inside(3.0, 2.2))
	await make("music", "music_box", inside(0.6, 2.9), PI)
	await make("lamp", "jelly_lamp", inside(-3.1, -1.8))
	await make("leaf", "sun_leaf", sand(-6.5, 3.0))
	await make("rope", "mussel_rope", sand(5.2, -6.4))
	await make("bed", "big_bed", inside(0.0, 0.2, C + Vector3i(3, 0, 0)), PI / 2)
	await make("window", "bubble_window", C + Vector3i(3, 0, 0), 0.0, 1)
	await make("door", "sea_door", C + Vector3i(-1, 0, 0), 0.0, 2, inside(-2.0, 0.0) + Vector3.UP * 0.2)
	say("home of %d pieces" % b.pieces.size())
	for p: Base.Piece in b.pieces.values():
		if p.kind in ["sea_door"]:
			print("  door at %s dir %d" % [p.cell - C, p.dir])


func _mussels() -> void:
	me().teleport(sand(4.4, -4.6) + Vector3.UP * 1.2)
	await wait(0.2)
	print("  to rope %.1f, to icebox %.1f of %.1f" % [me().eye().distance_to(TidyData.pin(piece("rope"))), me().eye().distance_to(TidyData.pin(piece("icebox"))), TidyData.END_REACH])
	var why := b.tidy.hang(ids.rope, ids.icebox)
	await wait(0.2)
	check(why.is_empty() and b.tidy.line_count(ids.rope) == 1, "a basket line from the mussel rope to the icebox (%s)" % why)
	piece("rope").data["out"] = {"mussel": 5, "sea_pearl": 1}
	b._tell(piece("rope"))
	await wait(40.0)
	print("  rope %s icebox %s" % [piece("rope").data, piece("icebox").data])


func _cafe() -> void:
	var s := world.cafe.site(ids.sign)
	print("  places %d under %s, shut '%s', missing '%s'" % [s.places.size(), s.under, world.cafe.guests.shut(s), s.missing([])])
	var ways: Array = world.cafe.ways.of(s, b.pieces[s.places[0].seat], s.layout) if s.places.size() else []
	for w: Dictionary in ways:
		print("  way ", w)
	check(ways.any(func(w: Dictionary) -> bool: return w.kind == "swim"), "guests can come in by the sea door (%s)" % world.cafe.guests.shut(s))
	Save.give({"grilled_fish": 6})
	me().teleport(inside(-1.0, 1.2) + Vector3.UP * 0.2)
	me().hold_item("grilled_fish")
	await look_at_piece(piece("sign"), 1.0)
	say("sign: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	var rec: Dictionary = world.cafe.places.get(ids.sign, {})
	check(not rec.is_empty() and rec.open, "a grilled fish held up to the sign opens the place")
	if rec.is_empty():
		return
	rec.wait = 0.0
	var got := [{}]
	var trail: Array = []
	var wet := [false]
	var last := [""]
	await until(func() -> bool:
		for v: Dictionary in world.cafe.visits.values():
			got[0] = v
			if v.phase != last[0]:
				last[0] = v.phase
				say("  guest %s: %s at %s" % [v.who, v.phase, NeighbourPose.read(v.plan).at - Pieces.center(C) if v.has("plan") else ""])
			var actor: NeighbourActor = world.cafe.view.actors.get(v.id)
			if actor != null and actor.critter.swimming:
				wet[0] = true
			if v.phase == "waiting":
				return true
		return false, 90.0)
	check(not got[0].is_empty() and got[0].phase == "waiting", "a guest swims in and sits down")
	check(wet[0], "swimming with a helmet")
	if got[0].is_empty():
		return
	var v: Dictionary = got[0]
	var row := s.place(v.key)
	var head: Vector3 = world.cafe.guests.head_of(v)
	me().teleport(head + (row.face as Vector3) * 1.0 + (row.face as Vector3).cross(Vector3.UP) * 1.6 - Vector3.UP * 0.6)
	await wait(0.2)
	face(head - Vector3.UP * 0.2)
	await wait(0.2)
	say("guest: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("reel")
	await until(func() -> bool: return v.phase == "out", 80.0)
	check(v.phase == "out" or not world.cafe.visits.has(v.id), "served, eats and swims off (%s)" % v.phase)


## A new room where something stands already, and taking rooms down with people in them.
func _remove() -> void:
	# On open sand by the home: one thing at a time, then a pod right over it.
	var spot := C + Vector3i(-1, 0, 4)
	var floor_ := Pieces.center(spot)
	var bad := 0
	for kind: String in ["sun_leaf", "mussel_rope", "reef_planter", "windup_crab", "drift_cradle", "home_lantern", "bubble_fish", "fish_feeder", "coral_pot", "fish_pen", "bell_line", "jelly_lamp", "pocket_jar", "tide_wheel", "wire_post", "line_post", "warm_kettle", "chest", "trap", "shell_path", "kelp_hedge", "fish_barrel", "rod_holder"]:
		if not Pieces.LIST.has(kind):
			continue
		for c: Vector3i in [spot, spot + Vector3i(0, 1, 0)]:
			var at := Vector3(floor_.x + 0.3, 0, floor_.z + 0.2)
			at.y = world.terrain.height(at.x, at.z)
			var row := [[900, kind, Vector3i.ZERO, 0, at, 0.0, {}]]
			b.load_state(row)
			await get_tree().physics_frame
			me().teleport(at + Vector3(0, 2.0, 4.0))
			await get_tree().physics_frame
			if not b.pieces.has(900):
				continue
			var top := at.y + Vector3(Pieces.LIST[kind].get("size", Vector3.ONE)).y
			for room: String in ["pod", "big_dome"]:
				var why := b.why_not(room, c, 0)
				var low := Pieces.center(c).y
				var hits: bool = top > low + 0.05 and at.y < low + 2.4
				if why.is_empty() and hits:
					bad += 1
					print("  a %s goes right through a %s (its top %.1f, floor %.1f, storey %d)" % [room, kind, top, low, c.y])
				elif not why.is_empty() and not hits:
					print("  a %s high over a %s says '%s'" % [room, kind, why])
	check(bad == 0, "no room goes through what stands there already")
	# A little higher up the slope, where the sand stands into the room.
	b.load_state([])
	await get_tree().physics_frame
	check(b.why_not("pod", spot, 0).is_empty() and b.why_not("big_dome", spot, 0).is_empty(), "and on open sand both still go (%s)" % b.why_not("pod", spot, 0))


## Taking things down while somebody uses them.
func _kick() -> void:
	await empty()
	await home()
	# A guest on the way through the hall while the hall goes.
	var rec := Cafe.fresh()
	rec.open = true
	rec.menu = [{"dish": "grilled_fish", "price": 1, "name": "", "today": false}]
	rec.wait = 0.0
	world.cafe.places[ids.sign] = rec
	me().teleport(inside(0.0, 0.5) + Vector3.UP * 0.2)
	var v: Dictionary = {}
	for i in 400:
		await wait(0.1)
		if not world.cafe.visits.is_empty() and world.cafe.visits.values()[0].phase == "walking":
			v = world.cafe.visits.values()[0]
			break
	check(not v.is_empty(), "a guest is on the way in (%s)" % [rec.shut])
	if not v.is_empty():
		me().teleport(inside(-2.4, -2.2) + Vector3.UP * 0.2)
		await wait(0.3)
		var why := b.take_down(ids.door)
		await wait(0.5)
		check(why.is_empty() and not b.pieces.has(ids.door), "the sea door comes down while they swim at it (%s)" % why)
		var was := ""
		for i in 600:
			await wait(0.1)
			if not world.cafe.visits.has(v.id):
				was = "gone"
				break
			if v.phase != was:
				was = v.phase
				say("   guest %s at %s" % [v.phase, NeighbourPose.read(v.plan).at - Pieces.center(C)])
			if was == "waiting":
				break
		check(was in ["gone", "waiting"], "and the guest finds another way or goes home (%s)" % was)
		world.cafe.guests.send_everyone_home(ids.sign)
	# Sitting in the bubble window when it goes.
	me().teleport(Pieces.center(C + Vector3i(3, 0, 0)) + Vector3(0.9, 0.2, 0.9))
	await wait(0.2)
	face(b._edge_mid(Base.slot_key("bubble_window", C + Vector3i(3, 0, 0), 1)) + Vector3.UP * 0.6)
	await wait(0.2)
	say("window: %s" % me().hands.prompt.replace("\n", " / "))
	await tap("interact")
	await wait(0.6)
	check(me().sitting, "sitting in the bubble window")
	var no := b.take_down(ids.window)
	await wait(1.0)
	check(not me().sitting and b.in_air(Pieces.cell_of(me().global_position + Vector3.UP * 0.2), me().eye()), "the window goes, and we stand in the room (%s, at %s, sitting %s)" % [no, me().global_position - Pieces.center(C), me().sitting])
	# In bed when somebody takes the bed.
	Clock.now = Clock.DAY * 4.8
	me().teleport(Pieces.center(C + Vector3i(3, 0, 0)) + Vector3(0.0, 0.2, 1.25))
	await wait(0.2)
	await look_at_piece(piece("bed"), 0.5)
	say("bed: %s" % me().hands.prompt.replace("\n", " / "))
	Net.set_rule("sleep", false) if Rules.DEFAULTS.has("sleep") else null
	await tap("interact")
	await get_tree().physics_frame
	say("asleep %s" % me().asleep)
	b._request_remove(ids.bed)
	await wait(1.0)
	check(not me().asleep and not b.pieces.has(ids.bed), "the bed goes, and we get up (%s, %s)" % [me().asleep, b.pieces.has(ids.bed)])
	# The hall with the only way to the bedroom, and somebody in the bedroom.
	Clock.now = Clock.DAY * 5.2
	no = b.take_down(ids.hall)
	await wait(0.4)
	print("  hall: '%s' stands %s, doors %s" % [no, b.pieces.has(ids.hall), b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == "sea_door").map(func(p: Base.Piece) -> Array: return [p.cell - C, p.dir])])
	check(b.reef.can_get_in(C + Vector3i(3, 0, 0)) or not b.is_room(C + Vector3i(3, 0, 0)), "nobody is shut in")
	# Standing in a room that goes.
	me().teleport(Pieces.center(C + Vector3i(3, 0, 0)) + Vector3(0.0, 0.2, 0.0))
	await wait(0.3)
	no = b.take_down(ids.bedroom)
	await wait(0.6)
	check(no.is_empty() and me().under and not me().frozen, "take down the room you stand in and you swim (%s)" % no)


## A neighbour in a room of glass that only has its sea door, who works in the dome next to it.
func _neighbour() -> void:
	await empty()
	await home()
	var room := C + Vector3i(0, 0, -2)
	await make("guest_room", "pod", room, 0.0, 0, inside(0.0, -1.0))
	await make("inner_door", "door", C + Vector3i(0, 0, -1), 0.0, 3, inside(0.0, -2.2) + Vector3.UP * 0.2)
	var mid := Pieces.center(room)
	await make("own_door", "sea_door", room, 0.0, 3, mid + Vector3(0, 0.2, 0))
	await make("their_bed", "bed", mid + Vector3(-0.8, 0, 0.1), 0.0, 0, mid + Vector3(0.6, 0.2, 0.6))
	await make("their_light", "jelly_lamp", mid + Vector3(1.0, 0, -0.9), 0.0, 0, mid + Vector3(0.6, 0.2, 0.6))
	await make("their_seat", "stool", mid + Vector3(1.0, 0, 0.9), 0.0, 0, mid + Vector3(0.6, 0.2, 0.0))
	await make("mat", "welcome_mat", mid + Vector3(0.35, 0, -0.75), 0.0, 0, mid + Vector3(0.6, 0.2, 0.6))
	if ids.mat == 0:
		return
	await wait(0.5)
	me().teleport(mid + Vector3(0.6, 0.2, 0.7))
	await wait(0.2)
	await look_at_piece(piece("mat"), 0.0)
	say("the mat says: %s" % me().hands.prompt.replace("\n", " / "))
	check(world.neighbours.check_room(ids.mat).why.is_empty(), "a room with a sea door and a jelly lamp is fit to live in (%s)" % world.neighbours.check_room(ids.mat).why)
	Clock.now = (floorf(Clock.now / Clock.DAY) + 1.0 + 0.08) * Clock.DAY
	check(await until(func() -> bool: return not world.neighbours.homes.is_empty(), 60.0), "and somebody comes in the morning")
	if world.neighbours.homes.is_empty():
		return
	var home_: Dictionary = world.neighbours.homes.values()[0]
	await wait(20.0)
	var at: Vector3 = NeighbourPose.read(home_.plan).at
	say("%s is %s at %s, dry %s" % [home_.who, home_.phase, at - Pieces.center(C), not b.is_wet(at + Vector3.UP * 0.5)])
	check(not b.is_wet(at + Vector3.UP * 0.5), "in a dry place")


## Everybody in a bubble window: no ear, wing or tail goes through the glass. It's a seat for
## one, 0.4 m to either side the ears of most animals would be out in the sea.
func _window() -> void:
	await empty()
	await home()
	var seat := ReefFittings.seat_frame(b, piece("window"))
	var pane := Base._edge_mid(Base.slot_key(ReefHome.WINDOW, piece("window").cell, piece("window").dir))
	var frame := Transform3D(seat.basis, pane)
	var looks: Array[Dictionary] = []
	for animal: String in Wardrobe.ANIMALS:
		looks.append(Wardrobe.of_animal(animal))
	for size: String in Figure.SIZES:
		var one := Wardrobe.of_animal("rabbit")
		one.body = size
		looks.append(one)
	for item: String in Wardrobe.CLOTHES:
		if Wardrobe.CLOTHES[item].slot in ["hat", "back"]:
			var one := Wardrobe.of_animal("fox")
			one.wear = {Wardrobe.CLOTHES[item].slot: [item, 5]}
			looks.append(one)
	me().teleport(inside(0, 0) + Vector3.UP * 0.2)
	var worst := {}
	for look: Dictionary in looks:
		Net.roster[99] = {"name": "Moss", "color": 4, "look": {"character": Wardrobe.tidy(look), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.roster_changed.emit()
		var p: Player = world.players[99]
		p.held = "hand"
		for x: float in [0.0]:
			world.together.snug.rows[ids.window] = [99, 0]
			p.sitting = true
			p.net_position = seat * Vector3(x, 0, 0)
			p.global_position = p.net_position
			p.yaw = seat.basis.get_euler().y
			p.rotation.y = p.yaw
			for i in 8:
				await get_tree().process_frame
			for node: Node in p._critter.find_children("*", "MeshInstance3D", true, false):
				var mi := node as MeshInstance3D
				if mi.mesh == null or not mi.is_visible_in_tree():
					continue
				var to := frame.affine_inverse() * mi.global_transform
				for s in mi.mesh.get_surface_count():
					var points: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
					for n in range(0, points.size(), 5):
						var at := to * points[n]
						var out := -at.z
						if out <= 0.02:
							continue
						var limit := ReefShape.TUBE * pow(sqrt(maxf(0.0, 1.0 - pow(minf(out / ReefFittings.BUBBLE, 1.0), 2.0))), 0.62)
						var over := Vector2(at.x, at.y - ReefShape.TUBE_Y).length() - limit
						if at.y > 0.36 and over > float(worst.get("over", 0.0)):       # lower down is the bench
							worst = {"over": over, "who": look.get("animal", "?"), "wears": look.get("wear", {}), "body": look.get("body", ""), "x": x, "at": at, "part": mi.get_path().get_name(mi.get_path().get_name_count() - 2)}
	Net.roster.erase(99)
	Net.roster_changed.emit()
	print("NOTE through the glass of a bubble window at worst: ", worst)
	check(float(worst.get("over", 0.0)) < 0.03, "nobody comes out through the glass of a bubble window, %d looks (%.2f m)" % [looks.size(), float(worst.get("over", 0.0))])
