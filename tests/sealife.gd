extends "res://tests/base.gd"
## Manta rays and company: they keep off the ground, look the same to everyone, and
## carry you. Run with: tools/test.sh sealife


func _ready() -> void:
	await start()
	b = world.base
	Net.play_solo()
	await wait(0.4)
	world.lurker.set_physics_process(false)
	Net.set_rule("air", 20.0)
	Net.set_rule("hunger", 0.0)
	_fish_shapes()
	_water()
	await _shoal_turns()
	_silver()
	await _routes()
	await _wild_rides()
	await _stingrays()
	await _companion()
	Net.leave()
	await wait(0.2)
	finish()


## Every kind is one light mesh that says what is skin, fin and eye, and no two look alike.
func _fish_shapes() -> void:
	var heavy := ""
	var bare := ""
	var most := 0
	var outlines := {}
	for i in FishDB.LIST.size():
		var s := FishDB.get_species(i)
		var mesh := FishMesh.get_mesh(i)
		var tris := mesh.get_faces().size() / 3
		most = maxi(most, tris)
		var light := FishMesh.get_rough(i)
		if light.get_aabb().size.distance_to(mesh.get_aabb().size) > 0.12 or i < 13 and light.get_faces().size() / 3 > 2600:
			heavy += " %s from afar %d, %s" % [s.id, light.get_faces().size() / 3, light.get_aabb().size]
		if mesh.get_surface_count() != 1 or tris > (13000 if s.has("legend") else 9000):           # of the old ones there's never more than one
			heavy += " %s %d" % [s.id, tris]
		var seen := {}
		var paint: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		for what: Vector2 in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
			seen[int(what.x)] = true
		if s.id == "old_nobody":
			continue                                # there's nothing to see
		if not seen.has(FishKit.Is.SKIN) or not s.id in ["dozeling", "nightbloom", "blind_loach", "old_sunday"] and not seen.has(FishKit.Is.EYE):
			bare += " " + s.id
		var box := mesh.get_aabb()
		if s.get("body", -1) != 0 and not s.has("legend"):      # the star minnow is a sprat in its best clothes, the old ones are somebody we know, only much bigger
			outlines[(box.size * 40.0).round()] = s.id
		# Seen in a kitchen, where nobody paints the eyes afterwards.
		if seen.has(FishKit.Is.EYE) and not Array(paint).any(func(c: Color) -> bool: return c.get_luminance() < 0.1):
			bare += " %s (no pupils)" % s.id
	check(heavy.is_empty(), "each fish is one mesh, the biggest %d triangles%s" % [most, heavy])
	check(bare.is_empty(), "each has a skin, and eyes unless they're shut%s" % bare)
	check(outlines.size() == FishDB.LIST.size() - 1 - Legends.ORDER.size(), "no two kinds have the same outline")
	check(LandedFish.is_special(0, true, false) and LandedFish.is_special(0, false, true) and not LandedFish.is_special(0, false, false)
		and LandedFish.is_special(FishDB.ids().find("moonjaw"), false, false), "a first one, a best one and a dear one are held up with stars")


## Up is always lighter than ahead, down always darker, deeper is darker and night is not grey.
func _water() -> void:
	var good := true
	var jump := 0.0
	for day: float in [0.0, 0.5, 1.0]:
		var last := Color.WHITE
		for i in 44:
			var c := Undersea.colours(i * 2.0, day, 0.0)
			good = good and c[0].get_luminance() > c[1].get_luminance() and c[1].get_luminance() > c[2].get_luminance()
			good = good and c[1].b > c[1].r * 1.6
			if i > 0:
				good = good and c[1].get_luminance() <= last.get_luminance() + 0.0001
				jump = maxf(jump, absf(c[1].b - last.b))
			last = c[1]
	check(good and jump < 0.1, "the water is lightest overhead, darkest below, and gets darker as you go down")
	var env := Environment.new()
	Undersea.dress(env, 8.0, 1.0, 0.0)
	check(env.fog_density > 0.0 and env.fog_light_color.is_equal_approx(Undersea.ahead), "without a screen the haze is simply the water ahead")
	Undersea.leave()


## One of them is startled, and a moment later the whole school swims the same new way.
func _shoal_turns() -> void:
	var shoal := world.shoal
	var school: Dictionary = shoal._schools[0]
	var mates: Array = shoal.fish.values().filter(func(f: Shoal.Fish) -> bool: return f.school == 0)
	await wait(1.0)
	var from: Vector3 = (school.at as Vector3) + (school.vel as Vector3).normalized() * 2.0 + Vector3(0.3, 0, 0)
	shoal._turn_school(school, from)
	var away := ((school.goal as Vector3) - (school.at as Vector3)).normalized()
	await wait(0.9)
	var together := 0
	for f: Shoal.Fish in mates:
		together += int(f.vel.normalized().dot(away) > 0.7 and f.vel.length() > 1.0)
	check(mates.size() >= 6 and together >= mates.size() - 1, "%d of %d turned with the school" % [together, mates.size()])
	var wide := 0.0
	for f: Shoal.Fish in mates:
		wide = maxf(wide, f.pos.distance_to(school.at))
	check(wide < 6.0, "and none is left behind, the last %.1f m from the middle" % wide)


## The big shoals of small fish: the same for everyone, in the water and over the ground, and
## never torn apart.
func _silver() -> void:
	var one := Silver.new()
	var two := Silver.new()
	for s: Silver in [one, two]:
		s.life = world.sealife
		s.set_process(false)
		world.add_child(s)
	var same := true
	var low := INF
	var high := -INF
	var torn := 0.0
	for i in one.bodies.size():
		for step in 60:
			var now := step * 37.0
			var line := one.spine_at(one.bodies[i], now)
			same = same and line == two.spine_at(two.bodies[i], now)
			for j in line.size():
				low = minf(low, line[j].y - world.terrain.height(line[j].x, line[j].z))
				high = maxf(high, line[j].y)
				if j > 0:
					torn = maxf(torn, line[j].distance_to(line[j - 1]))
	check(same and one.bodies.size() >= 4, "%d big shoals swim the same rounds for everyone" % one.bodies.size())
	check(low > 1.0 and high < -1.2 and torn < 4.5, "%.1f m over the ground at least, %.1f m under the waves, %.1f m from one part to the next" % [low, -high, torn])
	one.queue_free()
	two.queue_free()


func _routes() -> void:
	var life := world.sealife
	var peer := Sealife.new()
	peer.world = world
	peer.name = "OtherSea"
	world.add_child(peer)
	peer.set_process(false)
	peer.set_physics_process(false)
	var same := true
	var stars := 0
	var small := 0
	var wide := 0
	var rare_sting := 0
	var other_day := false
	for day in range(1, 162):
		life._day_look(day)
		peer._day_look(day)
		var old := 0
		for animal in life.beasts:
			var twin := peer.beasts[animal.id]
			if animal.look != null:
				same = same and twin.look.seed == animal.look.seed and twin.span() == animal.span() \
					and twin.look.chord == animal.look.chord and twin.look.back == animal.look.back \
					and twin.look.flap == animal.look.flap
				if animal.kind == "manta":
					var span := animal.span()
					old += int(span >= 11.0 and span <= 14.0)
					small += int(span >= 2.0 and span <= 4.0)
					wide += int(span >= 5.8 and span <= 7.0)
				elif animal.span() >= 2.7:
					rare_sting += 1
			if day < 8:
				var t := (day - 0.5) * Clock.DAY + animal.id
				same = same and life.pose(animal, t).is_equal_approx(peer.pose(twin, t))
				if animal.track != null:
					other_day = other_day or life.track_at(animal, t) != animal.track
		stars += int(old == 1)
		same = same and old <= 1
	check(same and other_day, "two sea life instances agree on cards, tracks and positions")
	check(small > 1100 and wide > 225 and stars > 3 and stars < 36 and rare_sting > 50,
		"161 days: %d small mantas, %d wide mantas, %d giant days, %d large stingrays" % [small, wide, stars, rare_sting])
	peer.queue_free()
	life._day_look(Clock.day())
	var shortest := INF
	var longest := 0.0
	var working := true
	for track in life.routes.tracks:
		working = working and track.valid
		shortest = minf(shortest, track.length)
		longest = maxf(longest, track.length)
	check(working and shortest > 700.0 and longest > 1100.0, "%.0f–%.0f m complete tours" % [shortest, longest])

	var hit := 0
	var jumps := 0
	var rolls := 0
	var arch_pass := 0
	var fastest := 0.0
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = World.SOLID
	var space := world.get_world_3d().direct_space_state
	for i in 11:
		var animal := life.beasts[i]
		var tour_day := _giant_day() if i == 9 else 1
		for j in 2000:
			var t := (tour_day - 1) * Clock.DAY + 0.71 * j
			var at := life.pose(animal, t)
			var span := RayLook.wild(i, floori(t / Clock.DAY) + 1, false).span
			fastest = maxf(fastest, at.origin.distance_to(life.pose(animal, t + 0.1).origin) / 0.1)
			jumps += int(at.origin.y > 0.34)
			rolls += int(at.basis.y.y < -0.85)
			ray.from = at * Vector3(-span * 0.5, -span * 0.10, 0)
			ray.to = at * Vector3(span * 0.5, -span * 0.10, 0)
			hit += int(not space.intersect_ray(ray).is_empty())
			var track := life.track_at(animal, t)
			if track.arch != null:
				var local := track.passage * at.origin
				if absf(local.z) < 1.0 and absf(local.x) < 1.0 and at.origin.y < track.arch.floor + 2.8:
					arch_pass += 1
	check(hit == 0 and arch_pass > 0, "wing sweep hits %d solids, %d samples inside an arch" % [hit, arch_pass])
	check(fastest < 7.0 and jumps > 0 and rolls > 0, "%.1f m/s peak, %d breach samples, %d upside-down samples" % [fastest, jumps, rolls])
	await _route_base()


func _route_base() -> void:
	var life := world.sealife
	var track := life.beasts[3].track
	var saved := track.points.duplicate()
	var p := track.points[track.points.size() / 4]
	var hull := Node3D.new()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 42, 12)
	shape.shape = box
	body.add_child(shape)
	hull.add_child(body)
	hull.position = Vector3(p.x, -17, p.z)
	b.add_child(hull)
	await wait(0.35)
	var safe := track.valid
	var shift := 0.0
	var bounds := AABB(hull.position - box.size * 0.5, box.size).grow(track.reach - 0.2)
	for i in track.points.size():
		shift = maxf(shift, RayRoutes.flat(saved[i]).distance_to(RayRoutes.flat(track.points[i])))
		safe = safe and not bounds.has_point(track.points[i])
	check(safe and shift > 5.0, "tour bends %.1f m around a test base at the surface" % shift)
	hull.queue_free()
	await wait(0.35)
	check(saved == track.points, "taking the base down restores the route")


func _wild_rides() -> void:
	var life := world.sealife
	await _ride_for_minute(life.beasts[0], 1)
	await _ride_for_minute(life.beasts[9], _giant_day())
	var manta := life.beasts[9]
	me().teleport(life.seat(manta))
	me().hold_on(manta)
	me().black_out("test")
	await wait(0.3)
	check(me().riding == null, "passing out lets go of a wild ray")
	await wait(3.0)
	check(not me().frozen, "and you wake up")


func _giant_day() -> int:
	var day := 1
	while not RayLook.wild(9, day, false).giant:
		day += 1
	return day


func _ride_for_minute(animal: Sealife.Beast, day: int) -> void:
	var life := world.sealife
	Clock.now = (day - 0.89) * Clock.DAY
	for i in 180:
		var pos := life.pose(animal, Clock.now).origin
		if pos.y < -6.0 and pos.y - world.terrain.height(pos.x, pos.z) > 4.0:
			break
		Clock.now += 3.0
	life._day_look(day)
	life._sample(Clock.now)
	Save.food = 100.0
	me().oxygen = Save.tank_seconds()
	var seat := life.seat(animal)
	me().teleport(seat + Vector3(0, 0.2, 0))
	face(animal.node.position)
	await wait(0.06)
	await tap("interact")
	var from := me().global_position
	var gap := 0.0
	var air := me().oxygen
	var loss := 0.0
	var clear := true
	for i in 60:
		await wait(1.0)
		gap = maxf(gap, me().global_position.distance_to(life.seat(animal)))
		loss = maxf(loss, air - me().oxygen)
		clear = clear and not world.is_rock(me().eye())
	var span := animal.span()
	check(me().riding == animal and gap < 1.7 and clear and from.distance_to(me().global_position) > 75.0,
		"one minute on a %.1f m manta, %.0f m carried, %.2f m from the grip" % [span, from.distance_to(me().global_position), gap])
	check(loss < 0.05, "air on a %.1f m wild manta: %.2f seconds used" % [span, loss])
	await tap("interact")
	await wait(0.25)
	check(me().riding == null and me().swimming, "E lets go")
	Clock.now = Clock.DAY * day + 0.22 * Clock.DAY


func _stingrays() -> void:
	var life := world.sealife
	var animal := life.beasts[Sealife.STING_START]
	var sting := animal.sting
	Clock.now = Clock.DAY * 12.3
	Clock.now += fposmod(43.0 - sting.progress(Clock.now), StingRay.CYCLE)
	life._day_look(Clock.day())
	life._sample(Clock.now)
	var at := animal.node.position
	var bottom := world.terrain.height(at.x, at.z)
	check(sting.stage(Clock.now) == "buried" and at.y < bottom and animal.installed(), "stingray rests beneath the sand")
	var beside := at + Vector3(2.25, -0.05, 0)
	me().teleport(beside)
	face(at + Vector3.UP * 0.12)
	await wait(0.8)
	check(sting.stage(Clock.now) == "buried", "a quiet swimmer can watch it")
	press("forward")
	var flinched := await until(func() -> bool: return sting.stage(Clock.now) == "startled", 2.5)
	let_go()
	await wait(1.3)
	check(flinched and animal.node.position.distance_to(at) > 0.7, "a fast approach startles it off the sand")
	var p := animal.node.position
	me().teleport(p + Vector3(0.6, -0.4, 0))
	face(p)
	Save.bag = [{"species": 0, "weight": 0.29, "value": 5}]
	Save.fish_gifts = 0
	await wait(0.12)
	await tap("bait")
	check(sting.stage(Clock.now) == "fed" and sting.fish_peer == me().id and Save.bag.is_empty() and Save.fish_gifts == 1,
		"B gives one fish to the stingray through the host")
	var first := animal.node.position.distance_to(me().eye())
	await wait(3.5)
	var travel := animal.node.position.distance_to(p)
	var near := animal.node.position.distance_to(me().eye())
	check(travel > 0.35 and near < first + 0.9 and sting.stage(Clock.now) == "fed",
		"the fed stingray glides %.2f m and stays %.2f m from you" % [travel, near])
	Save.fish_gifts = 2
	Save.bag = [{"species": 0, "weight": 0.26, "value": 5}]
	me().teleport(animal.node.position + Vector3(0.65, -0.55, 0))
	await wait(0.2)
	await tap("bait")
	check(me().companion != null and Save.companion.kind == "stingray" and Save.companion.has("look_seed"),
		"a stingray can become a companion")
	if me().companion != null:
		check(me().companion.can_ride() == (animal.span() >= 2.7), "a small stingray follows without a riding prompt")
		Save.companion = {}
		world.share_companion()
	life.set_gone([])
	Save.fish_gifts = 0


	await _large_stingray()


func _large_stingray() -> void:
	var life := world.sealife
	var animal := life.beasts[Sealife.STING_START + 2]
	var day := 1
	while RayLook.wild(animal.id, day, true).span < 2.7:
		day += 1
	Clock.now = (day - 0.7) * Clock.DAY
	Clock.now += fposmod(18.0 - animal.sting.progress(Clock.now), StingRay.CYCLE)
	life._day_look(day)
	life._sample(Clock.now)
	var at := animal.node.position
	me().teleport(at + Vector3(0.2, -0.4, 0))
	face(at)
	Save.fish_gifts = 2
	Save.bag = [{"species": 0, "weight": 0.24, "value": 5}]
	await wait(0.35)
	await tap("bait")
	var friend := me().companion
	check(friend != null and friend.can_ride(), "a large stingray can carry its owner")
	if friend != null:
		var menu: Panels = main.hud.panels
		menu.open("companion")
		await wait(0.12)
		var label := "%.1f m across" % friend.data.span
		var size_printed := false
		for child: Label in menu.find_children("*", "Label", true, false):
			size_printed = size_printed or child.text == label
		var card := menu.get_child(0).get_child(0) as Control
		check(size_printed and card.size == Vector2(900, 600), "companion window shows the size and fits")
		menu.close()
		friend.global_position = Vector3(39, -8, -88)
		await _mount_at(friend.global_position + Vector3.UP * friend.drop(), Vector3.FORWARD)
		check(friend.mounted, "E mounts a large stingray")
		me().dismount()
		Save.companion = {}
		world.share_companion()
	life.set_gone([])
	Save.fish_gifts = 0



func _companion() -> void:
	world.lurker._calm = 999.0
	Save.food = 100.0
	Save.tank_level = 2
	me().oxygen = Save.tank_seconds()
	Save.bag = [{"species": 1, "weight": 0.9, "value": 1}, {"species": 0, "weight": 0.2, "value": 30},
		{"species": 0, "weight": 0.5, "value": 4}, {"species": 2, "weight": 3.0, "value": 5}]
	for i in 3:
		var beast := world.sealife.beasts[i]
		me().teleport(beast.node.global_position - Vector3.UP * 0.8)
		await wait(0.25)
		if i == 0:
			check(me().hands.prompt == "E  Hold on    B  Give it a fish", "gifting shares the wild ride prompt")
		await tap("bait")
		if i == 0:
			check(Save.bag.size() == 3 and Save.bag[1].weight == 0.5, "the lightest fish was picked")
			Save.store()
			Save.fish_gifts = 0
			Save.load_file()
			check(Save.fish_gifts == 1, "gifts are saved before adoption")
	var friend := me().companion
	check(friend != null and Save.bag.size() == 1 and world.sealife.gone.keys() == [2], "three gifts to different mantas tame the last one")
	if friend == null:
		return
	check(not world.sealife.beasts[2].node.visible and Save.companion.kind == "manta"
		and Save.companion.span == world.sealife.beasts[2].span(), "the wild manta leaves its route and keeps its size")
	var legacy := Companion.tidy({"kind": "manta", "name": "Biscuit", "body": 4, "lights": 3})
	check(legacy == {"kind": "manta", "name": "Biscuit", "body": 4, "lights": 3}, "an old companion keeps its name and colours")
	var other := world.sealife.beasts[0]
	me().teleport(other.node.global_position - Vector3.UP * 0.8)
	await wait(0.15)
	await tap("bait")
	check(Save.bag.size() == 1 and world.sealife.gone.size() == 1, "a second friend would be jealous")
	var water := Vector3(39, -8, -88)
	me().teleport(water)
	friend.global_position = water + Vector3(7, -1, 4)
	var from := friend.global_position
	check(await until(func() -> bool: return friend.global_position.distance_to(from) > 2.0 and friend.global_position.distance_to(me().global_position) < 7.0, 6.0), "companion glides after its owner")
	friend.global_position = water + Vector3(94, 0, 0)
	await tap("call")
	check(await until(func() -> bool: return friend.global_position.distance_to(me().global_position) < Companion.REACH, 5.0), "call brings it from over 60 m away")

	me().teleport(water)
	friend.global_position = water - Vector3.UP * friend.drop()
	friend.heading = Vector3.FORWARD
	me().yaw = 0.0
	me().pitch = 0.0
	await tap("interact")
	check(friend.mounted, "E mounts your companion")
	if not friend.mounted:
		return
	me().oxygen = Save.tank_seconds()
	await wait(1.0)
	var ridden_air := Save.tank_seconds() - me().oxygen
	await tap("interact")
	me().oxygen = Save.tank_seconds()
	await wait(1.0)
	var usual_air := Save.tank_seconds() - me().oxygen
	check(not friend.mounted and ridden_air < 0.005 and usual_air > 0.03, "companion ride uses %.2f seconds of air, swimming uses %.2f" % [ridden_air, usual_air])
	await _mount_at(water, Vector3.FORWARD)
	press("forward")
	await wait(0.3)
	var start_speed := me().velocity.length()
	await wait(1.8)
	var normal := me().velocity.length()
	press("sprint")
	await wait(1.4)
	var fast := me().velocity.length()
	var was := friend.heading
	press("right")
	await wait(0.5)
	var angle := rad_to_deg(was.angle_to(friend.heading))
	check(start_speed < 3.0 and absf(normal - 7.0) < 0.2 and absf(fast - 12.0) < 0.2, "glider builds speed, %.1f m/s normal and %.1f m/s fast" % [normal, fast])
	check(angle > 12.0 and angle < 43.0 and absf(friend.bank) > 0.1, "steers in a banked %.0f degree arc" % angle)
	let_go()
	press("back")
	await wait(1.6)
	check(me().velocity.length() < 0.15, "back brakes to a stop")
	let_go()
	await tap("up")
	check(not friend.mounted, "a jump tap gets off")

	var floor_y := world.terrain.height(water.x, water.z)
	await _mount_at(Vector3(water.x, floor_y + 6.0, water.z), Vector3.FORWARD)
	press("down")
	await wait(2.0)
	let_go()
	var gap := friend.global_position.y - world.terrain.height(friend.global_position.x, friend.global_position.z)
	check(friend.mounted and gap > 1.43 and not world.is_rock(me().global_position), "keeps %.2f m clear of the sea floor" % gap)

	var rock := StaticBody3D.new()
	rock.collision_layer = World.ROCK
	rock.position = water + Vector3.FORWARD * 13.0
	var solid := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(16, 8, 2)
	solid.shape = wall
	rock.add_child(solid)
	world.add_child(rock)
	await _mount_at(water, Vector3.FORWARD)
	press("forward")
	await wait(3.5)
	let_go()
	check(friend.mounted and me().global_position.z > rock.position.z + 1.0, "a solid rock wall stops the ride")
	rock.queue_free()

	await _mount_at(Vector3(45, -5.8, -101), Vector3.FORWARD)
	press("forward")
	press("sprint")
	await wait(1.6)
	press("up")
	var leapt := await until(func() -> bool: return friend.airborne, 3.0)
	press("up", false)
	let_go()
	var peak := 0.0
	if leapt:
		while friend.airborne:
			peak = maxf(peak, friend.global_position.y - Ocean.height(friend.global_position.x, friend.global_position.z))
			await get_tree().physics_frame
	check(leapt and peak > 2.0 and peak < 3.5 and friend.mounted, "leaps %.1f m and lands still mounted" % peak)

	var mouth: PackedVector3Array = world.caves.runs[9]
	var enter := (mouth[-2] - mouth[-1]).normalized()
	var outside := mouth[-1] - enter * 5.0
	var warnings: Array[String] = []
	me().angler.message.connect(func(line: String) -> void: warnings.append(line))
	await _mount_at(outside, enter)
	press("forward")
	await wait(4.0)
	let_go()
	check(friend.mounted and not world.caves.is_inside(friend.global_position) and warnings.has("Too tight in here for it"), "stops outside the real cave mouth (%v, speed %.1f, mounted %s)" % [friend.global_position, me().velocity.length(), friend.mounted])
	Save.companion.name = "Kite"
	Save.companion.body = 3
	Save.companion.lights = 1
	world.share_companion()
	Save.store()
	Net.leave()
	await wait(0.1)
	Save.companion = {}
	Save.load_file()
	check(Save.companion.get("name") == "Kite" and Save.companion.get("body") == 3 and Save.profile().companion.lights == 1, "name and colours survive save and load")
	var kept := Save.profile()
	Save.lend({})
	var separate := Save.companion.is_empty()
	Save.come_home()
	Save.lend(kept)
	check(separate and Save.companion.get("name") == "Kite", "server packs keep their own companion")
	Save.come_home()
	Save.world_slot = 2
	Net.play_solo()
	await wait(0.4)
	check(me().companion != null and me().companion.data.name == "Kite" and world.sealife.gone.is_empty(), "companion comes to another world and wild routes reset there")
	if me().companion != null:
		check(await until(func() -> bool:
			var c := me().companion
			return c.open_water(c.global_position) and c._shore.is_finite() and c.global_position.distance_to(c._shore) < 9.0, 5.0), "waits in water while its owner stands on the pier")
		await _turtle(water)
		await _companion_panel()


func _mount_at(at: Vector3, heading: Vector3) -> void:
	me().teleport(at)
	var friend := me().companion
	friend.global_position = at - Vector3.UP * friend.drop()
	friend.heading = heading
	face(me().eye() + heading)
	await tap("interact")


func _turtle(water: Vector3) -> void:
	Save.companion = Companion.tidy({"kind": "turtle"})
	world.share_companion()
	await _mount_at(water, Vector3.FORWARD)
	press("forward")
	await wait(1.4)
	var normal := me().velocity.length()
	press("sprint")
	await wait(0.9)
	var fast := me().velocity.length()
	press("up")
	var leapt := await until(func() -> bool: return me().companion.airborne, 4.0)
	check(me().companion.mounted and absf(normal - 4.0) < 0.2 and absf(fast - 7.0) < 0.2 and not leapt, "turtle swims at %.1f and %.1f m/s and never leaps" % [normal, fast])
	let_go()



func _companion_panel() -> void:
	me().teleport(Scenery.SPAWN)
	var panels: Panels = main.hud.panels
	panels.open("pack")
	await wait(0.12)
	var open_friend := _button(panels, "Your turtle")
	check(open_friend != null, "the pack opens the companion window")
	if open_friend == null:
		return
	open_friend.pressed.emit()
	await wait(0.12)
	var card := panels.get_child(0).get_child(0) as Control
	var fits := card.size == Vector2(900, 600)
	for c: Control in card.find_children("*", "Control", true, false):
		fits = fits and card.get_global_rect().grow(1.0).encloses(c.get_global_rect())
	check(fits, "companion controls fit inside a 900 by 600 window")
	var field: LineEdit = panels.find_children("*", "LineEdit", true, false)[0]
	field.text = "Pebble"
	_button(panels, "Save name").pressed.emit()
	_button(panels, "Mint").pressed.emit()
	check(me().companion.data.name == "Pebble" and me().companion.data.lights == 4, "name and colour reach the animal from the window")
	var release := _button(panels, "Let it go free")
	release.pressed.emit()
	check(release.text == "Really?" and me().companion != null, "letting it go asks first")
	release.pressed.emit()
	check(Save.companion.is_empty() and me().companion == null and _button(panels, "Your turtle") == null, "the second click lets it go and clears the pack button")
	panels.close()


func _button(panel: Control, title: String) -> Button:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == title:
			return button
	return null
