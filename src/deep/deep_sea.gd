class_name DeepSea
extends Node3D
## Life in the two deep places. Everything that moves runs on the shared clock, in
## shaders; the host only keeps which lantern has given its breath away.
##
## The Smoker Field: chimneys puff warm water, and it carries a swimmer up. Mittens and
## crabs keep warm round them. The Well: lanterns rise and sink with a bubble of air.

const LANTERNS := 64
const LANTERN_TOUCH := 2.1
const LANTERN_AIR := 45.0            # about two bottles
const LANTERN_REST := 50.0           # until its bubble has grown back
const LEASE := 0.25
const PLUMES := 40
const PLUME_HIGH := 34.0             # how far above a chimney the water still lifts
const PLUME_PUSH := 24.0             # against the swimmer's own slowing, about 6 m/s
const NEAR := 130.0                  # anything is drawn within this
const WELL := Vector2(10, -395)      # SeaMap.LENS[3].at
const FLOOR := -187.0

var world: World
var plumes := PackedVector3Array()   # their mouths
var _plume_size := PackedFloat32Array()
var _cells := {}                     # Vector2i of 12 m -> plume numbers
var _mine := PackedVector4Array()    # per lantern: turn, distance / 40, start, spare
var _again := {}                     # host: lantern -> when it has air again
var _asked := {}                     # host: peer -> when they may breathe from one again
var _full := PackedFloat32Array()    # what we draw, 0 to 1
var _lamps: Array[MultiMesh] = []     # bodies, bubbles and their glow
var _smokers := Node3D.new()
var _well := Node3D.new()
var _left := 0.0
var _look_left := 0.0
var _pick_left := 0.0
var _sound_left := 1.0
var _shells := PackedInt32Array()
var _lights: Array[OmniLight3D] = []
var _lit := [0, 1, 2, 3]
var _told := {}                      # words said once in a visit


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1187
	for i in LANTERNS:
		_mine.append(Vector4(fposmod(i * 0.7548777, 1.0), (5.0 + 25.0 * pow(rng.randf(), 1.25)) / 40.0, fposmod(i * 0.5698403, 1.0), 1.0))
		_full.append(1.0)
	_pick_plumes()
	if DisplayServer.get_name() == "headless":
		return
	add_child(_smokers)
	add_child(_well)
	for i in world.harvest.kinds.size():
		if world.harvest.kinds[i] == DeepData.PEARL_NODE:
			_shells.append(i)
	DeepLooks.use_ground(world.terrain.mat.get_shader_parameter("heights"))
	_draw_smokers(rng)
	_draw_well(rng)


func reset() -> void:
	_again.clear()
	_asked.clear()
	_told.clear()
	for i in LANTERNS:
		_full[i] = 1.0


# ------------------------------------------------------------------ warm water

## The biggest chimneys, well apart, so there's room to swim up each one.
func _pick_plumes() -> void:
	var order := world.scenery.chimneys.duplicate()
	order.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.basis.x.length_squared() > b.basis.x.length_squared())
	for c: Transform3D in order:
		var mouth := c * Vector3(0.44, 5.3, 0)
		if Array(plumes).any(func(p: Vector3) -> bool: return Vector2(p.x - mouth.x, p.z - mouth.z).length() < 6.0):
			continue
		_cells.get_or_add(Vector2i(floori(mouth.x / 12.0), floori(mouth.z / 12.0)), []).append(plumes.size())
		plumes.append(mouth)
		_plume_size.append(c.basis.x.length())
		if plumes.size() >= PLUMES:
			return


## How hard the warm water pushes up here, 0 to 1.
func warmth(at: Vector3) -> float:
	if at.y > -30.0 or _cells.is_empty():
		return 0.0
	var best := 0.0
	var c := Vector2i(floori(at.x / 12.0), floori(at.z / 12.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in _cells.get(c + Vector2i(dx, dz), []):
				var mouth := plumes[i]
				var up := at.y - mouth.y
				if up < -1.2 or up > PLUME_HIGH:
					continue
				var wide := 1.5 + up * 0.09
				var off := Vector2(at.x - mouth.x, at.z - mouth.z).length()
				best = maxf(best, (1.0 - smoothstep(wide * 0.6, wide * 1.35, off)) * (1.0 - smoothstep(PLUME_HIGH * 0.55, PLUME_HIGH, up)))
	return best


## Speed to add to someone swimming here, each second.
func lift(p: Player) -> float:
	var warm := warmth(p.eye())
	if warm > 0.25:
		_say(p, "warm", "The warm water carries you up")
	return warm * PLUME_PUSH


# ------------------------------------------------------------------ lanterns

## Where lantern `i` is. The shader does the same sum.
func lantern_at(i: int, now := Clock.now) -> Vector3:
	var m := _mine[i]
	var a := m.x * TAU + now * 0.02
	var r := m.y * 40.0 + 1.5 * sin(now * 0.11 + m.z * TAU)
	var y := lerpf(-182.0, -72.0, 0.5 - 0.5 * cos(TAU * (now / 260.0 + m.z)))
	return Vector3(WELL.x + cos(a) * r, y, WELL.y + sin(a) * r)


func has_air(i: int) -> bool:
	return Clock.now >= float(_again.get(i, -1.0)) if multiplayer.is_server() else _full[i] > 0.95


static func in_well(at: Vector3) -> bool:
	return at.y < -60.0 and Vector2(at.x, at.z).distance_to(WELL) < 62.0


## Host: whoever swims up to a full lantern gets its breath.
func _give_air() -> void:
	for p: Player in world.players.values():
		var at := DiveWorld.eye(p)
		if not in_well(at) or p.frozen or p.asleep or not DiveWorld.wet(p) or not DiveWorld.room_for_air(p) or Clock.now < float(_asked.get(p.id, -1.0)):
			continue
		for i in LANTERNS:
			if lantern_at(i).distance_squared_to(at) > LANTERN_TOUCH * LANTERN_TOUCH or not has_air(i):
				continue
			_again[i] = Clock.now + LANTERN_REST
			_asked[p.id] = Clock.now + 1.5
			_breath.rpc_id(p.id)
			_popped.rpc(i)
			break


@rpc("authority", "reliable", "call_local")
func _breath() -> void:
	if world.me != null and not world.me.frozen and DiveWorld.wet(world.me):
		world.me.dive.give_air(LANTERN_AIR)
		_say(world.me, "lantern", "A breath from the lantern. Its bubble grows back in a while")


@rpc("authority", "unreliable", "call_local")
func _popped(i: int) -> void:
	if i < 0 or i >= LANTERNS:
		return
	_full[i] = 0.0
	Sfx.play_at("plop", lantern_at(i), -6.0, 1.35, 26.0)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0 or not Net.active:
		return
	_left = LEASE
	if multiplayer.is_server():
		_give_air()
	for i in LANTERNS:
		# The bubble waits, then swells during the last part of its rest.
		if _full[i] < 1.0:
			_full[i] = minf(1.0, _full[i] + LEASE / LANTERN_REST)


# ------------------------------------------------------------------ shells

## What a wish shell says, and whether its pearl can be taken now.
static func shell_ready(hands: Hands, at: Vector3) -> bool:
	if DeepData.shell_open(at) >= 0.4:
		hands.prompt = "E  Wish pearl"
		return true
	hands.prompt = "The shell is closed. It opens by itself"
	return false


# ------------------------------------------------------------------ pictures

func _process(delta: float) -> void:
	var me := world.me
	if me == null or DisplayServer.get_name() == "headless":
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var smokers := Vector2(eye.x - 245.0, eye.z + 285.0).length() < 120.0 + NEAR
	var well := Vector2(eye.x, eye.z).distance_to(WELL) < 60.0 + NEAR
	_smokers.visible = smokers and eye.y < 20.0
	_well.visible = well and eye.y < 20.0
	if _well.visible:
		for i in LANTERNS:
			var m := _mine[i]
			var swell := smoothstep(0.55, 1.0, _full[i])
			if not is_equal_approx(m.w, swell):
				_mine[i].w = swell
				var c := Color(m.x, m.y, m.z, swell)
				for part in _lamps:
					part.set_instance_custom_data(i, c)
		_shine(eye, delta)
	_murmur(eye, delta)
	_look_left -= delta
	if _smokers.visible and _look_left <= 0.0:
		_look_left = 0.05
		_welcome(eye)
	if well and in_well(me.eye()) and me.under and me.eye().y < -84.0:
		_say(me, "well", "The lanterns carry air. Swim up close to one for a breath")


## The nearest chimney mutters like a kettle, and a shell chimes when it opens.
func _murmur(eye: Vector3, delta: float) -> void:
	_sound_left -= delta
	if _sound_left > 0.0:
		return
	_sound_left = 0.5
	if _smokers.visible:
		var near := -1
		for i in plumes.size():
			if plumes[i].distance_squared_to(eye) < 484.0 and (near < 0 or plumes[i].distance_squared_to(eye) < plumes[near].distance_squared_to(eye)):
				near = i
		if near >= 0:
			_sound_left = randf_range(2.2, 4.0)
			Sfx.play_at("smoker_mutter", plumes[near], -7.0, randf_range(0.85, 1.12), 24.0)
	if _well.visible and eye.y < -150.0:
		for i in _shells:
			var at := world.harvest.spots[i]
			if world.harvest.is_there(i) and at.distance_squared_to(eye) < 400.0 and DeepData.shell_open(at) > 0.2 and DeepData.shell_open(at, Clock.now - 0.6) < 0.2:
				Sfx.play_at("shell_chime", at, -11.0, randf_range(0.96, 1.05), 22.0)


## A few real lights go with the nearest lanterns, so they light the walls and each other.
func _shine(eye: Vector3, delta: float) -> void:
	_pick_left -= delta
	if _pick_left <= 0.0:
		_pick_left = 0.4
		var order := range(LANTERNS)
		var far := PackedFloat32Array()
		for i in LANTERNS:
			far.append(lantern_at(i).distance_squared_to(eye))
		order.sort_custom(func(a: int, b: int) -> bool: return far[a] < far[b])
		for n in _lights.size():
			if order[n] != _lit[n] and not order.slice(0, _lights.size()).has(_lit[n]):
				_lit[n] = order.filter(func(i: int) -> bool: return not _lit.has(i))[0]
	for n in _lights.size():
		var want := lantern_at(_lit[n]) + Vector3.UP * 0.2
		# Hands over softly from one lantern to the next.
		var jump := _lights[n].position.distance_to(want) > 1.5
		_lights[n].light_energy = move_toward(_lights[n].light_energy, 0.0 if jump else 1.7, delta * 3.0)
		if not jump or _lights[n].light_energy <= 0.01:
			_lights[n].position = want


## Tells the mittens who is near. They're shy up close and wave from further off.
func _welcome(eye: Vector3) -> void:
	var list := PackedVector4Array()
	for p: Player in world.players.values():
		var at := p.global_position + Vector3.UP * 0.8
		if at.distance_squared_to(eye) < 2500.0 and list.size() < 8:
			list.append(Vector4(at.x, at.y, at.z, 1.0))
	while list.size() < 8:
		list.append(Vector4.ZERO)
	DeepLooks.material(DeepLooks.Mode.MITTENS).set_shader_parameter("guests", list)


## Once a visit, and not over something more important.
func _say(p: Player, key: String, words: String) -> void:
	if p == world.me and not _told.has(key) and p.angler != null:
		_told[key] = true
		p.angler.message.emit(words)


func _many(mesh: Mesh, mat: Material, turns: Array[Transform3D], custom: PackedColorArray, far: float, under: Node3D, grow := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = mesh
	mm.instance_count = turns.size()
	for i in turns.size():
		mm.set_instance_transform(i, turns[i])
		if not custom.is_empty():
			mm.set_instance_custom_data(i, custom[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = grow
	if far > 0.0:
		Settings.draw_until(node, far)
	under.add_child(node)
	return node


## One node per 40 m square, so only what's close gets drawn.
func _in_squares(mesh: Mesh, mat: Material, turns: Array[Transform3D], custom: PackedColorArray, far: float, under: Node3D, grow := 0.0, reach := 0.0) -> void:
	var squares := {}
	for i in turns.size():
		squares.get_or_add(Vector2i(floori(turns[i].origin.x / 40.0), floori(turns[i].origin.z / 40.0)), []).append(i)
	for list: Array in squares.values():
		var some: Array[Transform3D] = []
		var data := PackedColorArray()
		for i: int in list:
			some.append(turns[i])
			if not custom.is_empty():
				data.append(custom[i])
		var node := _many(mesh, mat, some, data, far, under, grow)
		if reach > 0.0 and not Net.dedicated:
			world.base.reef.sea.add_field(node.multimesh, some, reach, 1.3)       # rooms under water keep it out


func _draw_smokers(rng: RandomNumberGenerator) -> void:
	var steam := ShaderMaterial.new()
	steam.shader = preload("res://shaders/deep_plume.gdshader")
	steam.render_priority = Undersea.AFTER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	var turns: Array[Transform3D] = []
	var custom := PackedColorArray()
	for i in plumes.size():
		for j in 14:
			var speck := j >= 8
			turns.append(Transform3D(Basis.from_scale(Vector3.ONE * lerpf(0.8, 1.25, clampf(_plume_size[i] / 2.2, 0.0, 1.0))), plumes[i]))
			custom.append(Color(fposmod((j / 8.0 if not speck else j / 6.0) + i * 0.37, 1.0), rng.randf(), rng.randf(), 1.0 if speck else 0.0))
	_in_squares(quad, steam, turns, custom, 85.0, _smokers, 20.0)
	# Mittens and crabs gather at the chimneys, wherever the ground is kind enough.
	var tubs: Array[Transform3D] = []
	var crabs: Array[Transform3D] = []
	var walks := PackedColorArray()
	for i in world.scenery.chimneys.size():
		var c := world.scenery.chimneys[i]
		var size := c.basis.x.length()
		var foot := c.origin
		for j in 2:
			var a := rng.randf() * TAU
			var r := size * 1.4 + rng.randf_range(0.5, 1.5)
			var at := Vector3(foot.x + cos(a) * r, 0.0, foot.z + sin(a) * r)
			at.y = world.terrain.height(at.x, at.z)
			if world.terrain.slope(at.x, at.z) > 0.9 or world.terrain.is_cut(at.x, at.z) or _in_a_chimney(at, 0.5) or DeepData.in_rock(world.scenery.deep_rocks, Vector2(at.x, at.z), 0.4) or world.harvest.covers(at, 1.2):
				continue
			tubs.append(Transform3D(world.terrain.lean(at.x, at.z, 0.5) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.35)), at))
		if i % 2 == 0 and world.terrain.slope(foot.x, foot.z) < 0.7:
			var r := size * 1.34 + rng.randf_range(0.5, 1.6)
			crabs.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.15)), Vector3(foot.x, foot.y, foot.z)))
			walks.append(Color(r, rng.randf(), rng.randf_range(0.7, 1.3), rng.randi() % 2))
	_in_squares(DeepLooks.mittens(), DeepLooks.material(DeepLooks.Mode.MITTENS), tubs, PackedColorArray(), 60.0, _smokers, 0.5, 0.7)
	_in_squares(DeepLooks.crab(), DeepLooks.material(DeepLooks.Mode.CRAB), crabs, walks, 45.0, _smokers, 7.0, 4.0)


func _in_a_chimney(at: Vector3, room: float) -> bool:
	for c: Transform3D in world.scenery.chimneys:
		if Vector2(c.origin.x - at.x, c.origin.z - at.z).length() < c.basis.x.length() * 1.3 + room:
			return true
	return false


func _draw_well(rng: RandomNumberGenerator) -> void:
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://shaders/deep_lantern.gdshader")
	var air := ShaderMaterial.new()
	air.shader = preload("res://shaders/deep_bubble.gdshader")
	air.render_priority = Undersea.AFTER
	var turns: Array[Transform3D] = []
	var custom := PackedColorArray()
	for m in _mine:
		turns.append(Transform3D.IDENTITY)
		custom.append(Color(m.x, m.y, m.z, m.w))
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://shaders/deep_halo.gdshader")
	shine.render_priority = Undersea.AFTER
	var quad := QuadMesh.new()
	for pair: Array in [[DeepLooks.lantern(), paper], [DeepLooks.bubble(), air], [quad, shine]]:
		var node := _many(pair[0], pair[1], turns, custom, 0.0, _well)
		node.position = Vector3(WELL.x, 0, WELL.y)
		node.custom_aabb = AABB(Vector3(-35, -190, -35), Vector3(70, 125, 70))
		_lamps.append(node.multimesh)
	# A few real lights travel with the nearest ones, see _shine.
	for i in 4:
		var light := OmniLight3D.new()
		light.light_color = Color("ffc79a")
		light.omni_range = 11.0
		light.light_energy = 1.7
		_well.add_child(light)
		_lights.append(light)
	# The column of light, from above the rim down to the lens.
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 3.4
	tube.bottom_radius = 7.5
	tube.height = 132.0
	tube.radial_segments = 40
	tube.rings = 12
	tube.cap_top = false
	tube.cap_bottom = false
	beam.mesh = tube
	var pale := ShaderMaterial.new()
	pale.shader = preload("res://shaders/deep_beam.gdshader")
	pale.render_priority = Undersea.AFTER
	beam.material_override = pale
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(WELL.x, FLOOR + tube.height * 0.5, WELL.y)
	_well.add_child(beam)
	_dress_floor(rng)


## Coins, small lost things and the bucket.
func _dress_floor(rng: RandomNumberGenerator) -> void:
	var coins: Array[Transform3D] = []
	for i in 260:
		var a := rng.randf() * TAU
		var r := 2.5 + 19.0 * pow(rng.randf(), 1.5)
		var at := Vector3(WELL.x + cos(a) * r, 0, WELL.y + sin(a) * r)
		if DeepData.in_rock(world.scenery.deep_rocks, Vector2(at.x, at.z), -0.2):
			continue
		at.y = world.terrain.height(at.x, at.z) + 0.01
		var lie := world.terrain.lean(at.x, at.z, 0.3) * Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
		coins.append(Transform3D(lie.scaled(Vector3.ONE * rng.randf_range(0.8, 1.5)), at))
	_many(DeepLooks.coin(), DeepLooks.material(DeepLooks.Mode.COIN), coins, PackedColorArray(), 70.0, _well, 1.0)
	for i in 4:
		var a := 0.6 + i * 1.62
		var at := Vector3(WELL.x + cos(a) * 8.5, 0, WELL.y + sin(a) * 8.5)
		at.y = world.terrain.height(at.x, at.z)
		var thing := MeshInstance3D.new()
		thing.mesh = DeepLooks.keepsake(i)
		thing.material_override = DeepLooks.material(DeepLooks.Mode.STILL)
		thing.transform = Transform3D(world.terrain.lean(at.x, at.z, 0.6) * Basis(Vector3.UP, a * 2.0).scaled(Vector3.ONE * 1.5), at)
		Settings.draw_until(thing, 70.0)
		_well.add_child(thing)
	var bucket := MeshInstance3D.new()
	bucket.mesh = DeepLooks.bucket()
	bucket.material_override = DeepLooks.material(DeepLooks.Mode.STILL)
	bucket.transform = bucket_pose()
	Settings.draw_until(bucket, 110.0)
	_well.add_child(bucket)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffc36b")
	glow.omni_range = 9.0
	glow.light_energy = 2.2
	glow.position = bucket.transform * Vector3(0, 0, -0.4)
	_well.add_child(glow)


## The bucket lies on its side with its mouth to the middle of the Well.
func bucket_pose() -> Transform3D:
	var at := Vector3(WELL.x + 13.5, 0, WELL.y - 9.0)
	at.y = world.terrain.height(at.x, at.z) + 1.75
	var out := Vector2(WELL.x - at.x, WELL.y - at.z)
	return Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.y)) * Basis(Vector3.BACK, 0.16), at)
