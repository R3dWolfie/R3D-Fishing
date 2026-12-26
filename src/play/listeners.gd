class_name Listeners
extends Node3D
## The world listens. Friends tap a foot, whoever lives here comes nearer and dances, ducks bob,
## little fish gather under the pier and turn with the beat, and fireflies glow in time. Now and
## then somebody who listened leaves a coin or a flower.

const REACH := 12.0                   # they move to it this close
const TAP := 11.0
const COME := 22.0                    # neighbours walk over from here
const SOON := 5.0                     # seconds of music before anybody sets off
const THANKS_A_DAY := 3
const THANKS_EVERY := 26.0            # seconds of playing for somebody, at least
const FISH := 18
const COINS := 4

var play: Play
var _moved := {}                      # critter -> [how much, frame]
var _look := 0.0
var _school := MultiMeshInstance3D.new()
var _pool := Vector3.INF              # where the fish are
var _pool_wait := 0.0
var _here := 0.0                      # how far they have come
var _came := {}                       # host: neighbour -> spot number round the music
var _host_tick := 0.0
var _thanked := {}                    # host: token -> [day, how often]
var _played := {}                     # host: peer -> seconds somebody listened to them
var _lying := {}                      # id -> {for, item, at, from, when, node}
var _next_id := 1
var _spots := {}                      # islander -> [where the music was, where they stand for it]


func _ready() -> void:
	name = "Listeners"
	Net.ended.connect(func(_why: String) -> void: _clear())
	if Net.dedicated:
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = PlayLooks.little_fish()
	many.instance_count = FISH
	_school.multimesh = many
	_school.material_override = Critter.felt()
	_school.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_school.custom_aabb = AABB(Vector3(-6, -4, -6), Vector3(12, 8, 12))
	_school.visible = false
	add_child(_school)


func _clear() -> void:
	_moved.clear()
	_came.clear()
	_spots.clear()
	_played.clear()
	_here = 0.0
	_school.visible = false
	for id: int in _lying:
		if is_instance_valid(_lying[id].get("node")):
			_lying[id].node.queue_free()
	_lying.clear()


func reset() -> void:
	_clear()
	_thanked = {}


func save_state() -> Dictionary:
	return _thanked.duplicate(true)


func load_state(data: Variant) -> void:
	_thanked = {}
	if data is Dictionary:
		for token: Variant in data:
			var row: Variant = data[token]
			if token is String and row is Array and row.size() == 2 and row[0] is int and row[1] is int:
				_thanked[token] = row


func send_to(peer: int) -> void:
	for id: int in _lying:
		var it: Dictionary = _lying[id]
		_left_for.rpc_id(peer, id, it["for"], it.item, it.at, it.from, it.when)


# ------------------------------------------------------------------ everybody who moves to it

func pose(delta: float) -> void:
	var world := play.world
	var cam := get_viewport().get_camera_3d()
	var music := play.band.heard
	if cam == null:
		return
	if music != null:
		for p: Player in world.players.values():
			_friend(p, delta)
		for actor: NeighbourActor in world.neighbours.actors.values():
			if actor.visible and actor.critter != null and not actor.plan.is_empty():
				_villager(actor.critter, actor.position, actor.plan.job, absi(int(hash(actor.who))) % 7, delta)
		for guest: NeighbourActor in world.cafe.view.actors.values() + world.bay.folk.actors.values():       # and on the edge of the pier
			if guest.visible and guest.critter != null and not guest.plan.is_empty() and guest.critter.sitting:
				_villager(guest.critter, guest.position, guest.plan.job, absi(int(hash(guest.who))) % 7, delta)
		for swimmer: NeighbourActor in world.scoop.view.actors.values():       # the queue at the ice cream counter
			if swimmer.visible and swimmer.critter != null and not swimmer.plan.is_empty() and not NeighbourPose.read(swimmer.plan).moving:
				_friendly(swimmer.critter, swimmer.position, delta)
		for site: IsleSite in world.isles.sites.values():
			if site.actor != null and site.actor.critter != null and site.actor.critter.visible:
				_villager(site.actor.critter, site.actor.position, "asleep" if site.actor.job == 4 else ("fish" if site.actor.rod.visible else "wait"), site.index, delta)
		_ducks()
		_fireflies()
	for c: Variant in _moved.keys():
		if not is_instance_valid(c):
			_moved.erase(c)
		elif _moved[c][1] != Engine.get_process_frames():
			_moved[c][0] = 0.0
			PlayPose.let_go(c)
			_moved.erase(c)
	_fish(delta, cam.global_position)
	_things(delta)


func _ease(c: Critter, to: float, delta: float) -> float:
	var row: Array = _moved.get_or_add(c, [0.0, 0])
	row[0] = move_toward(row[0], to, delta * 1.6)
	row[1] = Engine.get_process_frames()
	if row[0] <= 0.0 and to <= 0.0:
		PlayPose.let_go(c)
		_moved.erase(c)
	return smoothstep(0.0, 1.0, row[0])


## Somebody we play with, or who only stands by.
func _friend(p: Player, delta: float) -> void:
	if p.local or play.band.playing(p.id) or p.swimming or p.asleep or p.riding != null:
		return
	var it := play.band.music_at(p.global_position, TAP)
	var c := p._critter
	var still := c.pace < 0.35 and not play.busy(p) and play.world.together.gestures.kind_of(p.id) == Gestures.NONE and play.world.together.sweet.tie_of(p.id) == null
	if it == null and not _moved.has(c):
		return
	if play.world.together.sweet.tie_of(p.id) != null:
		_moved.erase(c)                    # two who dance have their own steps
		return
	var on := _ease(c, 0.75 if it != null and still else 0.0, delta)
	if it != null and on > 0.0:
		PlayPose.groove(c, it.song, play.band.place(it), on, "", false, c.head.rotation.x)


## Neighbours, islanders, and guests at a table.
func _villager(c: Critter, at: Vector3, job: String, who: int, delta: float) -> void:
	var it := play.band.music_at(at, REACH)
	if it == null and not _moved.has(c) or play.pastimes.busy(c):
		return
	var asleep := c.asleep or job in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.ARRIVE, NeighbourPose.LEAVE, "asleep"]
	var on := _ease(c, 1.0 if it != null and not asleep and c.pace < 0.1 and c.wave == Vector2.ZERO else 0.0, delta)
	if it == null or on <= 0.0:
		return
	if job in [NeighbourPose.FISH, NeighbourPose.AFLOAT, NeighbourPose.WATER, NeighbourPose.SWEEP, NeighbourPose.FIRE] or c.working != 0.0:
		PlayPose.groove(c, it.song, play.band.place(it), on, "", false, 0.0)       # the paws have something to do
	else:
		PlayPose.dance(c, it.song, play.band.place(it), on, who)


## Somebody with both paws on their swim ring: the head nods and a foot taps.
func _friendly(c: Critter, at: Vector3, delta: float) -> void:
	var it := play.band.music_at(at, REACH)
	if it == null and not _moved.has(c):
		return
	var on := _ease(c, 0.9 if it != null and c.pace < 0.1 else 0.0, delta)
	if it != null and on > 0.0:
		PlayPose.groove(c, it.song, play.band.place(it), on, "", false, 0.0)


func _ducks() -> void:
	for p: Base.Piece in play.world.base.animals._shown:
		if p.pos.distance_squared_to(play.band.where(play.band.heard)) > 400.0:
			continue
		var actors: Array = p.parts.get("actors", [])
		for i in actors.size():
			var duck: MeshInstance3D = actors[i]
			var it := play.band.music_at(duck.global_position, REACH)
			if it == null or not duck.visible:
				continue
			var t := play.band.place(it) / Tunes.tap(it.song) * PI
			var up := absf(sin(t))
			duck.global_transform = duck.global_transform * Transform3D(Basis(Vector3.BACK, 0.13 * sin(t)), Vector3(0, 0.035 * up, 0))


func _fireflies() -> void:
	if Clock.sun() > 0.05:
		return
	var it := play.band.heard
	var part := fposmod(play.band.place(it) / Tunes.tap(it.song), 1.0)
	var glow := 0.30 + 0.95 * pow(1.0 - part, 2.2)
	for spark: MeshInstance3D in play.world.wildlife._sparks:
		if spark.visible and spark.position.distance_squared_to(play.band.where(it)) < 300.0:
			spark.scale = Vector3.ONE * glow * 1.15


## An islander who works, fishes or sits by the fire comes over when somebody plays not far off, and
## goes back after. Part of their day like any other, so the host and every guest see them there.
func come_closer(site: IsleSite, day: Dictionary) -> Dictionary:
	if day.job not in [1, 2, 3] or not (day.move as Vector3).is_zero_approx() or play.band.on.is_empty() or play.pastimes.of_islander(site.index):
		return day
	var from: Vector3 = day.at
	var it := play.band.music_at(from, COME * 0.75)
	if it == null or it.key < 0 or Clock.now - it.began < SOON:
		return day
	var at := play.band.where(it)
	var gap := (at - from).slide(Vector3.UP)
	if gap.length() < 3.4:
		return day if day.job == 3 else {"at": from, "move": Vector3.ZERO, "job": 6}
	var known: Array = _spots.get(site.index, [Vector3.INF, Vector3.INF, Vector3.INF])
	if not (known[0] as Vector3).is_finite() or (known[0] as Vector3).distance_to(at) > 1.3 or known[2] != from:
		var spot := from + gap.normalized() * minf(gap.length() - 2.3, 9.0)
		spot.y = play.world.terrain.height(spot.x, spot.z)
		var dry := true
		for i in range(1, 6):
			var step := from.lerp(spot, i / 5.0)
			dry = dry and play.world.terrain.height(step.x, step.z) > 0.30
		var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.8, spot + Vector3.UP * 0.8, World.SOLID)
		if not dry or not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			spot = Vector3.INF
		known = [at, spot, from]
		_spots[site.index] = known
	return {"at": known[1], "move": Vector3.ZERO, "job": 6} if (known[1] as Vector3).is_finite() else day


# ------------------------------------------------------------------ fish under the pier

## They come from all round, swim in a ring below, and turn about when the bar does.
func _fish(delta: float, eye: Vector3) -> void:
	var it := play.band.heard
	_pool_wait -= delta
	if _pool_wait <= 0.0:
		_pool_wait = 1.0
		var spot := _water_by(play.band.where(it)) if it != null else Vector3.INF
		if spot.is_finite() and (not _pool.is_finite() or _here <= 0.01 or spot.distance_to(_pool) > 7.0):
			if _here <= 0.01:
				_pool = spot
			else:
				spot = Vector3.INF
		_look = 1.0 if it != null and _pool.is_finite() and _pool.distance_to(play.band.where(it)) < 8.0 else 0.0
	_here = move_toward(_here, _look if it != null else 0.0, delta / 6.0)
	_school.visible = _here > 0.0 and _pool.is_finite() and _pool.distance_to(eye) < 40.0
	if not _school.visible:
		return
	var song := it.song if it != null else 0
	var t := play.band.place(it) if it != null else Clock.now
	var bar := Tunes.tap(song) * (4.0 if Tunes.tap(song) < 0.8 else 2.0)
	# Which way round they go, turning over a beat. The angle itself never jumps.
	var turns := t / bar
	var round_ := (absf(fposmod(turns, 2.0) - 1.0) * 2.0 - 1.0) * 1.15
	var near := smoothstep(0.0, 1.0, _here)
	_school.global_position = _pool
	var beat := pow(1.0 - fposmod(t / Tunes.tap(song), 1.0), 2.0)
	for i in FISH:
		var ring := i % 2
		var a := TAU * i / FISH + round_ * (1.0 if ring else -1.0) + Clock.now * 0.05
		var r := lerpf(7.0, 0.95 + 0.55 * ring - 0.10 * beat, near) + 0.06 * sin(Clock.now * 1.7 + i * 2.0)
		var high := -0.12 * ring + 0.07 * sin(Clock.now * 1.3 + i) + 0.10 * beat
		var way := signf(sin(turns * PI + 0.001)) * (-1.0 if ring else 1.0)
		var face := a + (PI * 0.5) * way
		var wag := 0.35 * sin(Clock.now * 11.0 + i * 1.7)
		var big := (0.85 + 0.3 * fposmod(i * 0.618, 1.0)) * smoothstep(0.0, 0.25, near)
		_school.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -face - PI * 0.5 + wag * 0.4).scaled(Vector3.ONE * maxf(big, 0.001)), Vector3(cos(a) * r, high, sin(a) * r)))
		_school.multimesh.set_instance_color(i, [Color("ffb070"), Color("ffd98a"), Color("f58a7a")][i % 3])


## Open water beside the music, deep enough for a school: straight out from the pier or the beach.
func _water_by(at: Vector3) -> Vector3:
	if at.y > 5.0 or at.y < -1.0:
		return Vector3.INF
	var base := play.world.base
	for far: float in [2.6, 3.8, 5.2]:
		for i in 12:
			var a := TAU * i / 12.0
			var p := Vector3(at.x + cos(a) * far, -0.62, at.z + sin(a) * far)
			var good := true
			for side: Vector2 in [Vector2.ZERO, Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
				var q := p + Vector3(side.x, 0, side.y)
				if play.world.terrain.height(q.x, q.z) > -1.45 or not base.is_wet(q) or absf(q.x) < 1.2 and q.z < Scenery.PIER_START and q.z > Scenery.PIER_END:
					good = false
					break
			if good:
				return p
	return Vector3.INF


# ------------------------------------------------------------------ the host: who comes over, and what they leave

func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	_host_tick -= delta
	if _host_tick > 0.0:
		return
	_host_tick = 1.0
	_call_over()
	_thank()


## A neighbour with nothing better to do walks over and stays while the music does.
func _call_over() -> void:
	var village := play.world.neighbours
	for id: int in village.homes:
		var record: Dictionary = village.homes[id]
		var plan: Dictionary = record.plan
		var pose_ := NeighbourPose.read(plan)
		var it := play.band.music_at(pose_.at, COME if not _came.has(id) else REACH + 3.0)
		if it == null or it.key < 0 or record.leaving or village.company.busy(id) or Clock.now - it.began < SOON \
				or pose_.job in [NeighbourPose.SLEEP, NeighbourPose.BOAT, NeighbourPose.ARRIVE, NeighbourPose.LEAVE, NeighbourPose.SIT] or record.phase in ["rowing", "arriving", "sleep", "rain", "to_boat", "rowing_home", "home"] or play.pastimes.at_play(id):
			_came.erase(id)
			continue
		var at := play.band.where(it)
		if _came.has(id):
			record.chat_until = Clock.now / Clock.DAY + 4.0 / Clock.DAY       # nothing else for as long as it goes on
			continue
		if (pose_.at as Vector3).distance_to(at) < 4.0:
			_came[id] = true
			continue
		var route := _way_to(pose_.at, at, id)
		if route.is_empty():
			continue
		var points: PackedVector3Array = route.points
		_came[id] = true
		record.phase = ""
		record.chat_until = Clock.now / Clock.DAY + 20.0 / Clock.DAY
		village._set_plan(id, NeighbourPose.make(route, NeighbourPose.VISIT, 0, (at - points[-1]).slide(Vector3.UP)))
		return                                   # one at a time


## To a free place in a ring round whoever plays.
func _way_to(from: Vector3, at: Vector3, id: int) -> Dictionary:
	var village := play.world.neighbours
	var first := atan2(from.x - at.x, from.z - at.z)
	for i in 6:
		var a := first + (0.7 * ceilf(i * 0.5)) * (1.0 if i % 2 else -1.0)
		var spot := at + Vector3(sin(a), 0, cos(a)) * (2.3 + 0.35 * (id % 3))
		var taken := village.homes.keys().any(func(o: int) -> bool: return o != id and (NeighbourPose.read(village.homes[o].plan).at as Vector3).distance_to(spot) < 1.0)
		if taken:
			continue
		var cell := NeighbourRoom.cell_at(spot)
		var foot := village.walk.surface(cell, Vector2(spot.x - Pieces.center(cell).x, spot.z - Pieces.center(cell).z))
		if not foot.is_finite() or absf(foot.y - at.y) > 1.2 or not village.walk.clear_at(foot):
			continue
		var route := village.walk.route(from, foot)
		if not route.is_empty():
			return route
	return {}


## Whoever lives here and is close enough to hear: where they stand, or INF.
func _fan(at: Vector3) -> Vector3:
	var world := play.world
	for id: int in world.neighbours.homes:
		var pose_ := NeighbourPose.read(world.neighbours.homes[id].plan)
		if not pose_.moving and pose_.job != NeighbourPose.SLEEP and (pose_.at as Vector3).distance_to(at) < 7.0:
			return pose_.at
	for site: IsleSite in world.isles.sites.values():
		if site.actor != null and site.home.distance_to(at) < 60.0:
			var day: Dictionary = site.actor.schedule(Clock.now)
			if day.job != 4 and (day.at as Vector3).distance_to(at) < 8.0:
				return day.at
	return Vector3.INF


## Now and then somebody who listened leaves a little something, a few times a day at most.
func _thank() -> void:
	for peer: int in _played.keys():
		if not play.band.playing(peer):
			_played.erase(peer)
	for it: Band.Player_ in play.band.on.values():
		if it.key < 0:
			continue
		var at := play.band.where(it)
		var fan := _fan(at)
		if not fan.is_finite():
			continue
		_played[it.key] = float(_played.get(it.key, 0.0)) + 1.0
		if _played[it.key] < THANKS_EVERY or randf() > 0.12:
			continue
		var p: Player = play.world.players.get(it.key)
		var token := Pets.owner_token(it.key)
		var row: Array = _thanked.get(token, [0, 0])
		if row[0] != Clock.day():
			row = [Clock.day(), 0]
		if token.is_empty() or row[1] >= THANKS_A_DAY or p == null or p.boat() != null or _lying.values().any(func(o: Dictionary) -> bool: return o["for"] == it.key):
			continue
		var side := (fan - at).slide(Vector3.UP).normalized()
		var spot := at + side.rotated(Vector3.UP, 0.35) * 0.85
		var flowers := ["daisy", "poppy", "tulip", "bluebell", "lavender"]
		_played[it.key] = 0.0
		_thanked[token] = [row[0], int(row[1]) + 1]
		_left_for.rpc(_next_id, it.key, "coin" if randf() < 0.5 else flowers[randi() % flowers.size()], spot, fan + Vector3.UP * 0.7, Clock.now)
		_next_id += 1


@rpc("authority", "reliable", "call_local")
func _left_for(id: int, peer: int, item: String, at: Vector3, from: Vector3, when: float) -> void:
	_lying[id] = {"for": peer, "item": item, "at": at, "from": from, "when": when, "asked": false, "node": null}
	if peer == Net.my_id() and Clock.now - when < 3.0:
		play.world.together.noted.emit("Somebody liked that")


## Ours are picked up when we have finished, or by walking over them.
func _things(_delta: float) -> void:
	var me := play.world.me
	for id: int in _lying.keys():
		var it: Dictionary = _lying[id]
		if it.node == null:
			var node := MeshInstance3D.new()
			node.mesh = PlayLooks.coin() if it.item == "coin" else Items.mesh_of(it.item)
			node.material_override = Critter.felt() if it.item == "coin" else Scenery.material()
			node.scale = Vector3.ONE * (1.0 if it.item == "coin" else 0.34)
			add_child(node)
			it.node = node
			if it.item == "coin" and Clock.now - float(it.when) < 1.0:
				Sfx.play_at("coin", it.at, -10.0, 1.15, 14.0)
		var t := clampf((Clock.now - float(it.when)) / 0.75, 0.0, 1.0)
		var at: Vector3 = (it.from as Vector3).lerp(it.at, t) + Vector3.UP * (0.55 * sin(PI * t) + (0.05 if it.item == "coin" else 0.12))
		it.node.global_position = at
		it.node.rotation = Vector3(PI * 0.5 * smoothstep(0.6, 1.0, t) if it.item == "coin" else 0.0, Clock.now * 0.9 + (1.0 - t) * 9.0, 0) if t < 1.0 or it.item != "coin" else Vector3(PI * 0.5, 0, 0)
		if me == null or it["for"] != me.id or it.asked or t < 1.0:
			continue
		var far := me.global_position.distance_to(it.at)
		if far < 1.9 and not play.band.playing(me.id) and Clock.now - float(it.when) > 2.0:
			it.asked = true
			_pick_up.rpc_id(1, id)


@rpc("any_peer", "reliable", "call_local")
func _pick_up(id: int) -> void:
	if not multiplayer.is_server() or not Net.active or not _lying.has(id):
		return
	var peer := Net.sender()
	var it: Dictionary = _lying[id]
	var p: Player = play.world.players.get(peer)
	if it["for"] != peer or p == null or Together.where(p).distance_to(it.at) > 3.5:
		return
	_gone.rpc(id)
	_yours.rpc_id(peer, it.item)


@rpc("authority", "reliable", "call_local")
func _gone(id: int) -> void:
	if _lying.has(id):
		if is_instance_valid(_lying[id].node):
			_lying[id].node.queue_free()
		_lying.erase(id)


@rpc("authority", "reliable", "call_local")
func _yours(item: String) -> void:
	if item == "coin":
		Save.money += COINS
		Save.touch()
	elif Items.LIST.has(item) and Items.LIST[item].has("flower"):
		Save.give({item: 1})
	else:
		return
	Sfx.play("coin" if item == "coin" else "pickup", -8.0, 1.1)
	play.world.together.noted.emit("%d coins from a listener" % COINS if item == "coin" else "A %s from a listener" % Items.name_of(item).to_lower())
