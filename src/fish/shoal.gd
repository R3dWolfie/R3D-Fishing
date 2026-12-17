class_name Shoal
extends Node3D
## Every fish in the bay. The host moves them; the others get positions ten
## times a second. A hook in the water is something nearby fish can find.

signal fish_hooked(peer: int, id: int, depth: float)
signal caught(species: int, weight: float)                       # this player
signal someone_caught(who: String, species: int, weight: float)
signal came_twice(species: int, weight: float)                   # and another one
signal stolen_from_me()
signal someone_robbed(who: String)
signal followed()

enum Mode { SWIM, LURED, NIBBLE, BITE, HOOKED, FLEE }

const SNAPSHOT_EVERY := 0.1
const SNAP_UNITS := 50.0             # two centimetres, covers the whole map
const RESPAWN_AFTER := Vector2(12, 25)
const BITE_GRACE := 2.8          # the longest bite window plus room for a slow connection


class Fish:
	var id := 0
	var species := 0
	var weight := 0.0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var home := Vector3.ZERO
	var goal := Vector3.ZERO
	var goal_left := 0.0
	var mode := Mode.SWIM
	var peer := 0
	var timer := 0.0
	var nibbles := 0
	var bite_rate := 1.0
	var school := -1
	var offset := Vector3.ZERO
	var isle := -1
	var nursery := false


var world: World
var fish := {}                   # host only: id -> Fish
var views := {}                  # id -> FishView
var rng := RandomNumberGenerator.new()
var _schools: Array = []         # [{home, goal, left}]
var _waits := {}                 # peer -> seconds the hook has been ignored
var _hook_was := {}              # peer -> hook depth at the last look
var _next_id := 1
var _snap_left := 0.0
var _lure_left := 0.0
var _follow_left := 1.0
var _respawns: Array = []        # [{species, school, left}]


func start() -> void:
	## Host: fill the bay.
	rng.randomize()
	for i in FishDB.LIST.size():
		var s := FishDB.get_species(i)
		var school := -1
		for n in int(s.count):
			if s.school and n % 8 == 0:
				var home := _home_for(i)
				_schools.append({"home": home, "goal": home, "left": 0.0})
				school = _schools.size() - 1
			_add_fish(i, school)
		if s.has("isle") and world.isles.sites.has(s.isle):
			for j in 3:
				_add_fish(i, -1, s.isle)
			if s.isle == 2:
				for j in 2:
					_add_fish(i, -1, s.isle, true)


func clear() -> void:
	for v: FishView in views.values():
		v.queue_free()
	views.clear()
	fish.clear()
	_schools.clear()
	_waits.clear()
	_respawns.clear()
	_next_id = 1


## A place to live. With `around` it's near a player but out of sight.
func _home_for(species: int, around := Vector3.INF) -> Vector3:
	var band: Vector2 = FishDB.get_species(species).depth
	if FishDB.get_species(species).get("cave", false):
		var spots := world.caves.fish_spots
		if around == Vector3.INF:
			return spots[rng.randi() % spots.size()]
		for attempt in 12:
			var p := spots[rng.randi() % spots.size()]
			if p.distance_to(around) < 95.0 and p.distance_to(around) > 12.0:
				return p
		return Vector3.INF
	for attempt in 60 if around != Vector3.INF else 0:
		var a := rng.randf() * TAU
		var r := rng.randf_range(38.0, 75.0)
		var p := Vector2(around.x + cos(a) * r, around.z + sin(a) * r)
		var ground := -world.terrain.height(p.x, p.y)
		if ground > band.x + 2.0:
			return Vector3(p.x, -rng.randf_range(band.x, minf(band.y, ground - 1.0)), p.y)
	if around != Vector3.INF:
		return Vector3.INF
	for attempt in 200:
		var near := rng.randf() < 0.65
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (32.0 if near else 125.0)
		var c := Vector2(0, -78) if near else Vector2.ZERO
		var p := c + Vector2(cos(a), sin(a)) * r
		var ground := -world.terrain.height(p.x, p.y)
		if ground > band.x + 2.0:
			return Vector3(p.x, -rng.randf_range(band.x, minf(band.y, ground - 1.0)), p.y)
	return Vector3(0, -(band.x + band.y) * 0.5, -100)


func _add_fish(species: int, school: int, isle := -1, nursery := false) -> void:
	var f := Fish.new()
	var w: Vector2 = FishDB.get_species(species).weight
	f.id = _next_id
	_next_id = _next_id % 65000 + 1
	f.species = species
	f.weight = snappedf(lerpf(w.x, w.y, pow(rng.randf(), 1.8)), 0.01)
	f.school = school
	f.isle = isle
	f.nursery = nursery
	if isle >= 0:
		var site: IsleSite = world.isles.sites.get(isle)
		if site == null:
			return
		f.home = site.ground(Vector2(-2, -4)) + Vector3.UP * 0.92 if nursery else site.secret
		f.home = _wander(f.home, species)
	else:
		f.home = _home_for(species) if school < 0 else _schools[school].home
	f.offset = Vector3(rng.randf_range(-2, 2), rng.randf_range(-0.8, 0.8), rng.randf_range(-2, 2)) if school >= 0 else Vector3.ZERO
	f.pos = f.home + f.offset
	f.goal = f.pos
	fish[f.id] = f
	_spawn.rpc(f.id, species, f.weight, f.pos)


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	for s: Dictionary in _schools:
		s.left -= delta
		if s.left <= 0.0:
			s.left = rng.randf_range(3.0, 7.0)
			s.goal = _wander(s.home, 0)
	_lure_left -= delta
	if _lure_left <= 0.0:
		_lure_left = 0.5
		for p: Player in world.players.values():
			_lure(p)
	for f: Fish in fish.values():
		_step(f, delta)
	for r: Dictionary in _respawns.duplicate():
		r.left -= delta
		if r.left <= 0.0:
			_respawns.erase(r)
			_add_fish(r.species, r.school, r.get("isle", -1), r.get("nursery", false))
	_follow_left -= delta
	if _follow_left <= 0.0:
		_follow_left = 1.0
		_follow_players()
	_snap_left -= delta
	if _snap_left <= 0.0:
		_snap_left = SNAPSHOT_EVERY
		_send_snapshot()


## Fish nobody is near move house to where somebody is.
func _follow_players() -> void:
	var people: Array = world.players.values()
	if people.is_empty():
		return
	var moved := 0
	for f: Fish in fish.values():
		if f.mode != Mode.SWIM or f.school >= 0 or f.isle >= 0:
			continue
		var near := INF
		for p: Player in people:
			near = minf(near, Vector2(p.global_position.x - f.pos.x, p.global_position.z - f.pos.z).length())
		if near > 135.0:
			var home := _home_for(f.species, people.pick_random().global_position)
			if home != Vector3.INF:
				f.home = home
				f.pos = home
				f.goal = home
				moved += 1
				if moved >= 6:
					break
	for s: Dictionary in _schools:
		var near := INF
		for p: Player in people:
			near = minf(near, Vector2(p.global_position.x - s.home.x, p.global_position.z - s.home.z).length())
		if near > 135.0:
			var home := _home_for(0, people.pick_random().global_position)
			if home != Vector3.INF:
				s.home = home
				s.goal = home
				for f: Fish in fish.values():
					if f.school >= 0 and _schools[f.school] == s and f.mode == Mode.SWIM:
						f.pos = home + f.offset


func _wander(home: Vector3, species: int) -> Vector3:
	if FishDB.get_species(species).get("cave", false):
		return home + Vector3(rng.randf_range(-4, 4), rng.randf_range(-1, 1), rng.randf_range(-4, 4))
	var band: Vector2 = FishDB.get_species(species).depth
	var radius := 4.3 if FishDB.get_species(species).has("isle") else 13.0
	var p := home + Vector3(rng.randf_range(-radius, radius), 0, rng.randf_range(-radius, radius))
	var ground := -world.terrain.height(p.x, p.z)
	if ground < band.x + 1.0:
		return home
	p.y = -rng.randf_range(band.x, minf(band.y, ground - 0.8))
	return p


## Can this fish be caught on this hook?
func wants(species: int, hook_depth: float, glow: bool, caved := false) -> bool:
	var s := FishDB.get_species(species)
	if s.get("cave", false) != caved:
		return false
	if s.glow and not glow:
		return false
	return hook_depth > s.depth.x - 1.0 and hook_depth < s.depth.y + 1.5


func _lure(p: Player) -> void:
	if p.line == Player.Line.NONE or p.hook.y > world.base.water_level(p.hook) - 0.5:
		_waits.erase(p.id)
		return
	var sinking := absf(p.hook.y - _hook_was.get(p.id, 0.0)) > 0.4
	_hook_was[p.id] = p.hook.y
	if p.line != Player.Line.OUT or p.held != "rod" or p.swimming or sinking:
		return      # nothing bites a hook that is still on its way down
	for f: Fish in fish.values():
		if f.peer == p.id:
			return
	var rod: Dictionary = Rods.LIST[p.rod_id]
	var special: String = rod.get("special", "")
	var rate: float = rod.bite
	if special == "night" and Clock.is_night():
		rate *= 1.6
	_waits[p.id] = _waits.get(p.id, 0.0) + (1.4 if p.lure else 0.5) * rate
	# The longer the hook hangs there, the further away fish notice it.
	var reach: float = 5.0 + _waits[p.id] * 2.2
	var caved := world.caves.is_inside(p.hook)
	var scout := p.hook + Rods.SECOND_FLOAT
	var use_scout := special == "double" and not caved and world.base.pool_at(p.hook) == null and world.base.is_wet(scout)
	var best: Fish = null
	var best_score := INF
	for f: Fish in fish.values():
		if f.mode != Mode.SWIM or not wants(f.species, -p.hook.y, p.glow_bait, caved):
			continue
		if f.isle >= 0 and (f.nursery or not world.isles.quests.allows_hook(p.id, f.isle) or f.home.distance_squared_to(p.hook) > 15.0 * 15.0):
			continue
		var s := FishDB.get_species(f.species)
		var d := f.pos.distance_to(p.hook)
		if use_scout:
			d = minf(d, f.pos.distance_to(scout))
		var favoured: bool = (special == "prism" and s.get("act", "") == "scare") or (special == "small" and f.weight <= Rods.SMALL_FISH)
		if d > reach * (1.3 if favoured else 1.0) or (caved and not _clear(f.pos, p.hook)):
			continue
		var score := d - (40.0 if s.glow else 0.0) - (4.0 if favoured else 0.0) + rng.randf_range(0, 8)
		if score < best_score:
			best_score = score
			best = f
	if best != null and rng.randf() < 0.55:
		best.mode = Mode.LURED
		best.peer = p.id
		best.timer = 14.0
		best.bite_rate = rate
		_waits[p.id] = 0.0


## Open water all the way between two points in a cave?
func _clear(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 1.2)
	for i in n:
		if world.caves.value(a.lerp(b, i / float(n))) > -0.3:
			return false
	return true


func _flee(f: Fish, from: Vector3) -> void:
	f.mode = Mode.FLEE
	f.peer = 0
	f.timer = 2.5
	if f.isle >= 0:
		f.goal = _wander(f.home, f.species)
		return
	var away := f.pos - from
	away.y *= 0.3
	if away.length() < 0.1:
		away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	f.goal = f.pos + away.normalized() * 16.0
	f.goal.y = minf(f.goal.y, -1.5)


func _step(f: Fish, delta: float) -> void:
	var s := FishDB.get_species(f.species)
	var speed: float = s.speed
	var p: Player = world.players.get(f.peer)
	if f.mode in [Mode.LURED, Mode.NIBBLE, Mode.BITE] and (p == null or p.line == Player.Line.NONE):
		_flee(f, p.hook if p != null else f.pos)
	match f.mode:
		Mode.HOOKED:
			f.timer -= delta
			if p == null:
				_flee(f, f.pos)
			elif p.line == Player.Line.FIGHT:
				f.timer = 1.5
				f.pos = p.hook
			elif f.timer <= 0.0:
				_flee(f, p.global_position)
			return
		Mode.SWIM:
			f.goal_left -= delta
			if f.school >= 0:
				f.goal = _schools[f.school].goal + f.offset
			elif f.goal_left <= 0.0 or f.pos.distance_to(f.goal) < 1.0:
				f.goal_left = rng.randf_range(4.0, 10.0)
				f.goal = _wander(f.home, f.species)
			speed *= 0.5
			for d: Player in world.players.values():
				if d.swimming and d.global_position.distance_to(f.pos) < 2.6:
					_flee(f, d.global_position)
		Mode.LURED:
			f.goal = p.hook
			f.timer -= delta
			speed *= 1.3
			if f.pos.distance_to(p.hook) < 0.6:
				f.mode = Mode.NIBBLE
				f.nibbles = rng.randi_range(0, 2)
				f.timer = rng.randf_range(0.4, 1.0) / f.bite_rate
			elif f.timer <= 0.0:
				_flee(f, p.hook)
		Mode.NIBBLE:
			f.goal = p.hook + Vector3(sin(f.timer * 5.0), 0.1, cos(f.timer * 5.0)) * 0.35
			speed *= 0.6
			f.timer -= delta
			if f.timer <= 0.0:
				if f.nibbles > 0:
					f.nibbles -= 1
					f.timer = rng.randf_range(0.5, 1.3) / f.bite_rate
					_nibble.rpc_id(f.peer)
				else:
					f.mode = Mode.BITE
					f.timer = BITE_GRACE
					_bite.rpc_id(f.peer, f.id, f.species, f.weight)
		Mode.BITE:
			f.goal = p.hook
			f.timer -= delta
			if f.timer <= 0.0:
				_lost.rpc_id(f.peer, f.id)
				_flee(f, p.hook)
		Mode.FLEE:
			speed *= 2.4
			f.timer -= delta
			if f.timer <= 0.0:
				f.mode = Mode.SWIM
				f.goal_left = 0.0
	var to := f.goal - f.pos
	var want := to.normalized() * speed * clampf(to.length(), 0.15, 1.0)
	f.vel = f.vel.lerp(want, 1.0 - exp(-2.5 * delta))
	if s.get("cave", false):
		var next := f.pos + f.vel * delta
		if world.caves.value(next) < -0.45 and world.base.is_wet(next + Vector3(0, 0.4, 0)):
			f.pos = next
		else:
			f.vel = Vector3.ZERO
			f.goal = f.home
			f.goal_left = 3.0
		return
	if f.isle >= 0 and f.mode in [Mode.SWIM, Mode.FLEE]:
		var next := f.pos + f.vel * delta
		if world.terrain.height(next.x, next.z) > -0.9:
			f.vel = Vector3.ZERO
			f.goal = f.home
			f.goal_left = 2.0
			return
	f.pos += f.vel * delta
	var ground := world.terrain.height(f.pos.x, f.pos.z) + 0.6
	if f.pos.y < ground:
		f.pos.y = lerpf(f.pos.y, ground, 1.0 - exp(-10.0 * delta))
	f.pos.y = minf(f.pos.y, -0.6)


func _send_snapshot() -> void:
	var bytes := StreamPeerBuffer.new()
	for f: Fish in fish.values():
		bytes.put_u16(f.id)
		bytes.put_16(clampi(roundi(f.pos.x * SNAP_UNITS), -32767, 32767))
		bytes.put_16(clampi(roundi(f.pos.y * SNAP_UNITS), -32767, 32767))
		bytes.put_16(clampi(roundi(f.pos.z * SNAP_UNITS), -32767, 32767))
	_snapshot.rpc(bytes.data_array)


func _process(_delta: float) -> void:
	# Our own hooked fish sits exactly on our hook, whatever the host last said.
	if not Net.active or world.me == null:
		return
	var a := world.me.angler
	for id: int in views:
		var mine := a.state == Angler.State.FIGHT and a.fish == id
		var v: FishView = views[id]
		v.pinned = mine
		if mine:
			v.target = world.me.hook
			a.in_two = v.split > 0.5


# Host to everyone

@rpc("authority", "reliable", "call_local")
func _spawn(id: int, species: int, weight: float, at: Vector3) -> void:
	if views.has(id):
		return
	var v := FishView.new()
	v.world = world
	add_child(v)
	v.setup(species, weight, at)
	views[id] = v


@rpc("authority", "reliable", "call_local")
func _remove(id: int) -> void:
	if views.has(id):
		views[id].queue_free()
		views.erase(id)


@rpc("authority", "unreliable_ordered", "call_local")
func _snapshot(data: PackedByteArray) -> void:
	var bytes := StreamPeerBuffer.new()
	bytes.data_array = data
	while bytes.get_available_bytes() >= 8:
		var id := bytes.get_u16()
		var at := Vector3(bytes.get_16(), bytes.get_16(), bytes.get_16()) / SNAP_UNITS
		var v: FishView = views.get(id)
		if v != null and not v.pinned:
			v.target = at


func send_all_to(peer: int) -> void:
	for f: Fish in fish.values():
		_spawn.rpc_id(peer, f.id, f.species, f.weight, f.pos)


# Host to one angler

@rpc("authority", "reliable", "call_local")
func _nibble() -> void:
	world.me.angler.nibble()


@rpc("authority", "reliable", "call_local")
func _bite(id: int, species: int, weight: float) -> void:
	world.me.angler.bite(id, species, weight)


@rpc("authority", "reliable", "call_local")
func _lost(id: int) -> void:
	if world.me.angler.fish == id:
		world.me.angler.lost()


@rpc("authority", "reliable", "call_local")
func _caught(id: int, species: int, weight: float) -> void:
	var both := false
	var angler := world.me.angler
	if angler.fish == id:
		both = angler.in_two and FishDB.get_species(species).get("twice", false)
		if angler.state == Angler.State.FIGHT:
			Save.note_rod_catch(angler.cast_rod, 2 if both else 1)
		angler.landed()
	caught.emit(species, weight)
	if both:
		# Landed while it was in two: each half is a whole fish again by now.
		came_twice.emit(species, weight * 0.8)


@rpc("authority", "reliable", "call_local")
func _stolen(id: int) -> void:
	if world.me.angler.fish == id:
		world.me.angler.stolen()
	stolen_from_me.emit()


@rpc("authority", "reliable", "call_local")
func _followed(id: int, on: bool) -> void:
	if world.me.angler.fish == id:
		world.me.angler.followed = on
		if on:
			followed.emit()


@rpc("authority", "reliable", "call_local")
func _tell_catch(peer: int, species: int, weight: float) -> void:
	if peer != Net.my_id():
		someone_caught.emit(Net.name_of(peer), species, weight)


@rpc("authority", "reliable", "call_local")
func _tell_robbed(peer: int) -> void:
	if peer != Net.my_id():
		someone_robbed.emit(Net.name_of(peer))


# Anglers to host

@rpc("any_peer", "reliable", "call_local")
func request_hook(id: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var f: Fish = fish.get(id)
	if f == null or f.peer != peer or f.mode != Mode.BITE:
		_lost.rpc_id(peer, id)
		return
	f.mode = Mode.HOOKED
	f.timer = 1.5
	fish_hooked.emit(peer, id, -f.pos.y)


@rpc("any_peer", "reliable", "call_local")
func request_land(id: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var f: Fish = fish.get(id)
	if f == null or f.peer != peer or f.mode != Mode.HOOKED:
		_lost.rpc_id(peer, id)
		return
	_take(f)
	_caught.rpc_id(peer, id, f.species, f.weight)
	_tell_catch.rpc(peer, f.species, f.weight)
	Net.ask_mods("on_catch", [peer, f.species, f.weight])


@rpc("any_peer", "reliable", "call_local")
func request_release(id: int) -> void:
	if not multiplayer.is_server():
		return
	var f: Fish = fish.get(id)
	if f != null and f.peer == Net.sender() and f.mode == Mode.HOOKED:
		_flee(f, f.pos)


func _take(f: Fish) -> void:
	fish.erase(f.id)
	_remove.rpc(f.id)
	_respawns.append({"species": f.species, "school": f.school, "isle": f.isle, "nursery": f.nursery, "left": rng.randf_range(RESPAWN_AFTER.x, RESPAWN_AFTER.y)})


# For the thing in the trench (host only)

func set_followed(id: int, on: bool) -> void:
	var f: Fish = fish.get(id)
	if f != null and f.peer != 0:
		_followed.rpc_id(f.peer, id, on)


func eat(id: int) -> void:
	var f: Fish = fish.get(id)
	if f == null or f.mode != Mode.HOOKED:
		return
	var peer := f.peer
	_take(f)
	_stolen.rpc_id(peer, id)
	_tell_robbed.rpc(peer)
