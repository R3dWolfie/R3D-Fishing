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
signal came_along(species: int, many: int)                   # its friends, on the same line

enum Mode { SWIM, LURED, NIBBLE, BITE, HOOKED, FLEE, ALONG }

const SNAPSHOT_EVERY := 0.1
const SWIM_EVERY := 3            # ticks between two steps of a fish nobody has on a hook: screens hear of it every sixth
const SNAPSHOT_SCALE := 64.0     # signed 16-bit coordinates cover just under 512 m
const RESPAWN_AFTER := Vector2(12, 25)
const BITE_GRACE := 4.5          # the longest bite window plus room for a slow connection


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
	var look := 0.0              # seconds left of going round the hook before it dares
	var side := 1.0
	var nibbles := 0
	var bite_rate := 1.0
	var school := -1
	var offset := Vector3.ZERO
	var fight_age := 0.0
	var contest_depth := 0.0
	var contest_fight := 0.0
	var contest_bait := 0
	var contest_night := 0.0
	var contest_day := 0
	var min_landing_age := 0.0
	var landing_until := 0.0
	var landing_pass := 0
	var net_reach := 0.0
	var peak_tension := 0.0
	var isle := -1
	var nursery := false
	var trick: Array = [0, 0.0, Vector3.ZERO]        # what it's up to on the line: stage, how much, where (TrickPost)
	var friends: Array = []      # and who hangs on behind it
	var visitor := false         # only here for that
	var owed := 0.0              # seconds since its last step


var _halves := {}                    # peer -> [species, when], for a fish that may land in two (host)
var world: World
var fish := {}                   # host only: id -> Fish
var _pinned: FishView
var views := {}                  # id -> FishView
var _rest_left := 0.0
var rng := RandomNumberGenerator.new()
var _schools: Array = []         # [{home, goal, left}]
var _waits := {}                 # peer -> seconds the hook has been ignored
var _hook_was := {}              # peer -> hook depth at the last look
var _next_id := 1
var _snap_left := 0.0
var _turn := 0
var _lure_left := 0.0
var _scare_left := 0.0
var _follow_left := 1.0
var landings := {}               # peer -> [fish id, world time the pass ends]
var _requests := {}
var _host_time := 0.0
var clean_catch := false
var _respawns: Array = []        # [{species, school, left}]
var tricks := TrickPost.new()
var legends := Legends.new()


func _ready() -> void:
	tricks.name = "Tricks"
	tricks.shoal = self
	add_child(tricks)
	legends.name = "Legends"
	legends.shoal = self
	add_child(legends)
	Net.ended.connect(func(_why: String) -> void: legends.reset())
	if DisplayServer.get_name() != "headless":
		# The fine shapes while the world loads: each takes a few frames, too long when you swim up to one.
		for species in FishDB.LIST.size():
			if Legends.id_of(species).is_empty():
				FishMesh.get_mesh(species)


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
		for n in int(s.get("lives", 0)):
			_add_fish(i, -1)
		if s.has("isle") and world.isles.sites.has(s.isle):
			for j in 3:
				_add_fish(i, -1, s.isle)
			if s.isle == 2:
				for j in 2:
					_add_fish(i, -1, s.isle, true)


func clear() -> void:
	legends._here.clear()
	for v: FishView in views.values():
		v.queue_free()
	views.clear()
	_pinned = null
	fish.clear()
	landings.clear()
	_requests.clear()
	_host_time = 0.0
	_schools.clear()
	_waits.clear()
	_respawns.clear()
	_next_id = 1


## A place to live. With `around` it's near a player but out of sight.
func _home_for(species: int, around := Vector3.INF) -> Vector3:
	var band: Vector2 = FishDB.get_species(species).depth
	if FishDB.get_species(species).has("shade"):
		return world.crumpet.shade_home(rng.randi() % 64, band.x, band.y)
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
	if FishDB.get_species(species).has("zone"):
		return _zone_home(species, band)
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


## Some fish never leave their own part of the sea.
func _zone_home(species: int, band: Vector2) -> Vector3:
	var rect := SeaMap.zone_rect(FishDB.get_species(species).zone)
	var at := Vector2(rect[1], rect[2])
	for attempt in 80:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.6
		var p := Vector2(rect[1] + cos(a) * r * rect[3], rect[2] + sin(a) * r * rect[4])
		var ground := -world.terrain.height(p.x, p.y)
		if ground > band.x + 4.0:
			return Vector3(p.x, -rng.randf_range(band.x, minf(band.y, ground - 1.5)), p.y)
	return Vector3(at.x, -(band.x + band.y) * 0.5, at.y)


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
	_host_time += delta
	_lead_schools(delta)
	_lure_left -= delta
	if _lure_left <= 0.0:
		_lure_left = 0.5
		for p: Player in world.players.values():
			_lure(p)
	_turn = (_turn + 1) % SWIM_EVERY
	for f: Fish in fish.values():
		f.owed += delta
		if f.mode == Mode.SWIM and f.id % SWIM_EVERY != _turn:
			continue
		var before := f.pos
		_step(f, f.owed)
		f.owed = 0.0
		if world.finds.gear.fish_crossed(f, before):
			_take(f)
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


## Fish out of sight don't swim on screen: they wait where the host last put them
## and wake when someone could see them. Most of the sea is far from any one eye.
func _rest_far() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var far := 80.0 * float(Settings.now.get("distance", 1.0)) + 10.0
	far *= far
	# With the hook glass open there's a second eye by our hook.
	var second := world.me.hook if HookGlass.looking else Vector3.INF
	var wet := world.mood.depth > 0.0 and not HookGlass.looking
	var reach := FishLook.NEAR if float(Settings.now.get("distance", 1.0)) >= 1.0 else FishLook.NEAR_LIGHT
	for v: FishView in views.values():
		var d := v.position.distance_squared_to(eye)
		if second.is_finite():
			d = minf(d, v.position.distance_squared_to(second))
		var near := v.pinned or d < far
		if v.is_processing() != near:
			v.set_process(near)
		if not near:
			v.position = v.target
		v.stride = 1 if v.pinned or d < 400.0 else (2 if d < 2025.0 else 4)
		var by := d < reach * reach
		if not v.suits(by, wet):
			v.come_close(by, wet)


## Fish nobody is near move house to where somebody is.
func _follow_players() -> void:
	for key: Vector2i in _requests.keys():
		if not world.players.has(key.x):
			_requests.erase(key)
	var people: Array = world.players.values()
	if people.is_empty():
		return
	var moved := 0
	for f: Fish in fish.values():
		if f.mode != Mode.SWIM or f.school >= 0 or f.isle >= 0 or FishDB.get_species(f.species).has("zone"):
			continue
		if FishDB.get_species(f.species).has("shade"):
			world.crumpet.lead(f)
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
				s.at = home
				s.vel = Vector3.ZERO
				for f: Fish in fish.values():
					if f.school >= 0 and _schools[f.school] == s and f.mode == Mode.SWIM:
						f.pos = home + f.offset


## A school has a middle that swims, and everybody keeps their place around it: so they all
## turn at the same moment, like one animal.
func _lead_schools(delta: float) -> void:
	_scare_left -= delta
	var look := _scare_left <= 0.0
	if look:
		_scare_left = 0.4
	for s: Dictionary in _schools:
		s.left -= delta
		s.hurry = move_toward(float(s.get("hurry", 0.0)), 0.0, delta * 0.45)
		if s.left <= 0.0:
			s.left = rng.randf_range(3.0, 7.0)
			s.goal = _wander(s.home, 0)
		var at: Vector3 = s.get("at", s.home)
		if look:
			for b in world.sealife.beasts:
				# Something big comes by: off, all of them.
				if b.node.visible and b.node.position.distance_squared_to(at) < (3.5 + b.span() * 0.5) ** 2:
					_turn_school(s, b.node.position)
					break
		var to: Vector3 = (s.goal as Vector3) - at
		var pace := float(FishDB.get_species(0).speed) * (0.5 + 1.1 * float(s.hurry))
		var want := to.normalized() * pace * clampf(to.length(), 0.1, 1.0)
		s.vel = (s.get("vel", Vector3.ZERO) as Vector3).lerp(want, 1.0 - exp(-(1.7 + 4.0 * float(s.hurry)) * delta))
		s.at = at + s.vel * delta


## The whole school turns away from there.
func _turn_school(s: Dictionary, from: Vector3) -> void:
	if float(s.get("hurry", 0.0)) > 0.55:
		return                       # already on their way
	var at: Vector3 = s.get("at", s.home)
	var away := (at - from) * Vector3(1.0, 0.25, 1.0)
	if away.length() < 0.1:
		away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	var goal := at + away.normalized() * 9.0
	var ground := world.terrain.height(goal.x, goal.z)
	if ground > -2.6:
		goal = s.home
	else:
		goal.y = clampf(goal.y, ground + 1.2, -1.2 + Ocean.level.x)
	s.goal = goal
	s.left = 3.2
	s.hurry = 1.0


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
	if Great.flees(p.hook) > 0.0 or world.dawn.keeps_fish_off(p):
		return                       # there are none just now
	if p.line == Player.Line.NONE or p.hook.y > world.base.water_level(p.hook) - 0.5:
		_waits.erase(p.id)
		return
	var sinking := absf(p.hook.y - _hook_was.get(p.id, 0.0)) > 0.4
	_hook_was[p.id] = p.hook.y
	if p.line != Player.Line.OUT or (p.held != "rod" or p.swimming) and not world.base.deck.holds_line(p) or sinking or not _valid_hook(p):
		return      # nothing bites a hook that is still on its way down
	for f: Fish in fish.values():
		if f.peer == p.id:
			return
	var rod: Dictionary = Rods.LIST[p.rod_id]
	var special: String = rod.get("special", "")
	var rate: float = rod.bite
	var surface := Vector3(p.hook.x, world.base.water_level(p.hook) + 0.1, p.hook.z)
	rate *= 1.0 + Weather.rain_at(surface, world) * 0.24
	rate *= world.base.deck.bite_rate(p.hook)          # bait huts, and lamps at night
	rate *= world.crumpet.bite_rate(p.hook)            # fish like the shade under a big turtle
	if special == "night" and Clock.is_night():
		rate *= float(Rods.ALSO.night[1])
	_waits[p.id] = _waits.get(p.id, 0.0) + (1.4 if p.lure else 0.5) * rate
	# The longer the hook hangs there, the further away fish notice it.
	var reach: float = 5.0 + _waits[p.id] * 2.2
	var caved := world.caves.is_inside(p.hook)
	var scout := p.hook + Rods.SECOND_FLOAT
	var use_scout := special == "double" and not caved and world.base.pool_at(p.hook) == null and world.base.is_wet(scout)
	var best: Fish = null
	var best_score := INF
	var targets := Baits.targets(p.fishing_bait, -p.hook.y)
	for f: Fish in fish.values():
		if f.mode != Mode.SWIM or f.isle >= Legends.ISLE or not wants(f.species, -p.hook.y, p.glow_bait or Baits.item(p.fishing_bait) == DeepData.LURE, caved):
			continue
		if f.isle >= 0 and (f.nursery or not world.isles.quests.allows_hook(p.id, f.isle) or f.home.distance_squared_to(p.hook) > 15.0 * 15.0):
			continue
		var s := FishDB.get_species(f.species)
		var d := f.pos.distance_to(p.hook)
		if use_scout:
			d = minf(d, f.pos.distance_to(scout))
		var baited := targets.has(s.id)
		var favoured: bool = (special == "prism" and s.get("act", "") == "scare") or (special == "small" and f.weight <= Rods.SMALL_FISH)
		if d > reach * (1.3 if favoured else 1.0) * (1.45 if baited else 1.0) or (caved and not _clear(f.pos, p.hook)):
			continue
		var score := d - (40.0 if s.glow else 0.0) - (4.0 if favoured else 0.0) - (10.0 if baited else 0.0) + rng.randf_range(0, 8)
		score -= Seasons.fish_pull(s.id)        # this season's fish come a little sooner
		score -= ShopDay.pull(world, f.species)
		if score < best_score:
			best_score = score
			best = f
	if best != null and rng.randf() < 0.75:
		best.mode = Mode.LURED
		best.peer = p.id
		best.timer = 14.0
		best.look = 0.0 if caved else rng.randf_range(0.4, 1.2)
		best.side = 1.0 if rng.randf() < 0.5 else -1.0
		var selected_bait := targets.has(FishDB.get_species(best.species).id)
		best.contest_bait = p.fishing_bait if selected_bait else 0
		best.bite_rate = rate * (1.65 if selected_bait else 1.0)
		_waits[p.id] = 0.0


## Host: one that is already on its way to somebody's hook, and doesn't look at it for long.
func bring(id: String, weight: float, p: Player) -> void:
	var f := Fish.new()
	f.id = _next_id
	_next_id = _next_id % 65000 + 1
	f.species = FishDB.ids().find(id)
	f.weight = snappedf(weight, 0.01)
	f.pos = p.hook + Vector3(2.4, -0.5, 0.0).rotated(Vector3.UP, rng.randf() * TAU)
	f.home = f.pos
	f.goal = f.pos
	f.mode = Mode.LURED
	f.peer = p.id
	f.timer = 14.0
	f.look = 0.3
	f.bite_rate = 2.4
	fish[f.id] = f
	_spawn.rpc(f.id, f.species, f.weight, f.pos)


## Open water all the way between two points in a cave?
func _clear(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 1.2)
	for i in n:
		if world.caves.value(a.lerp(b, i / float(n))) > -0.3:
			return false
	return true


func _flee(f: Fish, from: Vector3) -> void:
	tricks.ended(f)
	if f.landing_pass > 0:
		_net_pass.rpc(f.peer, f.id, 0.0)
	f.mode = Mode.FLEE
	f.peer = 0
	f.timer = 2.5
	if f.school >= 0:
		_turn_school(_schools[f.school], from)
	if f.isle >= 0:
		f.goal = _wander(f.home, f.species)
		return
	var away := f.pos - from
	away.y *= 0.3
	if away.length() < 0.1:
		away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	f.goal = f.pos + away.normalized() * 16.0
	f.goal.y = minf(f.goal.y, -1.5 + Ocean.level.x)


func _step(f: Fish, delta: float) -> void:
	var s := FishDB.get_species(f.species)
	var speed: float = s.speed
	var along := Vector3.ZERO        # with its school
	var nimble := 2.5
	var p: Player = world.players.get(f.peer)
	if f.mode in [Mode.LURED, Mode.NIBBLE, Mode.BITE] and (p == null or p.line == Player.Line.NONE):
		_flee(f, p.hook if p != null else f.pos)
	match f.mode:
		Mode.HOOKED:
			f.timer -= delta
			f.fight_age += delta
			if p == null:
				_flee(f, f.pos)
			elif p.line == Player.Line.FIGHT and _valid_hook(p, true):
				f.timer = 1.5
				f.pos = p.hook if p.local else f.pos.move_toward(p.hook, delta * 25.0)
				f.peak_tension = maxf(f.peak_tension, p.tension)
				for id: int in f.friends:
					if fish.has(id):
						fish[id].goal = f.pos
				if f.landing_pass == 0:
					f.contest_fight += delta
			elif f.timer <= 0.0:
				_flee(f, p.global_position)
			return
		Mode.SWIM:
			f.goal_left -= delta
			speed *= 0.5
			if f.school >= 0:
				var mates: Dictionary = _schools[f.school]
				f.goal = (mates.get("at", mates.home) as Vector3) + f.offset
				along = mates.get("vel", Vector3.ZERO)
				nimble = 5.0
			else:
				if f.goal_left <= 0.0 or f.pos.distance_to(f.goal) < 1.0:
					f.goal_left = rng.randf_range(4.0, 10.0)
					f.goal = _wander(f.home, f.species)
					_see_a_light(f)
				# Small ones are nervous: a dart, and a rest. Big ones take their time.
				var small := 1.0 - smoothstep(0.7, 1.4, float(s.length))
				speed *= lerpf(0.9, 0.72 + 1.3 * smoothstep(0.72, 1.0, sin(_host_time * 1.3 + f.id * 2.4)), small)
				nimble = lerpf(1.7, 3.2, small)
			for d: Player in world.players.values():
				if d.swimming and d.global_position.distance_to(f.pos) < 2.6:
					_flee(f, d.global_position)
			if not world.shipyard.fittings.stirring.is_empty():
				world.shipyard.fittings.stir(f, self)
		Mode.LURED:
			f.goal = p.hook
			f.timer -= delta
			speed *= 1.5
			var round_it := 0.8 + float(s.length) * 0.6
			if f.look > 0.0 and f.pos.distance_to(p.hook) < round_it + 0.8:
				# Has a look at it from the side first.
				f.look -= delta * f.bite_rate
				var from := Vector3(f.pos.x - p.hook.x, 0.0, f.pos.z - p.hook.z)
				if from.length_squared() > 0.01:
					f.goal = p.hook + from.normalized().rotated(Vector3.UP, f.side * 0.8) * round_it + Vector3.UP * 0.12
			elif f.pos.distance_to(p.hook) < 0.6:
				f.mode = Mode.NIBBLE
				f.nibbles = rng.randi_range(0, 2)
				f.timer = rng.randf_range(0.3, 0.7) / f.bite_rate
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
					f.timer = maxf(BITE_GRACE, world.base.deck.patience(f.peer))
					_bite.rpc_id(f.peer, f.id, f.species, f.weight)
		Mode.BITE:
			f.goal = p.hook
			f.timer -= delta
			if f.timer <= 0.0:
				_lost.rpc_id(f.peer, f.id)
				_flee(f, p.hook)
		Mode.ALONG:
			# Hanging on to somebody's tail. Where exactly, each computer sees to itself.
			f.pos = f.pos.move_toward(f.goal, delta * 9.0)
			return
		Mode.FLEE:
			speed *= 2.4
			f.timer -= delta
			if f.timer <= 0.0 and f.visitor:
				_gone(f)
				return
			if f.timer <= 0.0:
				f.mode = Mode.SWIM
				f.goal_left = 0.0
	var to := f.goal - f.pos
	var want := to.normalized() * speed * clampf(to.length(), 0.15, 1.0)
	if along != Vector3.ZERO:
		want = (along + to * 1.3).limit_length(speed * 3.4)
	f.vel = f.vel.lerp(want, 1.0 - exp(-nimble * delta))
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
		if world.terrain.height(next.x, next.z) > -0.9 + Ocean.level.x:
			f.vel = Vector3.ZERO
			f.goal = f.home
			f.goal_left = 2.0
			return
	f.pos += f.vel * delta
	if not world.base.rooms.is_empty():
		var clear := world.base.reef.sea.push(f.pos)
		if clear != f.pos:
			# A home in the way: out again, and off to somewhere else.
			f.vel = (clear - f.pos).normalized() * speed * 0.7
			f.pos = clear
			f.goal_left = minf(f.goal_left, 0.2)
			if f.school >= 0 and f.mode == Mode.SWIM:
				_schools[f.school].left = minf(_schools[f.school].left, 0.2)
	if not CocoHull.afloat.is_empty():
		var beside := CocoHull.push(f.pos)
		if beside != f.pos:
			f.vel = (beside - f.pos).normalized() * speed * 0.7       # round the Coconut, not through it
			f.pos = beside
			f.goal_left = minf(f.goal_left, 0.4)
	f.pos = world.crumpet.beside(f.pos)
	var ground := world.terrain.height(f.pos.x, f.pos.z) + 0.6
	if f.pos.y < ground:
		f.pos.y = lerpf(f.pos.y, ground, 1.0 - exp(-10.0 * delta))
	f.pos.y = minf(f.pos.y, -0.6 + Ocean.level.x)


## A diver's lamp in the dark is worth a look, from where you can still get away.
func _see_a_light(f: Fish) -> void:
	if f.isle >= 0 or f.pos.y > -9.0 and not Clock.is_night() or rng.randf() > 0.45:
		return
	for d: Player in world.players.values():
		if d.swimming and d.lamp and d.global_position.distance_squared_to(f.pos) < 100.0:
			var spot := d.eye() + d.look_basis() * Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.6, 0.8), -4.4)
			if spot.y > world.terrain.height(spot.x, spot.z) + 0.8 and spot.y < -1.0:
				f.goal = spot
			return


func _send_snapshot() -> void:
	if fish.is_empty():
		return
	var bytes := StreamPeerBuffer.new()
	for f: Fish in fish.values():
		bytes.put_u16(f.id)
		bytes.put_16(clampi(roundi(f.pos.x * SNAPSHOT_SCALE), -32767, 32767))
		bytes.put_16(clampi(roundi(f.pos.y * SNAPSHOT_SCALE), -32767, 32767))
		bytes.put_16(clampi(roundi(f.pos.z * SNAPSHOT_SCALE), -32767, 32767))
	_snapshot.rpc(bytes.data_array)


func _process(delta: float) -> void:
	# Our own hooked fish sits exactly on our hook, whatever the host last said.
	if not Net.active or world.me == null:
		return
	_rest_left -= delta
	if _rest_left <= 0.0:
		_rest_left = 0.25
		_rest_far()
	var a := world.me.angler
	var mine: FishView = views.get(a.fish) if a.state == Angler.State.FIGHT else null
	if _pinned != null and _pinned != mine:
		_pinned.pinned = false
		_pinned.bait = Vector3.INF
	_pinned = mine
	if mine != null:
		mine.pinned = true
		mine.target = world.me.hook
		mine.bait = world.me.hook
		tricks.ours(mine, a.fight)
		a.in_two = mine.split > 0.5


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
	if not Legends.id_of(species).is_empty():
		LegendBody.dress(v)


@rpc("authority", "reliable", "call_local")
func _remove(id: int) -> void:
	if views.has(id):
		if views[id] == _pinned:
			_pinned = null
		views[id].queue_free()
		views.erase(id)


@rpc("authority", "unreliable_ordered", "call_local")
func _snapshot(data: PackedByteArray) -> void:
	var bytes := StreamPeerBuffer.new()
	bytes.data_array = data
	while bytes.get_available_bytes() >= 8:
		var id := bytes.get_u16()
		var at := Vector3(bytes.get_16(), bytes.get_16(), bytes.get_16()) / SNAPSHOT_SCALE
		var v: FishView = views.get(id)
		if v != null and not v.pinned:
			v.target = at


func send_all_to(peer: int) -> void:
	for f: Fish in fish.values():
		_spawn.rpc_id(peer, f.id, f.species, f.weight, f.pos)
	tricks.send_to(peer)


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
func _caught(id: int, species: int, weight: float, clean := false) -> void:
	var both := false
	var angler := world.me.angler
	clean_catch = false
	if angler.fish == id:
		both = angler.in_two and FishDB.get_species(species).get("twice", false)
		if angler.state == Angler.State.FIGHT:
			clean_catch = clean and angler.fight != null and angler.fight.clean and angler.fight.passes == 1
			var grows: bool = Rods.LIST[angler.cast_rod].get("special", "") == "grow"
			Save.note_rod_catch(angler.cast_rod, (2 if both else 1) * (2 if clean_catch else 1))
			clean_catch = clean_catch and not grows
		angler.landed()
	caught.emit(species, weight)
	clean_catch = false
	if both:
		# Landed while it was in two: each half is a whole fish again by now.
		came_twice.emit(species, weight * 0.8)
		_two_of_it.rpc_id(1)


## Host: it was in two when it landed, which only whoever had it on the line can tell. Once for each such fish.
@rpc("any_peer", "reliable", "call_local")
func _two_of_it() -> void:
	var last: Array = _halves.get(Net.sender(), [])
	if not multiplayer.is_server() or last.is_empty() or absf(Clock.now - float(last[1])) > 10.0:
		return
	_halves.erase(Net.sender())
	world.cafe.caught.landed(Net.sender(), last[0])


@rpc("authority", "reliable", "call_local")
func _scooped(peer: int, tier: int, at: Vector3, landed_for := 0) -> void:
	world.together.landing.scooped(landed_for, peer)
	FishFlight.out_of(world, landed_for, at)
	var p: Player = world.players.get(peer)
	if p != null:
		p.scoop_motion(tier)
	if DisplayServer.get_name() != "headless":
		Sfx.play_at("splash", at, -5.0, 1.05, 24.0)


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
	world.together.caught(peer, species, weight)
	if peer != Net.my_id():
		someone_caught.emit(Net.name_of(peer), species, weight)


@rpc("authority", "reliable", "call_local")
func _tell_robbed(peer: int) -> void:
	if peer != Net.my_id():
		someone_robbed.emit(Net.name_of(peer))


# Anglers to host

func _valid_hook(p: Player, fighting := false) -> bool:
	var from := _where(p)
	var deepest := float(GearSteps.steps("line").back()[0])
	var reach := deepest + (39.0 if fighting else 13.0)
	if not fighting and world.base.deck.holds_line(p):
		return absf(p.hook.y) <= reach
	var anchor := p.hook if fighting else p.bobber
	var across := Vector2(anchor.x - from.x, anchor.z - from.z)
	return (not p.swimming and not p.asleep and p.hook.is_finite() and anchor.is_finite()
		and absf(p.hook.y - from.y) <= reach and across.length_squared() <= (3600.0 if fighting else 2304.0)
		and (fighting or p.bobber.distance_to(p.hook) < deepest + 4.0 and Vector2(p.bobber.x, p.bobber.z).distance_to(Vector2(p.hook.x, p.hook.z)) < 2.0))


func _too_soon(peer: int, action: int, interval: float) -> bool:
	var key := Vector2i(peer, action)
	if _host_time < float(_requests.get(key, -1.0)) + interval:
		return true
	_requests[key] = _host_time
	return false


func _where(p: Player) -> Vector3:
	return p.global_position if p.local else p.net_position


func _can_net(p: Player, at: Vector3, reach: float) -> bool:
	return p != null and not p.swimming and not p.asleep and not p.frozen and Ocean.reach(_where(p) if CocoHull.afloat.is_empty() and world.shipyard.aboard(p.id) != world.crumpet and world.shipyard.aboard(p.id) is not Balloon else CocoHull.reach_from(p, at), at) <= reach


func net_target(p: Player) -> int:
	if landings.is_empty() or p.swimming:
		return -1
	var best := -1
	var aim := p.look_basis() * Vector3.FORWARD
	var nearest := INF
	var reach := Save.gear_value("net") + 1.45
	for owner: int in landings:
		var pass_at: Array = landings[owner]
		if owner == p.id or Clock.now > float(pass_at[1]):
			continue
		var angler: Player = world.players.get(owner)
		if angler == null or not _can_net(p, angler.hook, reach):
			continue
		var to := angler.hook - p.eye()
		if to.length_squared() < nearest and aim.dot(to.normalized()) > 0.42:
			best = pass_at[0]
			nearest = to.length_squared()
	return best


@rpc("authority", "reliable", "call_local")
func _net_pass(owner: int, id: int, until: float) -> void:
	if until > 0.0:
		landings[owner] = [id, until]
	elif landings.has(owner) and int(landings[owner][0]) == id:
		landings.erase(owner)


@rpc("any_peer", "reliable", "call_local")
func request_hook(id: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	if _too_soon(peer, 0, 0.25):
		return
	var f: Fish = fish.get(id)
	var p: Player = world.players.get(peer)
	if f == null or f.peer != peer or f.mode != Mode.BITE or p == null or not _valid_hook(p) or f.pos.distance_to(p.hook) > 5.0:
		_lost.rpc_id(peer, id)
		return
	f.mode = Mode.HOOKED
	f.timer = 1.5
	f.fight_age = 0.0
	f.contest_fight = 0.0
	f.contest_depth = maxf(0.0, world.base.water_level(f.pos) - f.pos.y)
	f.contest_night = Clock.part()
	f.contest_day = FishingContest.day_at()
	f.min_landing_age = 2.05 + maxf(0.0, world.base.water_level(f.pos) - f.pos.y) * 0.095
	f.landing_pass = 0
	f.landing_until = 0.0
	f.peak_tension = 0.0
	world.contest.note_hook(peer)
	if f.isle < Legends.ISLE:
		fish_hooked.emit(peer, id, -f.pos.y)


@rpc("any_peer", "reliable", "call_local")
func request_net(id: int, turn: int, level: int) -> void:
	if not multiplayer.is_server() or level < 0 or level >= GearSteps.steps("net").size():
		return
	var peer := Net.sender()
	if _too_soon(peer, 1, 0.18):
		return
	var f: Fish = fish.get(id)
	var p: Player = world.players.get(peer)
	if f == null or f.peer != peer or f.mode != Mode.HOOKED or f.fight_age < f.min_landing_age or p == null:
		return
	if turn <= f.landing_pass or f.fight_age < maxf(turn * 2.0, f.landing_until + 0.20):
		return
	var net := GearSteps.value("net", level)
	if p.line != Player.Line.FIGHT or not _can_net(p, p.hook, net + 1.55):
		return
	var top := world.base.water_level(p.hook - Vector3.UP * 0.5)
	if p.hook.y < top - 1.85 or p.hook.y > top + 0.95 or top <= Base.DRY:
		return
	f.landing_pass = turn
	f.net_reach = net + 1.55
	var seconds := clampf(2.0 + (net - 3.2) * 0.72, 2.0, FishFight.LONGEST_PASS + 0.18)
	f.landing_until = f.fight_age + seconds
	_net_pass.rpc(peer, id, Clock.now + seconds)


@rpc("any_peer", "reliable", "call_local")
func request_land(id: int, tier := 0) -> void:
	if not multiplayer.is_server() or tier < 0 or tier >= GearSteps.steps("net").size():
		return
	var peer := Net.sender()
	if _too_soon(peer, 2, 0.12):
		return
	var f: Fish = fish.get(id)
	if f == null or f.mode != Mode.HOOKED or f.landing_pass < 1 or f.fight_age > f.landing_until:
		return
	var owner: Player = world.players.get(f.peer)
	var helper: Player = world.players.get(peer)
	var reach := f.net_reach if peer == f.peer else GearSteps.value("net", tier) + 1.78
	if not _can_net(owner, f.pos, f.net_reach) or not _can_net(helper, f.pos, reach):
		return
	if owner.line != Player.Line.FIGHT or owner.hook.distance_to(f.pos) > 3.4:
		return
	if peer != f.peer:
		var eye := _where(helper) + Vector3.UP * Player.EYE
		var aim := helper.look_basis() * Vector3.FORWARD
		if aim.dot((f.pos - eye).normalized()) < 0.23:
			return
	var top := world.base.water_level(f.pos - Vector3.UP * 0.5)
	if f.pos.y < top - 1.85 or f.pos.y > top + 0.95 or top <= Base.DRY:
		return
	var landed_for := f.peer
	var clean := f.landing_pass == 1 and f.peak_tension <= FishFight.CLEAN_MARK
	_scooped.rpc(peer, tier, f.pos, landed_for)
	if f.isle >= Legends.ISLE:
		legends.landed(f, landed_for)
		return
	var with := tricks.bring_friends(f)
	_take(f)
	world.contest.record(landed_for, f.species, f.weight, f.contest_depth, f.contest_fight, f.contest_bait, f.contest_night, f.contest_day, with)
	if FishDB.get_species(f.species).get("twice", false):
		_halves[landed_for] = [f.species, Clock.now]
	_caught.rpc_id(landed_for, id, f.species, f.weight, clean)
	tricks.came_along(f, landed_for, with)
	_tell_catch.rpc(landed_for, f.species, f.weight)
	for i in 1 + with.size():                                # catch of the day, and whoever came along on the hook
		world.cafe.caught.landed(landed_for, f.species)
	world.bay.fish += 1
	world.little.landed(f.species)
	Net.ask_mods("on_catch", [landed_for, f.species, f.weight])


@rpc("any_peer", "reliable", "call_local")
func request_release(id: int) -> void:
	if not multiplayer.is_server():
		return
	var f: Fish = fish.get(id)
	if f != null and f.peer == Net.sender() and f.mode == Mode.HOOKED:
		_flee(f, f.pos)


func _gone(f: Fish) -> void:
	fish.erase(f.id)
	_remove.rpc(f.id)


func _take(f: Fish) -> void:
	tricks.ended(f)
	if f.landing_pass > 0:
		_net_pass.rpc(f.peer, f.id, 0.0)
	_gone(f)
	if f.visitor:
		return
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
