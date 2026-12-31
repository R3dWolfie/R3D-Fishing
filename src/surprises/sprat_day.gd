class_name SpratDay
extends Surprise
## A small dark cloud comes over the pier, and it rains sprats. Take them home, or leave them to the
## gulls, who can't stop: then they're too round to take off, and walk home in the evening. Somewhere
## between the sprats lies one that's made of wood, one for everybody.
##
## Where a sprat falls follows from its number and the day, so only the numbers go over the line.
##
##   state.many    how many fall, state.wood: the last so many of them are made of wood
##   state.gone    numbers that have been picked up or eaten
##   state.gulls   [where from, where to, when it set off, how many it has had, pushes]

const SPECIES := 0
const FROM := 0.056                # parts of the day: the first one falls, and the last
const TO := 0.145
const CLOUD := [0.018, 0.175]
const DINNER := 0.18               # the gulls have seen it
const HOME := 0.56                 # and go home
const FALLS := 1.60                # seconds from the cloud to the ground
const HIGH := 13.0
const POUR := 600                  # that come down round us, again and again, only to look at
const AREA := Rect2(-9.0, -60.0, 18.0, 38.0)
const GULLS := 5
const ROUND := 3                   # sprats until one is quite round
const MOST := 9                    # and no more than that
const WALK := 1.1
const PUSHES := 3
const HOMEWARD := 0.75
const HAT_TOP := 0.98              # of a head with something on it
const STEP := 0.62                 # they stop beside one, not on it
const FLOPS := 9.0
const KEEP := "odd_sprat"
const SPOKEN := ["RAINING", "AFTER", "FOUND", "ROUND_ONES"]
const HOLDS := 0.5                 # how far the arm with the umbrella is up

const RAINING := ["I counted eleven clouds today. That one has fish in it.", "Hold it the other way up. Like this.", "One went down my collar.", "It drank too fast, that cloud. I've seen it before."]
const AFTER := ["My weather sprat fell in there. It's the wooden one.", "It's got a red string. Can you see a red string?", "Do you want a sprat? I've got nineteen."]
const FOUND := ["That's it. Keep it, I've got the other one at home.", "It's right most days. Not on Sundays."]
const ROUND_ONES := ["That gull had nine. It said no to the tenth.", "They can't take off. I pushed one. It thanked me."]

var _fish: MultiMeshInstance3D
var _woods: Array[MeshInstance3D] = []
var _cloud: MeshInstance3D
var _birds: Array[Node3D] = []
var _bodies: Array[MeshInstance3D] = []
var _spots := {}                   # number -> [landing spot, where it bounced or INF]
var _splashed := {}
var _rain: MultiMeshInstance3D
var _crowns: MultiMeshInstance3D
var _plops := 0.0
var _umbrella: MeshInstance3D
var _gone := {}
var _lens: MeshInstance3D            # the one that hit the picture
var _slid := false                   # for pictures: also when it isn't our own eyes
var _hats: Array[MeshInstance3D] = []


static func fits(in_world: World, on: int) -> bool:
	if not Seasons.of(on) in Surprises.SEASONS.sprats:
		return false
	# Bare boards enough for it to be seen, and no rain in the same minute.
	for part: float in [0.04, 0.08, 0.12, 0.16]:
		if Weather.intensity((on - 1 + part) * Clock.DAY) > 0.05:
			return false
	return range(-58, -31, 3).any(func(z: int) -> bool: return pier_free(in_world, z))


func first() -> Dictionary:
	var wood := crowd() + 1
	return {"many": mini(54 + 16 * (crowd() - 1), 134) + wood, "wood": wood, "gone": [], "gulls": []}


func until() -> float:
	return 0.70


# ------------------------------------------------------------------ where they fall

func _rnd(n: int, salt: int) -> float:
	return Weather._roll(day * 211 + n, 900 + salt)


func falls_at(n: int) -> float:
	return at(lerpf(FROM, TO, (n + _rnd(n, 1)) / float(state.many) if n < int(state.many) - int(state.wood) else 0.35 + 0.6 * _rnd(n, 1)))


func is_wood(n: int) -> bool:
	return n >= int(state.many) - int(state.wood)


## [where it comes to rest, where it hit something on the way]. Umbrellas and roofs throw it off to the side.
func spot(n: int) -> Array:
	if _spots.has(n):
		return _spots[n]
	var on_pier := _rnd(n, 2) < 0.62 or is_wood(n)
	var x := lerpf(-1.25, 1.25, _rnd(n, 3)) if on_pier else lerpf(AREA.position.x, AREA.end.x, _rnd(n, 3))
	var z := lerpf(-59.5, -30.5, _rnd(n, 4)) if on_pier else lerpf(-31.0, AREA.end.y, _rnd(n, 4))
	var from := Vector3(x, HIGH, z)
	var hit := _down(from)
	var hop := Vector3.INF
	if hit.y > maxf(Scenery.DECK, world.terrain.height(x, z)) + 1.2:
		hop = hit
		var a := _rnd(n, 5) * TAU
		for i in 8:
			var aside := Vector3(sin(a + i * 0.8), 0, cos(a + i * 0.8)) * (1.9 + 0.3 * i)
			var next := _down(hop + aside + Vector3.UP * 0.3)
			if next.y < hop.y - 1.0:
				hit = next
				break
	# The wooden ones lie on the boards, where one can get at them.
	for i in 40 if is_wood(n) else 0:
		if hop == Vector3.INF and absf(hit.y - Scenery.DECK) < 0.4:
			break
		hop = Vector3.INF
		hit = _down(Vector3(lerpf(-1.2, 1.2, _rnd(n * 41 + i, 7)), HIGH, lerpf(-59.5, -30.5, _rnd(n * 41 + i, 8))))
	_spots[n] = [hit, hop]
	return _spots[n]


func _down(from: Vector3) -> Vector3:
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(from.x, -2.0, from.z), World.SOLID))
	var y: float = hit.position.y if not hit.is_empty() else -2.0
	return Vector3(from.x, maxf(y, -0.2), from.z)


func dry(n: int) -> bool:
	return (spot(n)[0] as Vector3).y > 0.12


func kilos(n: int) -> float:
	return snappedf(lerpf(0.12, 0.3, _rnd(n, 6)), 0.01)


func size(n: int) -> float:
	return FishDB.get_species(SPECIES).length * FishDB.scale_of(SPECIES, kilos(n)) * 1.25       # one looks twice


func _lies(n: int) -> bool:
	return not _gone.has(n) and Clock.now > falls_at(n) + 0.6 and dry(n)


# ------------------------------------------------------------------ the host

func tick(_delta: float) -> void:
	var part := Clock.part()
	_the_one_who_counts()
	if part > DINNER and part < HOME and not world.weather.is_raining():
		_dine()
	elif part >= HOME and not state.gulls.is_empty() and not state.get("home", false):
		_walk_home()


func _the_one_who_counts() -> void:
	var folk: Dictionary = state.get("folk", {})
	if folk.is_empty() and Clock.part() < 0.5 and not state.get("been", false):
		state["been"] = true
		stand("by", somebody(["tilly", "gus", "fern"]), Vector3(-0.75, Scenery.DECK, -33.2), Vector3(0.4, 0, 1))
	elif Clock.part() > 0.6 or world.weather.is_raining() and Clock.part() > TO:
		go_home("by")
	tidy_folk()


func _dine() -> void:
	var birds: Array = state.gulls
	if birds.is_empty():
		var left := range(int(state.many)).filter(func(n: int) -> bool: return _lies(n) and not is_wood(n))
		if left.is_empty():
			return
		for i in mini(GULLS, maxi(1, left.size() / 2)):
			var to: Vector3 = spot(left[i * left.size() / GULLS])[0]
			var from := to + Vector3(-14.0 + 7.0 * i, 9.0, -16.0)
			birds.append([from, _before(from, to), Clock.now + i * 0.7, 0, 0])
		all.share({"gulls": birds})
		return
	for i in birds.size():
		var one: Array = birds[i]
		if one[1] == null or Clock.now < float(one[2]) + _takes(one) + 1.6 or int(one[4]) >= PUSHES or int(one[3]) >= MOST:
			continue
		# Whatever lies here is eaten now, and on it goes to the next.
		var here: Vector3 = one[1]
		var next := -1
		var best := INF
		var had := false
		for n in int(state.many):
			if is_wood(n) or not _lies(n):
				continue
			var gap := (spot(n)[0] as Vector3).distance_to(here)
			if gap < STEP + 0.15 and not had:
				had = true
				state.gone.append(n)
				all.share({"gone": state.gone})
				one[3] = int(one[3]) + 1
				all.happen("munch", i)
			elif gap < best and not birds.any(func(other: Array) -> bool: return other != one and other[1] is Vector3 and (other[1] as Vector3).distance_to(spot(n)[0]) < STEP + 0.35):
				best = gap
				next = n
		if next >= 0:
			birds[i] = [here, _before(here, spot(next)[0]), Clock.now, one[3], one[4]]
			all.share({"gulls": birds})
		elif had:
			all.share({"gulls": birds})
		if next < 0 and not had and int(one[3]) < ROUND and int(one[4]) < PUSHES:
			birds[i][4] = PUSHES                    # still hungry: off it flies
			birds[i][2] = Clock.now
			all.share({"gulls": birds})
		return


## Where to stand to have that one: beside it, on the way there if possible, on bare boards and not
## where another gull or another sprat is.
func _before(from: Vector3, to: Vector3) -> Vector3:
	var way := ((from - to) * Vector3(1, 0, 1)).normalized()
	if way == Vector3.ZERO:
		way = Vector3.RIGHT
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
		var spot_ := _down(to + way.rotated(Vector3.UP, turn) * STEP + Vector3.UP * 0.8)
		if absf(spot_.y - to.y) > 0.25:
			continue
		var bare := range(int(state.many)).all(func(n: int) -> bool: return not _lies(n) or (spot(n)[0] as Vector3).distance_to(spot_) > STEP - 0.08)
		if bare and state.gulls.all(func(one: Array) -> bool: return one[1] == null or (one[1] as Vector3).distance_to(spot_) > 0.7 or (one[1] as Vector3).distance_to(from) < 0.05):
			return spot_
	return to + way * STEP


## In a row, up the pier and home.
func _walk_home() -> void:
	state["home"] = true
	var birds: Array = state.gulls
	var row := range(birds.size()).filter(func(i: int) -> bool: return int(birds[i][4]) < PUSHES)
	row.sort_custom(func(a: int, b: int) -> bool: return where(birds[a]).z > where(birds[b]).z)
	var sets_off := Clock.now
	var before := INF
	for i: int in row:
		var here: Vector3 = where(birds[i])
		if before < INF:
			sets_off += maxf(0.0, 1.5 - (before - here.z)) / HOMEWARD
		before = here.z
		birds[i] = [here, null, sets_off, birds[i][3], birds[i][4]]
	all.share({"gulls": birds})


func _takes(one: Array) -> float:
	if one[1] == null:
		return 60.0
	return maxf(0.6, (one[0] as Vector3).distance_to(one[1]) / (WALK if (one[0] as Vector3).y < 6.0 else 8.0))


## Where a gull is just now.
func where(one: Array) -> Vector3:
	var t := maxf(0.0, Clock.now - float(one[2]))
	var from: Vector3 = one[0]
	if one[1] == null:
		# Home: to the middle of the pier, up to the beach and behind the shop.
		var way := [from, Vector3(0.35, Scenery.DECK, from.z + 1.5), Vector3(0.35, Scenery.DECK, -29.0), ground(-3.0, -24.0), ground(-11.0, -15.5)]
		var go := t * HOMEWARD
		for i in range(1, way.size()):
			var step: float = (way[i] as Vector3).distance_to(way[i - 1])
			if go <= step:
				return (way[i - 1] as Vector3).lerp(way[i], go / maxf(step, 0.01))
			go -= step
		return way[-1]
	return from.lerp(one[1], smoothstep(0.0, 1.0, t / _takes(one)))


func words(_slot: String, turn: int, peer: int) -> String:
	var lines := RAINING if Clock.part() < TO else AFTER
	if all.own(peer).get("wood", false):
		lines = FOUND
	elif state.gulls.any(func(one: Array) -> bool: return int(one[3]) >= ROUND):
		lines = ROUND_ONES
	return lines[turn % lines.size()]


func asked(peer: int, p: Player, what: String, arg: Variant) -> void:
	match what:
		"talk": answer(peer, p, arg)
		"take":
			if arg is not int or arg < 0 or arg >= int(state.many) or not _lies(arg) or not close(p, spot(arg)[0]):
				return
			if is_wood(arg) and all.own(peer).get("wood", false):
				all.tell(peer, "You've got one. That one's for somebody else")
				return
			state.gone.append(arg)
			all.share({"gone": state.gone})
			if is_wood(arg):
				all.set_own(peer, "wood", true)
				all.give(peer, {KEEP: 1}, "This one's made of wood. It has a red nose")
			else:
				all.happen("took", [peer, arg])
		"push":
			if arg is int and arg >= 0 and arg < state.gulls.size() and int(state.gulls[arg][3]) >= ROUND and int(state.gulls[arg][4]) < PUSHES and close(p, where(state.gulls[arg])):
				_push(arg, p)


func _push(i: int, p: Player) -> void:
	var one: Array = state.gulls[i]
	var here := where(one)
	var way := here - world.isles.player_pos(p)
	way.y = 0.0
	var to := here + way.normalized() * 1.3
	if absf(to.x) > 1.3 and here.y > 1.0:
		to.x = 1.3 * signf(to.x)
	to = _down(to + Vector3.UP * 1.2)
	if to.y < 0.12:
		to = here
	var birds: Array = state.gulls
	birds[i] = [here, to, Clock.now, one[3], int(one[4]) + 1]
	all.share({"gulls": birds})
	all.happen("push", i)
	if int(birds[i][4]) >= PUSHES:
		all.tell(p.id, "There it goes")


# ------------------------------------------------------------------ paws

func hands(h: Hands, _delta: float) -> bool:
	var p := h.player
	if _fish == null or p.swimming or not AREA.grow(4.0).has_point(Vector2(p.global_position.x, p.global_position.z)):
		return talk(h)
	for i in state.gulls.size():
		if int(state.gulls[i][3]) >= ROUND and int(state.gulls[i][4]) < PUSHES and i < _birds.size():
			if offer(h, _birds[i].position + Vector3.UP * 0.3, "E  Give it a push\nIt's had %d sprats and can't take off" % int(state.gulls[i][3]), REACH, 0.95):
				if Controls.tapped("interact"):
					p.swing()
					all.ask("push", i)
				return true
	var eye := p.eye()
	var look := -p.look_basis().z
	var best := 0.955
	var found := -1
	for n in int(state.many):
		if _gone.has(n) or Clock.now < falls_at(n) + FALLS:
			continue
		var to := (spot(n)[0] as Vector3) + Vector3.UP * 0.08 - eye
		var gap := to.length()
		if gap < REACH and look.dot(to / gap) > best and dry(n):
			best = look.dot(to / gap)
			found = n
	if found < 0:
		return talk(h)
	h.keys = ""
	h.prompt = "E  Pick up the wooden one" if is_wood(found) else "E  Pick up the sprat"
	if Controls.tapped("interact"):
		if is_wood(found) and not Save.room_for({KEEP: 1}):
			h._say("Your pack is full")
		elif not is_wood(found) and Save.fish_room() <= 0:
			h._say("Your tackle box is full")
		else:
			p.swing()
			all.ask("take", found)
	return true


# ------------------------------------------------------------------ what it looks like

func _ready() -> void:
	if Net.dedicated:
		return
	_fish = MultiMeshInstance3D.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = FishMesh.get_mesh(SPECIES)
	_fish.multimesh = many
	_fish.material_override = FishLook.skin(1.0, true)
	_fish.custom_aabb = AABB(Vector3(-14, -2, -64), Vector3(28, 24, 48))
	add_child(_fish)
	if DisplayServer.get_name() != "headless":
		_make_rain()
	_cloud = mesh(self, SpratLooks.cloud(), Vector3.ZERO, 260.0)
	_cloud.hide()


func changed(keys: Array) -> void:
	super.changed(keys)
	if "gone" in keys:
		_gone.clear()
		for n: int in state.gone:
			_gone[n] = true
	if Net.dedicated or _fish == null:
		return
	if "many" in keys and _fish.multimesh.instance_count != int(state.many) - int(state.wood):
		_fish.multimesh.instance_count = int(state.many) - int(state.wood)
		for i in int(state.wood):
			_woods.append(mesh(self, SpratLooks.wooden(), Vector3.ZERO, 60.0))
	while _birds.size() < state.get("gulls", []).size():
		var one := Node3D.new()
		add_child(one)
		_birds.append(one)
		_bodies.append(mesh(one, OddLooks.gull(0), Vector3.ZERO, 100.0))
		for side: float in [-1.0, 1.0]:
			var wing := mesh(one, OddLooks.gull_wing(), Vector3(0.10 * side, 0.27, 0.02), 80.0)
			wing.name = "Wing%d" % int(side)
			wing.scale.x = side


func happened(what: String, arg: Variant) -> void:
	match what:
		"took":
			if arg is Array and arg[0] == Net.my_id():
				Save.receive_fish(SPECIES, kilos(arg[1]))
				Sfx.play("pickup", -10.0, 1.2)
		"munch":
			if arg is int and arg < _birds.size():
				Surprises.sound("gulp", _birds[arg].position, -14.0, 1.5, 22.0)
		"push":
			if arg is int and arg < _birds.size():
				Surprises.sound("paws", _birds[arg].position, -8.0, 1.3, 24.0)


func draw(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _fish == null or not state.has("many"):
		return
	_draw_cloud()
	_draw_fish()
	_on_the_lens(cam)
	_hang_about()
	_draw_gulls(delta)
	_dress_umbrella()


func _draw_cloud() -> void:
	var part := Clock.part()
	_cloud.visible = part > float(CLOUD[0]) and part < float(CLOUD[1])
	if not _cloud.visible:
		return
	var comes := smoothstep(float(CLOUD[0]), FROM - 0.004, part)
	var goes := smoothstep(TO + 0.004, float(CLOUD[1]), part)
	_cloud.position = Vector3(lerpf(SeaGate.AT.x * 0.32, 0.0, comes) + 90.0 * goes, HIGH + 0.5 + 0.3 * sin(Clock.now * 0.8) + 34.0 * (1.0 - comes), lerpf(SeaGate.AT.z * 0.32, -51.0, comes) - 50.0 * goes)
	var shakes := 1.0 + 0.02 * sin(Clock.now * 9.0) if part > FROM and part < TO else 1.0
	_cloud.scale = Vector3(1.0, shakes, 1.35) * (0.35 + 0.65 * minf(comes * 1.6, 1.0)) * (1.0 - 0.7 * goes)


func _draw_fish() -> void:
	var tails := int(state.many) - int(state.wood)
	if _fish.multimesh.instance_count != tails:
		_fish.multimesh.instance_count = tails
	var now := Clock.now
	for n in int(state.many):
		var t := now - falls_at(n)
		var shown := t > 0.0 and not _gone.has(n)
		var at_ := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
		if shown:
			at_ = _pose(n, t)
			if t > FALLS and not dry(n):
				if not _splashed.has(n) and t < FALLS + 0.5:
					_splashed[n] = true
					var in_: Vector3 = spot(n)[0]
					WaterLooks.splash(self, Vector3(in_.x, Ocean.height(in_.x, in_.z), in_.z), 0.35)
					Surprises.sound("plop", in_, -12.0, 1.4, 30.0)
				at_.origin.y = -50.0
			elif t > FALLS and not _splashed.has(n):
				_splashed[n] = true
				if t < FALLS + 0.5:
					Surprises.sound("snow_pat", spot(n)[0], -9.0, 1.4 + 0.3 * _rnd(n, 9), 26.0)
		if n < tails:
			_fish.multimesh.set_instance_transform(n, at_)
		elif n - tails < _woods.size():
			_woods[n - tails].visible = shown and at_.origin.y > -40.0
			_woods[n - tails].transform = at_
	_pour(get_viewport().get_camera_3d())


## One hits the picture, once a shower, and slides off it. Not for those who like it calm.
func _on_the_lens(cam: Camera3D) -> void:
	var t := (Clock.part() - lerpf(FROM, TO, 0.30 + 0.3 * _rnd(1, 31))) * Clock.DAY
	var out := cam == world.me.camera if world.me != null else false
	var shown: bool = t > 0.0 and t < 2.6 and (out or _slid) and float(Settings.now.shake) > 0.05 and not world.mood.depth > 0.0 and AREA.grow(6.0).has_point(Vector2(cam.global_position.x, cam.global_position.z))
	if shown and _lens == null:
		_lens = mesh(self, FishMesh.get_mesh(SPECIES), Vector3.ZERO, 10.0, FishLook.skin(1.0, true))
		Sfx.play("paws", -8.0, 0.8)
		if world.me != null:
			world.me.shake = maxf(world.me.shake, 0.25)
	if _lens == null:
		return
	_lens.visible = shown
	if shown:
		# It sticks for a moment, looks in, and slides down with a little turn.
		var slide := pow(clampf((t - 0.7) / 1.9, 0.0, 1.0), 1.8)
		var splat := 1.0 + 0.5 * exp(-t * 9.0)
		_lens.global_transform = cam.global_transform * Transform3D(Basis(Vector3.BACK, 0.35 - slide * 1.1) * Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(0.10, 0.17 * splat, 0.17 * splat)), Vector3(0.05 + 0.05 * slide, 0.05 - 0.40 * slide, -0.24))


## Some don't come all the way down: one hangs over a lamp, one lies on somebody's hat. After a
## while it slips, hops once on the boards, and is off into the sea.
func _hang_about() -> void:
	var perches: Array = []                # [where, how it hangs, which way it goes]
	for n in world.bay.hung:
		if perches.size() < 4 and n % 2 == day % 2 and world.bay.lamp_fits(n):
			var top := world.bay.lamp_top(n)
			perches.append([Transform3D(Basis(Vector3.UP, PI * 0.5), top + Vector3(signf(top.x) * BayLooks.HINGE.x * 0.5, BayLooks.HINGE.y + 0.13, 0)), signf(top.x)])
	var heads: Array = []
	for p: Player in world.players.values():
		if not p.local and AREA.has_point(Vector2(p.net_position.x, p.net_position.z)) and Sweet.body_of(p) != null:
			heads.append(Sweet.body_of(p))
	for c: Critter in heads.slice(0, 8):
		var head := c.head.global_transform.orthonormalized()
		perches.append([Transform3D(head.basis * Basis(Vector3.UP, 1.3), head * Vector3(-0.06, HAT_TOP, 0.0)), 1.0 if head.origin.x > 0.0 else -1.0])
	for i in maxi(perches.size(), _hats.size()):
		if i >= _hats.size():
			_hats.append(mesh(self, FishMesh.get_mesh(SPECIES), Vector3.ZERO, 60.0, FishLook.skin(1.0, true)))
		var t := Clock.now - at(lerpf(FROM, TO, 0.10 + 0.09 * i))
		var stays := 34.0 + 9.0 * i
		_hats[i].visible = i < perches.size() and t > -FALLS and t < stays + 1.9
		if not _hats[i].visible:
			continue
		var on: Transform3D = perches[i][0]
		var out: float = perches[i][1]
		var flap := sin(t * 11.0) * 0.45 * float(fposmod(t, 4.0) < 0.9)
		var lies := on.basis * Basis(Vector3.UP, flap) * Basis(Vector3.BACK, PI * 0.5 + 0.12 * sin(t * 1.3))
		var here := on.origin
		if t < 0.0:
			var f := 1.0 + t / FALLS
			here += Vector3.UP * HIGH * (1.0 - f * f)
			lies = lies * Basis(Vector3.RIGHT, 5.0 * (1.0 - f))
		elif t > stays:
			# Slips off to the water side.
			var f := t - stays
			var edge := 1.75 * out - here.x
			here += Vector3(edge * minf(f / 0.7, 1.0) + out * maxf(f - 0.7, 0.0) * 0.8, 0.35 * sin(minf(f / 0.5, 1.0) * PI) - 4.6 * maxf(f - 0.25, 0.0) ** 2, 0)
			here.y = maxf(here.y, Ocean.height(here.x, here.z) - 0.6)
			lies = lies * Basis(Vector3.RIGHT, f * 6.0)
			if here.y < Ocean.height(here.x, here.z) and not _splashed.has("hat%d" % i):
				_splashed["hat%d" % i] = true
				WaterLooks.splash(self, Vector3(here.x, Ocean.height(here.x, here.z), here.z), 0.4)
				Surprises.sound("plop", here, -11.0, 1.3, 26.0)
		_hats[i].global_transform = Transform3D(lies * Basis.from_scale(Vector3.ONE * 0.40), here)


## Round whoever looks it pours. All of these fall in the shader (odd_rain.gdshaderinc), and what the
## roofs and the ground are like there comes from the rain.
func _pour(cam: Camera3D) -> void:
	if _rain == null:
		return
	var on: bool = Clock.now > at(FROM) - 1.0 and Clock.now < at(TO) + 6.0 and not world.mood.depth > 0.0
	for node_: MultiMeshInstance3D in [_rain, _crowns]:
		node_.visible = on
	if not on:
		return
	var eye := cam.global_position
	world.weather._update_heights(eye)
	for node_: MultiMeshInstance3D in [_rain, _crowns]:
		var look: ShaderMaterial = node_.material_override
		look.set_shader_parameter("now", Clock.now)
		look.set_shader_parameter("eye", eye)
		look.set_shader_parameter("from_to", Vector2(at(FROM), at(TO)))
		look.set_shader_parameter("floors", world.weather._heights)
		look.set_shader_parameter("floors_from", Vector2(world.weather._origin))
	_plops -= get_process_delta_time()
	if _plops <= 0.0 and Clock.now > at(FROM) + FALLS and Clock.now < at(TO) + FALLS and Vector2(eye.x, eye.z + 45.0).length() < 45.0:
		_plops = randf_range(0.05, 0.16)
		var by := Vector3(eye.x + randf_range(-9, 9), 0.0, eye.z + randf_range(-10, 4))
		if randf() < 0.3 and absf(eye.x) < 5.0:
			Surprises.sound("snow_pat", Vector3(randf_range(-1.2, 1.2), Scenery.DECK, by.z), -13.0, randf_range(1.3, 1.8), 22.0)
		elif world.terrain.height(by.x, by.z) < -0.3:
			SeaRipples.touch(by, 0.30, -16.0, 6.0)
			Surprises.sound("plop", by, -17.0, randf_range(1.2, 1.9), 24.0)


func _make_rain() -> void:
	for crown_ in 2:
		var node_ := MultiMeshInstance3D.new()
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = SpratLooks.crown() if crown_ else SpratLooks.sprat()
		many.instance_count = POUR if float(Settings.now.distance) >= 0.9 else POUR / 2
		for i in many.instance_count:
			many.set_instance_transform(i, Transform3D.IDENTITY)
			many.set_instance_custom_data(i, Color(Weather._roll(i, 71), Weather._roll(i, 72), 0, 0))
		node_.multimesh = many
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/odd_crown.gdshader") if crown_ else preload("res://shaders/odd_rain.gdshader")
		look.render_priority = 2 * crown_              # splashes lie on the sea, so they come after it
		node_.material_override = look
		node_.custom_aabb = AABB(Vector3(-600, -20, -600), Vector3(1200, 60, 1200))
		node_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node_.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		node_.hide()
		add_child(node_)
		if crown_:
			_crowns = node_
		else:
			_rain = node_


## Down it comes, off an umbrella if there is one, and then it hops about until it's tired.
func _pose(n: int, t: float) -> Transform3D:
	var rest: Vector3 = spot(n)[0]
	var hop: Vector3 = spot(n)[1]
	var yaw := _rnd(n, 7) * TAU
	var big := 1.0 if is_wood(n) else size(n)
	if t < FALLS:
		var f := t / FALLS
		var to := hop if hop.is_finite() else rest
		var here := Vector3(to.x, HIGH + 1.0, to.z).lerp(to, f * f)
		if hop.is_finite() and f > 0.80:
			# The last bit is the way down from the umbrella.
			var g := (f - 0.80) / 0.20
			here = hop.lerp(rest, g) + Vector3.UP * 1.2 * sin(PI * g * 0.9)
		return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -1.2 + 5.0 * f) * Basis.from_scale(Vector3.ONE * big), here)
	var tired := 1.0 - smoothstep(0.0, FLOPS + 5.0 * _rnd(n, 8), t - FALLS)
	var beat := (t - FALLS) * (2.1 + _rnd(n, 9)) + _rnd(n, 5)
	var up := absf(sin(beat * PI)) * 0.26 * tired if not is_wood(n) else absf(sin(beat * PI)) * 0.10 * maxf(0.0, 1.0 - (t - FALLS))
	var turn := floorf(beat) * 0.9 * tired
	var lies := Basis(Vector3.UP, yaw + turn) * Basis(Vector3.BACK, PI * 0.5 if not is_wood(n) else 0.0)
	var bend := sin(beat * TAU) * 0.35 * tired
	return Transform3D(lies * Basis(Vector3.UP, bend) * Basis.from_scale(Vector3.ONE * big), rest + Vector3.UP * (up + (0.055 if not is_wood(n) else 0.0)))


func _draw_gulls(delta: float) -> void:
	for i in mini(_birds.size(), state.gulls.size()):
		var one: Array = state.gulls[i]
		var t := Clock.now - float(one[2])
		var bird := _birds[i]
		var here := where(one)
		var off: bool = int(one[4]) >= PUSHES and t > 0.0
		var had := int(one[3])
		_bodies[i].mesh = OddLooks.gull(2 if had >= ROUND else (1 if had > 0 else 0))
		var next := where([one[0], one[1], float(one[2]) - 0.2, one[3], one[4]])
		var way := next - here
		var air := 0.0
		if off:
			# Up and away over the water, heavily.
			air = minf(t * (0.9 + t * 0.18), 40.0)
			way = Vector3(-0.4 + 0.3 * i, 0, -1)
			here += way * t * (1.2 + t * 0.35)
		elif int(one[4]) > 0 and t < _takes(one):
			air = 0.55 * sin(PI * clampf(t / _takes(one), 0.0, 1.0))
		elif one[0] is Vector3 and (one[0] as Vector3).y > 6.0 and t < _takes(one):
			air = 0.01
		bird.visible = not (off and t > 22.0)
		bird.position = here + Vector3.UP * air
		var walks := Vector2(way.x, way.z).length() > 0.02
		if walks:
			bird.rotation.y = lerp_angle(bird.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-7.0 * delta))
		var flaps := air > 0.0
		bird.rotation.z = 0.0 if flaps or not walks else sin(Clock.now * 11.0 + i) * (0.09 if had < ROUND else 0.20)
		var pecks := not walks and not flaps and had < ROUND
		_bodies[i].rotation.x = -0.45 * maxf(0.0, sin(Clock.now * 5.0 + i * 2.0)) if pecks else 0.0
		for side: float in [-1.0, 1.0]:
			var wing: MeshInstance3D = bird.get_node("Wing%d" % int(side))
			wing.visible = flaps
			wing.position.x = (0.10 if had < ROUND else 0.17) * side
			wing.rotation.z = side * sin(Clock.now * (13.0 if had < ROUND else 26.0) + i) * 0.7


## They hold it up with one paw, the wrong way round. It gets full.
func _dress_umbrella() -> void:
	var actor: NeighbourActor = actors.get("by")
	if actor == null or actor.critter == null:
		return
	if _umbrella == null or not is_instance_valid(_umbrella):
		_umbrella = mesh(actor.critter.hand, SpratLooks.umbrella(), Vector3.ZERO, 60.0)
		_umbrella.rotation.x = -HOLDS
		for i in 5:
			var one := mesh(_umbrella, FishMesh.get_mesh(SPECIES), Vector3(sin(i * 2.4) * 0.20, 0.99 + 0.05 * i, cos(i * 2.4) * 0.20), 40.0, FishLook.skin(1.0, true))
			one.name = "In%d" % i
			one.rotation = Vector3(0.9 * sin(i * 1.7), i * 1.9, 1.2)
			one.scale = Vector3.ONE * 0.42
	for i in 5:
		(_umbrella.get_node("In%d" % i) as Node3D).visible = Clock.part() > lerpf(FROM, TO, 0.25 + 0.15 * i)


func pose(_delta: float) -> void:
	var actor: NeighbourActor = actors.get("by")
	if actor != null and actor.critter != null:
		actor.critter.working = -HOLDS


# ------------------------------------------------------------------ what the wooden one knows

## Whether there's rain in what's left of today.
static func forecast() -> String:
	var part := Clock.part()
	if Weather.intensity(Clock.now) > 0.12:
		return "It says: rain. It's quite sure"
	for i in 40:
		var then := part + (1.0 - part) * (i + 1) / 40.0
		if Weather.intensity((floorf(Clock.now / Clock.DAY) + then) * Clock.DAY) > 0.12:
			if then - part < 0.08:
				return "It says: rain any minute"
			return "It says: rain %s" % ("before noon" if then < 0.34 else ("in the afternoon" if then < 0.62 else "tonight"))
	return "It says: no rain today"
