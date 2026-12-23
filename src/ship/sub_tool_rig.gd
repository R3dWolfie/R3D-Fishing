class_name SubToolRig
extends Node3D
## The Walnut's arm, drill and fish bowl on one ship: what they hold and how they
## move. The host decides; everyone draws it from the ship's card and short news.

const ARM_ROOT := Vector3(0, -0.47, -0.8)
const DRILL_ROOT := Vector3(0.69, 0.065, -0.92)
const BOWL_ROOT := Vector3(-0.76, 0.06, -0.92)
const REST_ARM := Vector3(0, -0.3, -0.55)       # from the shoulder, folded under the bow
const SMALL_ROOTS := {"arm": Vector3(0, -0.50, -0.56), "drill": Vector3(0.74, 0.12, -0.50), "bowl": Vector3(-0.80, 0.16, -0.54)}   # on the Hazelnut
const NET_UP := 0.80                              # the net stands in its clip on the bowl, over the lid
const FAR := 60.0                               # draw the motion closer than this

var ship: Ship
var held := {}                  # host's word: what the claw carries
var fish: Array = []            # host's word: [{species, weight}] in the bowl
var aim := SubTools.AXIS        # where whoever works the tools looks, in ship space
var aim_tool := ""
var aim_left := 0.0             # the aim light fades when nobody aims
var reach_at := Vector3.INF     # a world point the arm or scoop goes to
var reach_left := 0.0
var drill_left := 0.0
var scoop_left := 0.0
var bead: MeshInstance3D        # the pilot's own aiming spot
var _brackets := {}
var _arm: Node3D
var _elbow: Node3D
var _wrist: Node3D
var _fingers: Array[Node3D] = []
var _grip: Node3D               # what the claw holds sits here
var _grip_shows := ""
var _drill: Node3D
var _bit: Node3D
var _sparks: MeshInstance3D
var _puffs: GPUParticles3D
var _bubbles: GPUParticles3D
var _bowl: Node3D
var _hatch: Node3D
var _scoop: Node3D
var _handle: Node3D
var _net: Node3D
var _swimmers: Array[MeshInstance3D] = []
var _light: SpotLight3D
var _open := 0.0                # claw fingers, 0 shut to 1 wide
var _hand := Vector3.ZERO       # where the claw is now, in ship space
var _spin := 0.0
var _scoop_out := 0.0
var _sound_left := 0.0

static var _fish_skin: ShaderMaterial


func _init(on: Ship) -> void:
	ship = on
	name = "Tools"


func _ready() -> void:
	_hand = root_of("arm", ship.kind) + REST_ARM
	_light = SpotLight3D.new()
	_light.light_color = Color("ffe2b0")
	_light.light_energy = 2.2
	_light.spot_angle = 13.0
	_light.spot_attenuation = 0.6
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	refresh()


## The pilot's own spot where the tool would reach. Made the first time it's needed.
func show_bead(at: Vector3) -> void:
	if bead == null:
		bead = SubToolModels.part(self, "bead", func(k: MeshKit) -> void:
			k.blob(Vector3.ZERO, Vector3.ONE * 0.07, MeshKit.glow(Color("ffe6a8"), 0.8), 3, 8))
		bead.top_level = true
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bead.global_position = at
	bead.visible = true


func hide_bead() -> void:
	if bead != null:
		bead.visible = false


## The part that holds a tool to the hull. It stays put while the tool turns.
func _bracket(id: String) -> MeshInstance3D:
	return SubFittingModels.part(self, "bracket:%s:%s" % [ship.kind, id], SubFittingModels.bracket.bind(ship.kind, id))


func _build_arm() -> void:
	_arm = Node3D.new()
	_arm.position = root_of("arm", ship.kind)
	add_child(_arm)
	SubToolModels.part(_arm, "shoulder", SubToolModels.shoulder).position = Vector3.ZERO
	var upper := Node3D.new()
	_arm.add_child(upper)
	SubToolModels.part(upper, "upper", SubToolModels.upper)
	_elbow = Node3D.new()
	_elbow.position = Vector3(0, 0, -SubToolModels.UPPER)
	upper.add_child(_elbow)
	SubToolModels.part(_elbow, "lower", SubToolModels.lower)
	_wrist = Node3D.new()
	_wrist.position = Vector3(0, 0, -SubToolModels.LOWER - 0.03)
	_elbow.add_child(_wrist)
	SubToolModels.part(_wrist, "palm", SubToolModels.palm)
	for i in 3:
		var knuckle := Node3D.new()
		var round_about := Node3D.new()
		round_about.rotation.z = TAU * i / 3.0
		_wrist.add_child(round_about)
		knuckle.position = Vector3(0, 0.07, -0.1)
		round_about.add_child(knuckle)
		SubToolModels.part(knuckle, "finger", SubToolModels.finger)
		_fingers.append(knuckle)
	_grip = Node3D.new()
	_grip.position = Vector3(0, 0, -0.24)
	_wrist.add_child(_grip)
	# The shoulder's own child points the whole arm; the first child after it bends.
	_arm.set_meta("upper", upper)


func _build_drill() -> void:
	_brackets["drill"] = _bracket("drill")
	_drill = Node3D.new()
	_drill.position = root_of("drill", ship.kind)
	add_child(_drill)
	SubToolModels.part(_drill, "drill_body", SubToolModels.drill_body)
	SubToolModels.part(_drill, "drill_dome", SubToolModels.drill_dome, SubToolModels.glass()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks = SubToolModels.part(_drill, "sparks", SubToolModels.sparks)
	_sparks.visible = false
	_bit = Node3D.new()
	_bit.position = Vector3(0, 0, -0.17)
	_drill.add_child(_bit)
	SubToolModels.part(_bit, "bit", SubToolModels.bit)
	_puffs = _particles(Color(0.86, 0.78, 0.6, 0.55), 0.09, 22, -0.4)
	_bubbles = _particles(Color(0.7, 0.95, 1.0, 0.6), 0.03, 16, 1.2)


func _particles(color: Color, size: float, amount: int, rise: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.1
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3.UP
	flow.spread = 70.0
	flow.gravity = Vector3.UP * rise
	flow.initial_velocity_min = 0.2
	flow.initial_velocity_max = 0.7
	flow.damping_min = 0.6
	flow.damping_max = 1.0
	flow.scale_min = 0.6
	flow.scale_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(0.4, 1.0))
	grow.add_point(Vector2(1, 0.0))
	var curve := CurveTexture.new()
	curve.curve = grow
	flow.scale_curve = curve
	p.process_material = flow
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 6
	ball.rings = 3
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.roughness = 0.6
	ball.material = skin
	p.draw_pass_1 = ball
	p.top_level = true
	add_child(p)
	return p


func _build_bowl() -> void:
	_brackets["bowl"] = _bracket("bowl")
	_bowl = Node3D.new()
	_bowl.position = root_of("bowl", ship.kind)
	add_child(_bowl)
	SubToolModels.part(_bowl, "bowl_frame", SubToolModels.bowl_frame)
	var water := SubToolModels.part(_bowl, "bowl_water", SubToolModels.bowl_water, SubToolModels.water())
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := SubToolModels.part(_bowl, "bowl_glass", SubToolModels.bowl_glass, SubToolModels.glass())
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hatch = Node3D.new()
	_hatch.position = Vector3(0.1, 0.19, 0)
	_bowl.add_child(_hatch)
	SubToolModels.part(_hatch, "hatch", SubToolModels.hatch)
	_scoop = Node3D.new()
	_scoop.position = Vector3(0.05, 0.1, -0.16)
	_bowl.add_child(_scoop)
	_handle = Node3D.new()
	_scoop.add_child(_handle)
	SubToolModels.part(_handle, "pole", func(k: MeshKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, 0, -1), 0.016, 0.016, 6, SubToolModels.BRASS))
	_net = Node3D.new()
	_scoop.add_child(_net)
	SubToolModels.part(_net, "scoop", SubToolModels.scoop).position = Vector3(0, 0, 0.46)
	if _fish_skin == null:
		_fish_skin = ShaderMaterial.new()
		_fish_skin.shader = preload("res://shaders/fish.gdshader")
	for i in SubTools.BOWL_ROOM:
		var swimmer := MeshInstance3D.new()
		swimmer.material_override = _fish_skin
		swimmer.visible = false
		swimmer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bowl.add_child(swimmer)
		_swimmers.append(swimmer)


## Which tools are fitted, what the claw holds and who swims in the bowl.
func refresh() -> void:
	if not is_inside_tree():
		return
	# Parts are only made once they're fitted: a plain Walnut stays as light as before.
	if ship.arm and _arm == null:
		_build_arm()
	if ship.drill and _drill == null:
		_build_drill()
	if ship.bowl and _bowl == null:
		_build_bowl()
	var building := ship.berth == Ship.Berth.BUILDING
	for part: Array in [[_arm, ship.arm], [_drill, ship.drill], [_bowl, ship.bowl]]:
		if part[0] != null:
			part[0].visible = part[1] and not building
	for id: String in _brackets:
		_brackets[id].visible = ship.has_fit(id) and not building
	if _bowl == null:
		_dress_held()
		return
	for i in _swimmers.size():
		var swimmer := _swimmers[i]
		swimmer.visible = i < fish.size() and _bowl.visible
		if swimmer.visible:
			var species := int(fish[i].species)
			swimmer.mesh = FishMesh.get_mesh(species)
			swimmer.scale = Vector3.ONE * 0.11 * clampf(FishDB.scale_of(species, float(fish[i].weight)), 0.7, 1.2)
			FishMesh.animate(swimmer, species)
	_dress_held()


func _dress_held() -> void:
	if _arm == null:
		return
	var what := str(held.get("what", ""))
	if what != _grip_shows:
		_grip_shows = what
		for child in _grip.get_children():
			child.queue_free()
		if not what.is_empty():
			_dress_grip(what)


func _dress_grip(what: String) -> void:
	var node: Node3D
	match what:
		"chest":
			node = Node3D.new()
			_grip.add_child(node)
			FindLooks.mesh(FindLooks.cached("subtool_chest", FindLooks.chest_base), node)
			FindLooks.mesh(FindLooks.cached("subtool_lid", FindLooks.chest_lid), node, Vector3(0, 0.42, 0)).rotation.x = -0.5
			node.scale = Vector3.ONE * 0.34
			node.position = Vector3(0, -0.16, -0.06)
		"bottle", "beach_bottle":
			node = FindLooks.bottle(_grip)
			node.scale = Vector3.ONE * 0.7
			node.rotation.x = PI / 2
		"pot":
			node = FindLooks.mesh(FindLooks.cached("subtool_pot", FindLooks.wicker), _grip)
			node.scale = Vector3.ONE * 0.4
			node.position = Vector3(0, -0.14, -0.05)
		"wash":
			node = FindLooks.mesh(FindLooks.cached("subtool_wash", FindLooks.driftwood), _grip)
			node.scale = Vector3.ONE * 0.6
		_:
			if not Harvest.KINDS.has(what):
				return
			node = MeshInstance3D.new()
			(node as MeshInstance3D).mesh = Harvest.tree_mesh(what)
			(node as MeshInstance3D).material_override = Scenery.material()
			_grip.add_child(node)
			node.scale = Vector3.ONE * (0.55 if what == "pebble" else 0.3)
			node.position = Vector3(0, -0.1, -0.05)


## Where a tool starts, in the ship's space.
static func root_of(tool: String, kind := Ship.WALNUT) -> Vector3:
	if kind == Ship.HAZELNUT:
		return SMALL_ROOTS.get(tool, SMALL_ROOTS.arm)
	match tool:
		"drill":
			return DRILL_ROOT
		"bowl":
			return BOWL_ROOT
	return ARM_ROOT


## News from the host: a tool went to work at a point.
func worked(tool: String, at: Vector3) -> void:
	match tool:
		"arm":
			reach_at = at
			reach_left = SubTools.GRAB_TIME
			Sfx.play_at("creak", at, -14.0, randf_range(1.2, 1.4), 16.0)
		"drill":
			reach_at = at
			drill_left = 0.42
		"bowl":
			reach_at = at
			scoop_left = SubTools.SCOOP_TIME + 0.4
			Sfx.play_at("splash", at, -16.0, 1.4, 14.0)


func _process(delta: float) -> void:
	if not (ship.arm or ship.drill or ship.bowl) or ship.berth == Ship.Berth.BUILDING:
		_rest()
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_squared_to(global_position) > FAR * FAR:
		_rest()
		return
	reach_left = maxf(0.0, reach_left - delta)
	drill_left = maxf(0.0, drill_left - delta)
	scoop_left = maxf(0.0, scoop_left - delta)
	aim_left = maxf(0.0, aim_left - delta)
	_sound_left -= delta
	var aiming := aim_left > 0.0
	if not aiming:
		hide_bead()
	if ship.arm and _arm != null:
		_move_arm(delta, aiming and aim_tool == "arm")
	if ship.drill and _drill != null:
		_move_drill(delta, aiming and aim_tool == "drill")
	if ship.bowl and _bowl != null:
		_move_bowl(delta)
	_light.visible = aiming and aim_tool in ["arm", "drill", "bowl"]
	if _light.visible:
		var from := root_of(aim_tool, ship.kind)
		_light.position = from
		_light.basis = Basis.looking_at(aim, Vector3.UP if absf(aim.y) < 0.97 else Vector3.BACK)
		_light.spot_range = SubTools.reach_of(aim_tool) + 0.8


func _rest() -> void:
	_light.visible = false
	hide_bead()
	if _puffs != null:
		_puffs.emitting = false
		_bubbles.emitting = false


func _local(world_point: Vector3) -> Vector3:
	return global_transform.affine_inverse() * world_point


func _move_arm(delta: float, aiming: bool) -> void:
	var root := root_of("arm", ship.kind)
	var want := root + REST_ARM + Vector3(sin(Ocean.clock * 0.7 + ship.id) * 0.03, sin(Ocean.clock * 1.1) * 0.02, 0)
	var grabbing := reach_left > 0.0 and reach_at.is_finite()
	if grabbing:
		# Out slowly, hold a moment, back slowly.
		var t := 1.0 - reach_left / SubTools.GRAB_TIME
		var out := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.62, 1.0, t))
		var there := _local(reach_at)
		want = want.lerp(there, out)
		_open = move_toward(_open, 1.0 if t < 0.4 else 0.0, delta * 2.4)
	elif aiming:
		want = root + aim * (SubTools.ARM_REACH * 0.45)
		_open = move_toward(_open, 0.0 if not held.is_empty() else 0.55, delta * 2.0)
	else:
		_open = move_toward(_open, 0.0 if not held.is_empty() else 0.15 + 0.08 * sin(Ocean.clock * 0.9), delta * 1.5)
	_hand = _hand.lerp(want, 1.0 - exp(-3.2 * delta))
	_bend(_hand - root)
	for finger: Node3D in _fingers:
		finger.rotation.x = lerpf(-0.55, 0.45, _open)


## Two bones reaching for a point: the elbow hangs below, like a crab's.
func _bend(to: Vector3) -> void:
	var a := SubToolModels.UPPER
	var b := SubToolModels.LOWER + 0.27
	var d := clampf(to.length(), 0.25, a + b - 0.02)
	var up := Vector3.UP if absf(to.normalized().y) < 0.95 else Vector3.BACK
	var look := Basis.looking_at(to.normalized() if to.length() > 0.01 else Vector3.FORWARD, up)
	var at_shoulder := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var at_elbow := acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
	var upper: Node3D = _arm.get_meta("upper")
	upper.basis = look * Basis(Vector3.RIGHT, -at_shoulder)
	_elbow.rotation = Vector3(PI - at_elbow, 0, 0)
	_wrist.rotation = Vector3(-(PI - at_elbow) * 0.35 + at_shoulder * 0.3, 0, 0)


func _move_drill(delta: float, aiming: bool) -> void:
	var toward := aim if aiming or drill_left > 0.0 else SubTools.AXIS.lerp(Vector3.DOWN, 0.35).normalized()
	if drill_left > 0.0 and reach_at.is_finite():
		toward = (_local(reach_at) - _drill.position).normalized()
	var wanted := Basis.looking_at(toward, Vector3.UP if absf(toward.y) < 0.97 else Vector3.BACK)
	_drill.basis = _drill.basis.slerp(wanted, 1.0 - exp(-3.5 * delta)).orthonormalized()
	var working := drill_left > 0.0
	_spin += delta * (26.0 if working else 0.6)
	_bit.rotation.z = _spin
	_bit.position.z = -0.17 - (0.06 * absf(sin(_spin * 0.4)) if working else 0.0)
	_sparks.visible = working and fmod(_spin, 0.9) < 0.6
	var tip := _bit.global_transform * Vector3(0, 0, -SubToolModels.BIT)
	var wet := ship.yard.world.base.is_wet(tip)
	_puffs.global_position = tip
	_bubbles.global_position = tip
	_puffs.emitting = working and wet
	_bubbles.emitting = working and wet
	if working and _sound_left <= 0.0:
		_sound_left = 0.5
		Sfx.play_at("router", tip, -15.0, randf_range(1.15, 1.3), 14.0)


func _move_bowl(delta: float) -> void:
	var scooping := scoop_left > 0.0 and reach_at.is_finite()
	var t := 1.0 - scoop_left / (SubTools.SCOOP_TIME + 0.4) if scooping else 1.0
	var out := smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(0.7, 1.0, t)) if scooping else 0.0
	_scoop_out = lerpf(_scoop_out, out, 1.0 - exp(-6.0 * delta))
	var rest := Vector3(0.1, 0.85, 0.5).normalized()
	var toward := rest
	var length := NET_UP
	if scooping:
		var there := _local(reach_at) - _bowl.position - _scoop.position
		toward = rest.slerp(there.normalized(), _scoop_out).normalized()
		length = lerpf(NET_UP, clampf(there.length(), 0.46, SubTools.BOWL_REACH), _scoop_out)
	_scoop.basis = Basis.looking_at(toward, Vector3.UP if absf(toward.y) < 0.97 else Vector3.BACK)
	_handle.scale = Vector3(1, 1, maxf(0.05, length - 0.46))
	_net.position = Vector3(0, 0, -(length - 0.46))
	_hatch.rotation.z = lerpf(0.0, 1.2, _scoop_out)
	for i in _swimmers.size():
		var swimmer := _swimmers[i]
		if not swimmer.visible:
			continue
		var a := Ocean.clock * (0.9 + 0.17 * i) + i * TAU / 3.0
		var at := Vector3(cos(a) * 0.085, -0.04 + 0.03 * sin(Ocean.clock * 1.3 + i), sin(a) * 0.085)
		swimmer.position = at
		swimmer.basis = Basis(Vector3.UP, PI - a).scaled(swimmer.scale)
		swimmer.set_instance_shader_parameter("swim_phase", Ocean.clock * 3.0 + i)
