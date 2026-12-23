class_name SubFittingRig
extends Node3D
## Draws the fittings of one ship and moves them: the leaf opens in the light, the twirl
## turns, the jar fills. The claw, drill and bowl have their own rig.

const FAR := 55.0

var ship: Ship
var model: Dictionary
var _parts := {}                       # fitting -> its node, or its nodes
var _first := true
var _open := 0.0
var _turn := 0.0
var _leaflets: Array[Node3D] = []
var _beads: Array[MeshInstance3D] = []
var _rotor: Node3D
var _sparks: MeshInstance3D
var _motes: MeshInstance3D
var _headlamps: Array[MeshInstance3D] = []
var _stream: GPUParticles3D
var _trail: GPUParticles3D
var _splash: GPUParticles3D
var _ring: MeshInstance3D
var _ring_left := 0.0
var _flow_left := 0.0
var sunny := false                     # what fills the jar right now, for the leaf and the gauge
var flow_word := ""
var flow := 0.0


func _init(on: Ship, dressed: Dictionary) -> void:
	ship = on
	model = dressed
	name = "Fittings"


## Which ones are there. New ones pop in with a click; before that nothing is built.
func refresh() -> void:
	if not is_inside_tree():
		return
	var building := ship.berth == Ship.Berth.BUILDING
	for id: String in SubFittings.ORDER:
		if id in SubTools.KINDS:
			continue
		var on := ship.has_fit(id) and not building
		if on and not _parts.has(id):
			_parts[id] = _build(id)
		if not _parts.has(id):
			continue
		var fresh: bool = on and not _first and not _parts[id].is_empty() and not _parts[id][-1].visible
		for node: Node3D in _parts[id]:
			node.visible = on
			if fresh and node == _parts[id][-1]:
				_pop(node)
		if fresh:
			Sfx.play_at("fit_click", ship.global_position, -7.0, randf_range(0.94, 1.06), 20.0)
	_first = false


func _pop(node: Node3D) -> void:
	var full := node.scale
	node.scale = full * 0.25
	create_tween().tween_property(node, "scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build(id: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var place := SubFittingModels.mount(ship.kind, id)
	var kind := ship.kind
	if id == "shell":
		out.append(SubFittingModels.part(self, "staves:" + kind, SubFittingModels.staves.bind(kind)))
		return out
	if id == "hearth":
		out.append(SubFittingModels.part(self, "stones:" + kind, SubFittingModels.stones.bind(kind), DeepLooks.material(DeepLooks.Mode.STILL)))
		return out
	if id == "moss":
		for i in model.fins.size():
			var side := -1.0 if i % 2 == 0 else 1.0
			var tuft := SubFittingModels.part(model.fins[i], "moss%s" % side, SubFittingModels.moss.bind(side))
			if ship.has_room():              # its leaves lie the other way, and are bigger
				tuft.transform = Transform3D(Basis(Vector3.UP, -PI / 2 * side) * Basis.from_scale(Vector3.ONE * 1.9), Vector3(0, 0.04, 0.05))
			out.append(tuft)
		return out
	if place.has("hold"):
		out.append(SubFittingModels.part(self, "bracket:%s:%s" % [kind, id], SubFittingModels.bracket.bind(kind, id)))
	var at := Node3D.new()
	at.position = place.at
	at.rotation.y = place.get("turn", 0.0)
	at.scale = Vector3.ONE * float(place.get("size", 1.0))
	add_child(at)
	out.append(at)
	match id:
		"jar":
			SubFittingModels.part(at, "jar", SubFittingModels.jar)
			_sparks = SubFittingModels.part(at, "jar_sparks", SubFittingModels.jar_sparks)
			_sparks.position.y = 0.058
			_motes = SubFittingModels.part(at, "jar_motes", SubFittingModels.jar_motes)
			_motes.position.y = 0.16
			_glass(SubFittingModels.part(at, "jar_glass", SubFittingModels.jar_glass, SubToolModels.glass()))
			# The leaf that feeds it stands where it gets the most sun.
			var by := SubFittingModels.mount(kind, "leaf")
			var leaf := Node3D.new()
			leaf.position = by.at
			leaf.rotation.y = by.get("turn", 0.0)
			leaf.scale = Vector3.ONE * float(by.get("size", 1.0))
			add_child(leaf)
			out.append(leaf)
			SubFittingModels.part(leaf, "stalk", SubFittingModels.stalk)
			SubFittingModels.part(leaf, "leaf_hub", SubFittingModels.leaf_hub)
			for i in SubFittingModels.LEAFLETS:
				var round_about := Node3D.new()
				round_about.position = SubFittingModels.LEAF_HUB
				round_about.rotation.y = TAU * i / SubFittingModels.LEAFLETS
				leaf.add_child(round_about)
				var hinge := Node3D.new()
				round_about.add_child(hinge)
				SubFittingModels.part(hinge, "leaflet", SubFittingModels.leaflet)
				var lit := SubFittingModels.part(hinge, "leaflet_lit", SubFittingModels.leaflet_lit)
				lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_leaflets.append(hinge)
				_beads.append(lit)
		"whirl":
			SubFittingModels.part(at, "whirl_mount", SubFittingModels.whirl_mount)
			_rotor = SubFittingModels.part(at, "whirl", SubFittingModels.whirl)
			_rotor.position.z = 0.05
		"bright":
			_headlamp(at)
			var other := Node3D.new()
			other.position = place.at * Vector3(-1, 1, 1)
			add_child(other)
			out.append(other)
			_headlamp(other)
		"roomy":
			SubFittingModels.part(at, "creel", SubFittingModels.creel)
		"echo":
			SubFittingModels.part(at, "conch", SubFittingModels.conch)
		"bubbles":
			SubFittingModels.part(at, "pot", SubFittingModels.pot)
			_stream = ship._spray(place.at + Vector3.UP * 0.2, true)
			_stream.amount = 26
			_stream.lifetime = 2.4
	return out


func _headlamp(at: Node3D) -> void:
	SubFittingModels.part(at, "headlamp", SubFittingModels.headlamp)
	var lit := SubFittingModels.part(at, "headlamp_lit", SubFittingModels.headlamp_lit)
	lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_headlamps.append(lit)


func _glass(node: MeshInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Where a fitting is, or would go, in the world. For bands it's the side towards `eye`.
func spot(id: String, eye: Vector3) -> Vector3:
	return ship.global_transform * local_spot(id, eye)


func local_spot(id: String, eye: Vector3) -> Vector3:
	if id in SubTools.KINDS:
		return SubToolRig.root_of(id, ship.kind)
	var place := SubFittingModels.mount(ship.kind, id)
	var seen := ship.global_transform.affine_inverse() * eye
	if place.has("belt"):
		var belt: Array = place.belt
		return SubFittingModels.hull(ship.kind, atan2(seen.z, seen.x), (belt[0] + belt[1]) * 0.5, 0.05)
	if id == "moss":
		var best: Vector3 = model.fins[0].position
		for fin: MeshInstance3D in model.fins:
			if fin.position.distance_squared_to(seen) < best.distance_squared_to(seen):
				best = fin.position
		return best
	var at: Vector3 = place.at
	if place.get("pair", false) and seen.x < 0.0:
		at.x = -at.x
	match id:
		"jar": at.y += 0.16
	return at


## A soft ring where the thing in our paws goes, or round the one we look at.
func point_at(id: String) -> void:
	if id.is_empty() or ship.yard.world.me == null:
		return
	if _ring == null:
		_ring = SubFittingModels.part(self, "ring", func(s: Soft) -> void:
			s.ring(Vector3.ZERO, Vector2(1, 1), 0.06, MeshKit.glow(Color("ffd98a"), 0.55), Basis(Vector3.RIGHT, PI / 2)))
		_glass(_ring)
	var eye := ship.yard.world.me.eye()
	_ring.position = local_spot(id, eye)
	var away := global_transform.affine_inverse() * eye - _ring.position
	_ring.basis = Basis.looking_at(away.normalized(), Vector3.UP) * Basis.from_scale(Vector3.ONE * (0.135 + 0.018 * sin(Time.get_ticks_msec() * 0.006)))
	_ring.position += away.normalized() * 0.16
	_ring.visible = true
	_ring_left = 0.12


## Back in the water after a hop.
func splash() -> void:
	if _splash == null:
		_splash = ship._spray(Vector3(0, 0.1, 0), false)
		_splash.one_shot = true
		_splash.explosiveness = 0.92
		_splash.amount = 46
		_splash.lifetime = 0.9
		var flow_out: ParticleProcessMaterial = _splash.process_material
		flow_out.direction = Vector3.UP
		flow_out.spread = 52.0
		flow_out.gravity = Vector3.DOWN * 7.0
		flow_out.initial_velocity_min = 1.8
		flow_out.initial_velocity_max = 4.2
		flow_out.scale_min = 1.0
		flow_out.scale_max = 2.6
		flow_out.emission_box_extents = Vector3(0.7, 0.1, 0.8)
	_splash.restart()


func _process(delta: float) -> void:
	if _ring != null and _ring.visible:
		_ring_left -= delta
		_ring.visible = _ring_left > 0.0
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(global_position) > FAR * FAR or ship.berth == Ship.Berth.BUILDING:
		if _stream != null:
			_stream.emitting = false
		if _trail != null:
			_trail.emitting = false
		return
	var going := minf(1.0, ship.motion.length() / 5.0)
	var wet := ship.global_position.y + 0.3 < ship.waterline(ship.global_position)
	_flow_left -= delta
	if _flow_left <= 0.0 and ship.has_fit("jar"):
		_flow_left = 0.5
		var now := ship.yard.fittings.inflow(ship)
		flow = now[0]
		flow_word = now[1]
		sunny = "sun" in flow_word
	# A fitting that only just arrived is built with the next refresh.
	if ship.has_fit("jar") and _sparks != null:
		var full := clampf(ship.jar, 0.0, 1.0)
		_sparks.visible = full > 0.01
		_sparks.scale.y = lerpf(_sparks.scale.y, 0.02 + 0.17 * full, 1.0 - exp(-4.0 * delta))
		_motes.visible = full > 0.04
		_motes.rotation.y = Ocean.clock * 0.9
		_motes.position.y = 0.075 + 0.085 * full + 0.012 * sin(Ocean.clock * 2.0)
	if ship.has_fit("jar"):
		var light := SubFittings.sun_at(ship.yard.world, ship.global_position + Vector3.UP) if ship.berth == Ship.Berth.FREE else 0.0
		_open = move_toward(_open, 1.0 if light > 0.03 else 0.0, delta * 0.55)
		var eased := smoothstep(0.0, 1.0, _open)
		for i in _leaflets.size():
			var sway := 0.05 * sin(Ocean.clock * 1.7 + i * 0.9) + 0.10 * going * sin(Ocean.clock * 6.0 + i)
			_leaflets[i].rotation.x = lerpf(1.36, 0.14 + sway - 0.10 * going, eased)
			_beads[i].visible = _open > 0.8 and light > 0.03
	if ship.has_fit("whirl") and _rotor != null:
		_turn += delta * (0.8 + 26.0 * going)
		_rotor.rotation.z = _turn
	for lit: MeshInstance3D in _headlamps:
		lit.visible = ship.lamp
	if _stream != null:
		_stream.emitting = ship.has_fit("bubbles") and ship.berth == Ship.Berth.FREE and wet
	# A ribbon of bubbles behind a quick little ship.
	if ship.spec.has("kick"):
		var quick := wet and ship.motion.length() > 4.5
		if quick and _trail == null:
			_trail = ship._spray(Vector3(0, 0.0, 1.0), true)
			_trail.amount = 30
			_trail.local_coords = false
			_trail.visibility_aabb = AABB(Vector3(-8, -6, -8), Vector3(16, 14, 16))
			(_trail.process_material as ParticleProcessMaterial).initial_velocity_max = 0.9
		if _trail != null:
			_trail.emitting = quick
