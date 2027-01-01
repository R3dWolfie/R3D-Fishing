class_name TideDay
extends Surprise
## In the morning the sea is gone, three metres of it. One walks about where one dived yesterday.
## Fish lie in pools and look at you: carry them down to the water. The buoy Bubba lives in has run
## aground and lies on its side: push it up again. And Juno's yellow ruler is out there somewhere.
## Before noon the sea comes back by itself, slowly, and nobody knows why. If nobody has helped him
## Bubba's buoy comes up the wrong way round. He sits on it and has his tea there.
##
##   state.low     how far it has gone out, in metres
##   state.pools   one row each: [where, 0 in its pool, 1 in somebody's arms, 2 back in the sea, whose arms, when]
##   state.push    [how far up the buoy is, 0 to PUSHES, and when that was]
##   state.ruler   [0, where it lies], [1, who has it] or [2]

const LOWS := [3.4, 2.6]
const EBBS := 0.035                # part of the day by which it's gone
const BACK := 0.35                 # when it begins to come back
const RISES := 95.0                # seconds until all of it is back
const BUOYS := [Vector2(-8.6, -38.4), Vector2(9.4, -38.0), Vector2(-14.5, -36.6), Vector2(14.5, -40.0), Vector2(-14.5, -40.2), Vector2(-20.5, -39.6), Vector2(18.5, -37.8), Vector2(23.5, -36.4)]
const PUSHES := 4
const SINKS := 5.0                 # seconds until it leans back a bit when nobody goes on
const ON_SIDE := 1.42
const KINDS := ["butterbelly", "sprat", "lampion", "grumpfish", "twain", "noodle_eel", "beadle"]
const KEEP := "odd_key"
const SPOKEN := ["BUBBA", "UP", "THANKS", "MEASURES", "RULER", "WET"]

const BUBBA := ["My buoy's on its side. So's my soup.", "I live round the corner. Now I live here.", "The door's under it. I came out of the window.", "It's Monday. The sea does that on Mondays.", "Can you push? I'll say when."]
const UP := ["That's it. Mind the chimney.", "When.", "It's going back. Push the other half."]
const THANKS := "It's up. Here's a key. I never lock it, though."
const MEASURES := ["It was three metres here yesterday. Now it's none.", "Somebody's let it out. I had it on the map as wet.", "My good ruler's down here somewhere. It's yellow."]
const RULER := "Thirty centimetres. It's thirty-one now. It got wet."
const WET := ["There it is again. I'll rub all that out.", "I think it was the moon. Or the Tuesday boat."]

var _buoy: Node3D
var _hull: AnimatableBody3D
var _smoke: MeshInstance3D
var _on_top: Critter
var _fish: Array[MeshInstance3D] = []
var _water: Array[MeshInstance3D] = []
var _ruler: MeshInstance3D
var _marks: Array = []              # things of the races that lie on the water, and how high
var _warned := 0
var _ran := false


static func fits(in_world: World, on: int) -> bool:
	return on > 0 and _low(in_world) > 0.0 and _berth(in_world).is_finite()


## So far out that no ship lies on the ground, or 0.
static func _low(in_world: World) -> float:
	for low: float in LOWS:
		var deep := func(spot: Vector3) -> bool: return in_world.terrain.height(spot.x, spot.z) < -(low + 1.3)
		if in_world.shipyard.ships.values().all(func(ship: Ship) -> bool: return ship.berth == Ship.Berth.HELD or ship is Tractor or deep.call(ship.global_position)) \
				and in_world.base.pieces.values().all(func(p: Base.Piece) -> bool: return not ShipDock.is_dock(p.kind) or p.kind == BalloonStage.KIND or deep.call(p.at())):
			return low
	return 0.0


static func _berth(in_world: World) -> Vector2:
	var low := _low(in_world)
	for spot: Vector2 in BUOYS:
		var on := Vector3(spot.x, in_world.terrain.height(spot.x, spot.y), spot.y)
		if on.y > 0.4 - low and in_world.bay.free_spot(on + Vector3.UP * 0.9, 1.4, 3.0) and _bare(in_world, spot, 1.3) and clear(in_world, on + Vector3.UP * 1.6, 1.25) and no_ship(in_world, on, 4.5):
			return spot
	return Vector2.INF


## Nothing grows or lies just there.
static func _bare(in_world: World, spot: Vector2, reach: float) -> bool:
	for k in in_world.harvest.spots.size():
		var there: Vector3 = in_world.harvest.spots[k]
		if Vector2(there.x, there.z).distance_to(spot) < reach and in_world.harvest.is_there(k):
			return false
	return true


func first() -> Dictionary:
	var low := _low(world)
	var berth := _berth(world)
	var spots: Array = []
	for i in mini(5 + crowd(), 11):
		for tries in 40:
			var n := i * 41 + tries
			var x := lerpf(-15.0, 15.0, Weather._roll(day * 31 + n, 1201))
			var z := lerpf(-33.0, -41.5, Weather._roll(day * 31 + n, 1202))
			var spot := ground(x, z)
			if absf(x) > 2.6 and spot.y < -0.55 and spot.y > -low + 0.45 and Vector2(x, z).distance_to(berth) > 3.0 and _bare(world, Vector2(x, z), 1.2) \
					and world.bay.free_spot(spot + Vector3.UP * 0.8, 0.8) and spots.all(func(one: Vector3) -> bool: return one.distance_to(spot) > 2.6):
				spots.append(spot)
				break
	var lost: Vector3 = spots.pop_back() if not spots.is_empty() else ground(6.0, -36.0)
	return {"low": low, "berth": berth, "pools": spots.map(func(spot: Vector3) -> Array: return [spot, 0, 0, 0.0]), "push": [0, 0.0], "ruler": [0, lost], "busy": ["bubba"]}


func until() -> float:
	return 0.66


# ------------------------------------------------------------------ the sea

## How far the water has gone down just now.
func sunk() -> float:
	return float(state.get("low", 0.0)) * smoothstep(0.0, EBBS, Clock.part()) * (1.0 - smoothstep(0.0, RISES, Clock.now - at(BACK)))


func _physics_process(_delta: float) -> void:
	if world.great.showing() or not state.has("low"):
		return
	_set_sea(sunk())
	if _hull != null:
		_hull.global_transform = buoy_pose()


func _set_sea(down: float) -> void:
	Ocean.level = Vector4(-down, 0, 0, 1.0 - 0.55 * clampf(down, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("sea_level", Ocean.level)
	# The buoys of the races go along by themselves, what's written on them doesn't.
	for one: Array in _marks:
		if is_instance_valid(one[0]):
			(one[0] as Node3D).position.y = float(one[1]) - down


func leave() -> void:
	if not world.great.showing():
		_set_sea(0.0)


# ------------------------------------------------------------------ the buoy

func berth_at() -> Vector3:
	return ground(state.berth.x, state.berth.y)


## Of the pushes it needs, how many it has. It leans back when nobody goes on.
func pushed() -> float:
	var n := float(state.push[0])
	if n >= PUSHES:
		return PUSHES
	return maxf(0.0, n - maxf(0.0, Clock.now - float(state.push[1]) - SINKS) * 0.5)


func upright() -> bool:
	return int(state.push[0]) >= PUSHES


## On its side in the sand, then up with the water: the right way round if somebody helped.
func buoy_pose() -> Transform3D:
	var spot := berth_at()
	var floats := clampf((-sunk() - spot.y) / 1.5, 0.0, 1.0)
	var t := Clock.now - float(state.push[1])
	var gives := smoothstep(0.0, 0.7, t)                  # a push takes a moment
	var share := lerpf(maxf(pushed() - 1.0, 0.0), pushed(), gives) / PUSHES if t < 0.7 else pushed() / PUSHES
	var wobble := sin(t * 5.0) * exp(-t * 1.3) * (0.16 if upright() else 0.05)
	var lean: float = ON_SIDE * (1.0 - smoothstep(0.0, 1.0, share)) + wobble * gives
	var low := spot.y + lerpf(TideLooks.BIG - 0.06, 1.16, 1.0 - clampf(lean / ON_SIDE, 0.0, 1.0))
	if not upright():
		lean = lerpf(lean, PI, smoothstep(0.35, 1.0, floats))
	else:
		lean += sin(Clock.now * 1.3) * 0.05 * floats
	var y := maxf(low, Ocean.height(spot.x, spot.z) + (0.22 if upright() else 0.05)) if floats > 0.0 else low
	# In the evening it drifts off, home round the corner.
	var out := signf(state.berth.x)
	var goes := maxf(0.0, Clock.now - at(0.585)) * 0.55
	var turn := Basis(Vector3.UP, -out * 0.55 + 0.10 * sin(Clock.now * 0.17) * floats)
	return Transform3D(turn * Basis(Vector3.BACK, lean), Vector3(spot.x + out * goes, y, spot.z - goes * 0.55))


# ------------------------------------------------------------------ the host

func tick(_delta: float) -> void:
	var part := Clock.part()
	var folk: Dictionary = state.get("folk", {})
	if part > EBBS and part < BACK:
		if not folk.has("by"):
			var spot := ground(-3.6 if state.berth.x > 0.0 else 4.2, -35.4)
			for x: float in [6.5, 9.5, 12.5]:
				if not world.bay.free_spot(spot + Vector3.UP * 0.9, 0.5):
					spot = ground(signf(spot.x) * x, -36.4)
			put("by", somebody(["juno"]), NeighbourPose.still(spot, NeighbourPose.WAIT, 0, Vector3(-spot.x, 0, -3.0)))
		if not folk.has("bubba"):
			var here := berth_at()
			var spot := ground(here.x + signf(here.x) * 1.2, here.z + 2.1)
			put("bubba", "bubba", NeighbourPose.still(spot, NeighbourPose.WAIT, 0, here - spot))
	elif part >= BACK:
		go_home("by")
		if folk.has("bubba") and sunk() < -berth_at().y + 0.15:
			folk = folk.duplicate()
			folk.erase("bubba")                        # up he climbs
			all.share({"folk": folk})
	tidy_folk()
	if part >= BACK and part < BACK + 0.05 and not _ran:
		_ran = true
		all.happen("back")
	if part > EBBS:
		_pools()
	# Fish far from everybody rest where they are. Not in the air, though.
	for f: Shoal.Fish in world.shoal.fish.values():
		if f.mode == Shoal.Mode.SWIM and f.pos.y > Ocean.level.x - 0.6 and not FishDB.get_species(f.species).get("cave", false):
			f.pos.y = Ocean.level.x - 0.6
	if state.ruler[0] == 1:
		var p: Player = world.players.get(state.ruler[1])
		if p == null or p.asleep:
			all.share({"ruler": [0, ground(5.0, -36.0) if p == null else world.isles.player_pos(p)]})


func _pools() -> void:
	for i in state.pools.size():
		var one: Array = state.pools[i]
		if one[1] == 0 and sunk() < -(one[0] as Vector3).y - 0.3:
			_free(i, one[0])
		elif one[1] == 1:
			var p: Player = world.players.get(one[2])
			if p == null or p.asleep:
				state.pools[i] = [one[0], 0, 0, 0.0]
				all.share({"pools": state.pools})
				continue
			var feet := world.isles.player_pos(p)
			if feet.y < Ocean.height(feet.x, feet.z) - 0.25:
				_free(i, feet - p.look_basis().z * Vector3(1, 0, 1) * 0.9)


func _free(i: int, from: Vector3) -> void:
	var by := int(state.pools[i][2])
	state.pools[i] = [Vector3(from.x, minf(from.y, -sunk() - 0.25), from.z), 2, by, Clock.now]
	all.share({"pools": state.pools})
	if by > 0:
		all.happen("free", i)


func words(slot: String, turn: int, _peer: int) -> String:
	var lines: Array = MEASURES if Clock.part() < BACK else WET
	if slot == "bubba":
		lines = [THANKS] if upright() else BUBBA
	return lines[turn % lines.size()]


func carries(peer: int) -> bool:
	return state.pools.any(func(one: Array) -> bool: return one[1] == 1 and one[2] == peer) or state.ruler[0] == 1 and state.ruler[1] == peer


func asked(peer: int, p: Player, what: String, arg: Variant) -> void:
	match what:
		"talk": answer(peer, p, arg)
		"push":
			if not upright() and Clock.part() > EBBS and sunk() > 1.2 and close(p, buoy_pose().origin, REACH + 2.4):
				var n := ceili(pushed()) + 1
				all.share({"push": [mini(n, PUSHES), Clock.now]})
				all.happen("push")
				say("bubba", THANKS if n >= PUSHES else UP[(n - 1) % UP.size()])
		"key":
			if upright() and close(p, buoy_pose().origin, REACH + 2.4) and not all.own(peer).get("key", false):
				all.set_own(peer, "key", true)
				all.give(peer, {KEEP: 1}, "Bubba's spare key")
		"lift":
			if arg is int and arg >= 0 and arg < state.pools.size() and state.pools[arg][1] == 0 and close(p, state.pools[arg][0]) and not carries(peer):
				state.pools[arg] = [state.pools[arg][0], 1, peer, Clock.now]
				all.share({"pools": state.pools})
				all.happen("lift", peer)
		"ruler":
			if state.ruler[0] == 0 and close(p, state.ruler[1]) and not carries(peer):
				all.share({"ruler": [1, peer]})
		"measure":
			if state.ruler[0] == 1 and state.ruler[1] == peer and state.get("folk", {}).has("by") and close(p, NeighbourPose.read(state.folk.by.plan).at):
				all.share({"ruler": [2]})
				say("by", RULER)


# ------------------------------------------------------------------ paws

func hands(h: Hands, _delta: float) -> bool:
	if _buoy == null or Clock.part() < EBBS:
		return false
	var p := h.player
	if p.global_position.distance_squared_to(berth_at()) < 8.0 ** 2:
		var middle := buoy_pose().origin
		var spare: bool = upright() and not all.mine.get("key", false)
		var line := "E  Take the spare key" if spare else "E  Push it upright\n%s" % ("Once more" if pushed() > PUSHES - 1.5 else "Bubba lives in it")
		if (not upright() and sunk() > 1.2 or spare) and offer(h, middle + (p.eye() - middle).normalized() * 0.7, line, REACH, 0.82):
			if Controls.tapped("interact"):
				if spare and not Save.room_for({KEEP: 1}):
					h._say("Your pack is full")
				else:
					p.swing()
					all.ask("key" if spare else "push")
			return true
	var measures: bool = state.ruler[0] == 1 and state.ruler[1] == p.id
	if measures and actors.has("by") and offer(h, actors.by.position + Vector3.UP * 0.9, "E  Give %s the ruler" % title("by"), REACH + 0.8, 0.88):
		if Controls.tapped("interact"):
			p.swing()
			all.ask("measure")
		return true
	if carries(p.id):
		if talk(h):
			return true
		h.prompt = "%s is looking for it" % (title("by") if state.get("folk", {}).has("by") else "Somebody") if measures else "Take it down to the water"
		return false
	if state.ruler[0] == 0 and offer(h, (state.ruler[1] as Vector3) + Vector3.UP * 0.05, "E  Pick up the yellow ruler", REACH, 0.95):
		if Controls.tapped("interact"):
			p.swing()
			Sfx.play("pickup", -10.0)
			all.ask("ruler")
		return true
	for i in state.pools.size():
		if state.pools[i][1] == 0 and offer(h, (state.pools[i][0] as Vector3) + Vector3.UP * 0.12, "E  Carry it back to the sea\nIt's looking at you", REACH, 0.93):
			if Controls.tapped("interact"):
				p.swing()
				all.ask("lift", i)
			return true
	return talk(h)


# ------------------------------------------------------------------ what it looks like

func changed(keys: Array) -> void:
	super.changed(keys)
	if "berth" in keys and _hull == null:
		_make()


func _make() -> void:
	_find_marks()
	_hull = AnimatableBody3D.new()
	_hull.sync_to_physics = false
	_hull.collision_layer = 1
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.98
	shape.shape = ball
	_hull.add_child(shape)
	add_child(_hull)
	_hull.global_transform = buoy_pose()
	if Net.dedicated:
		return
	_buoy = Node3D.new()
	_hull.add_child(_buoy)
	mesh(_buoy, TideLooks.buoy(), Vector3.ZERO, 200.0)
	_on_top = body("top", CafePeople.look("bubba"), _buoy)
	_on_top.sitting = true
	mesh(_on_top.hand, OddLooks.cup(), Vector3(0, 0.0, -0.05), 40.0)
	_smoke = mesh(self, KitchenLooks._cached("steam", KitchenLooks._vapour.bind(false)), Vector3.ZERO, 60.0, KitchenLooks.steam_mat())
	_smoke.set_instance_shader_parameter("steam_pose", Vector4(0.7, 10.0, 0.0, 1.0e9))
	_smoke.set_instance_shader_parameter("steam_strength", 1.2)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ruler = mesh(self, TideLooks.ruler(), Vector3.ZERO, 50.0)
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://shaders/odd_pool.gdshader")
	for one: Array in state.pools:
		var kind := maxi(FishDB.ids().find(KINDS[posmod(day + _fish.size() * 3, KINDS.size())]), 0)
		var tail := mesh(self, FishMesh.get_mesh(kind), Vector3.ZERO, 60.0, FishLook.skin(1.0, true))
		tail.set_meta("big", clampf(float(FishDB.get_species(kind).length) * 0.75, 0.34, 0.62))
		_fish.append(tail)
		var spot: Vector3 = one[0]
		var puddle := mesh(self, TideLooks.pool(), spot + Vector3(0, 0.035, 0), 60.0, wet)
		var steep := Vector3(ground(spot.x - 0.8, spot.z).y - ground(spot.x + 0.8, spot.z).y, 1.6, ground(spot.x, spot.z - 0.8).y - ground(spot.x, spot.z + 0.8).y).normalized()
		puddle.basis = Basis(Quaternion(Vector3.UP, steep)) * Basis(Vector3.UP, _water.size() * 1.7)
		_water.append(puddle)


## Signs and numbers on whatever floats by its shader (race_float.gdshader).
func _find_marks() -> void:
	var roots: Array = [world.racing._ready_root] if world.racing._ready_root != null else []
	for p: Base.Piece in world.base.pieces.values():
		if p.kind in ["race_buoy", "start_bell"] and absf(p.pos.y) < 0.3 and is_instance_valid(p.node):
			roots.append(p.node)
	for root: Node in roots:
		var parts := root.find_children("*", "GeometryInstance3D", true, false)
		var floating := {}
		for one: GeometryInstance3D in parts:
			var mat := one.material_override as ShaderMaterial
			if mat != null and mat.get_shader_parameter("floating") == 1.0:
				floating[one] = true
				floating[one.get_parent()] = true
		for one: GeometryInstance3D in parts:
			if not floating.has(one) and floating.has(one.get_parent()):
				_marks.append([one, one.position.y])


func happened(what: String, arg: Variant) -> void:
	if _buoy == null:
		return
	match what:
		"back":
			if world.me != null:
				Surprises.far_sound("odd_rush", world.me.global_position, 4.0)
				_warn(1)
		"push":
			look_there(_hull.position)
			Surprises.sound("walnut_wood", _hull.position, -4.0, 1.2, 40.0)
		"lift": Surprises.sound("plop", _hull.position, -10.0, 1.2, 30.0)
		"free":
			if arg is int and arg < state.pools.size():
				var spot: Vector3 = state.pools[arg][0]
				WaterLooks.splash(self, Vector3(spot.x, Ocean.height(spot.x, spot.z), spot.z), 0.5)
				Surprises.sound("splash", spot, -10.0, 1.3, 30.0)


## Whoever is down there is told, and once more when it gets to their knees.
func _warn(n: int) -> void:
	if world.me != null and _warned < n and world.me.global_position.y < 0.2 and not world.me.swimming:
		all.said.emit("The sea is coming back" if n == 1 else "The sea is coming back, up to the beach")
	_warned = maxi(_warned, n)


func draw(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if _buoy == null or cam == null:
		return
	var me_ := world.me
	if Clock.now > at(BACK) + 5.0 and me_ != null and me_.global_position.y < -0.6 and Ocean.level.x > me_.global_position.y + 0.3:
		_warn(2)
	var up := upright()
	_on_top.visible = Clock.part() > BACK and not state.get("folk", {}).has("bubba")
	if _on_top.visible:
		# On the roof beside the chimney, or on the bottom, with the same cup of tea.
		_on_top.position = TideLooks.TOP + Vector3(0, -0.27, 0) if up else TideLooks.KEEL + Vector3(0, 0.34, 0)
		_on_top.rotation = Vector3(0, PI + 0.4, 0) if up else Vector3(0, PI - 0.3, PI)
		_on_top.working = -0.55 + 0.25 * maxf(0.0, sin(Clock.now * 0.5))
	_smoke.visible = up
	_smoke.global_position = _buoy.to_global(Vector3(0.40, 1.68, -0.14))
	_draw_ruler(cam)
	_draw_pools(cam)


## Where somebody holds what they carry: in our own paws, or before a friend's belly.
func _held_by(peer: int, cam: Camera3D, low: float) -> Transform3D:
	var p: Player = world.players.get(peer)
	if p == null:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -60, 0))
	if p.local and cam == p.camera:
		return cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.02, -0.40 + low, -0.82))
	var body_ := Sweet.body_of(p)
	var on := bearer(body_).global_transform.orthonormalized() if body_ != null else Transform3D(Basis(Vector3.UP, p.yaw), world.isles.player_pos(p))
	return on * Transform3D(Basis.IDENTITY, Vector3(0, 0.72 + low, -0.50))


func _draw_ruler(cam: Camera3D) -> void:
	_ruler.visible = true
	match int(state.ruler[0]):
		0: _ruler.global_transform = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 0.12), (state.ruler[1] as Vector3) + Vector3.UP * 0.03)
		1: _ruler.global_transform = _held_by(state.ruler[1], cam, 0.04) * Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3.ZERO)
		_:
			var actor: NeighbourActor = actors.get("by")
			_ruler.visible = actor != null and actor.critter != null
			if _ruler.visible:
				_ruler.global_transform = actor.critter.hand.global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, 1.2) * Basis(Vector3.RIGHT, 0.4), Vector3(0, 0.02, -0.04))


func _draw_pools(cam: Camera3D) -> void:
	for i in state.pools.size():
		var one: Array = state.pools[i]
		var tail := _fish[i]
		var size: float = tail.get_meta("big")
		var big := Basis.from_scale(Vector3.ONE * size)
		var spot: Vector3 = one[0]
		_water[i].visible = Clock.part() > EBBS * 0.7 and sunk() > -_water[i].position.y
		tail.visible = true
		match int(one[1]):
			0:
				# On its side, and it turns to follow whoever comes by.
				var to := cam.global_position - spot
				var flap := maxf(0.0, sin(Clock.now * 0.8 + i * 2.0) - 0.9) * 8.0 * sin(Clock.now * 24.0)
				var yaw := atan2(-to.x, -to.z) + PI * 0.5 + 0.10 * sin(Clock.now * 0.7 + i) + flap * 0.25
				tail.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 1.12) * big, spot + Vector3(0, 0.25 * size + absf(flap) * 0.05, 0))
			1:
				tail.global_transform = _held_by(one[2], cam, 0.0) * Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.28 * sin(Clock.now * 8.0)) * big, Vector3.ZERO)
			_:
				# Once round to look, and off into the deep.
				var t := Clock.now - float(one[3])
				tail.visible = t < 9.0
				var a := minf(t, 2.9) * TAU / 2.9
				var here := spot + Vector3(sin(a) * 0.8, 0, cos(a) * 0.8 - 0.8)
				var yaw := a - PI * 0.5
				if t > 2.9:
					here += Vector3(-1.0, -0.35, -0.7).normalized() * (t - 2.9) * 3.0
					yaw = 0.96
				here.y = minf(here.y, Ocean.height(here.x, here.z) - 0.2)
				tail.global_transform = Transform3D(Basis(Vector3.UP, yaw + 0.3 * sin(t * 12.0)) * big, here)
