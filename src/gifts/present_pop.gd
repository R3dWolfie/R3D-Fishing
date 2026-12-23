class_name PresentPop
extends Node3D
## A present being opened, for everyone near: it wriggles, the lid pops off, confetti in the
## colours of the paper, and what was inside comes up and jumps to whoever opened it.

const SHAKE := 0.55
const RISE := 0.55
const SHOW := 0.45
const JUMP := 0.30
const GONE := 2.6
const BITS := 64

var it := {}                       # what Present.read says
var who: Player                    # whoever opens it
var other: Critter                 # or a neighbour or islander
var in_paws := false               # follows the paws, or stands where it stood
var ship: Ship                     # and if that's aboard, it goes where the ship goes
var spot := Transform3D.IDENTITY
var after := Callable()            # called once, when it reaches the paws
var _t := 0.0
var _body := MeshInstance3D.new()
var _lid := MeshInstance3D.new()
var _thing: Node3D
var _confetti := MultiMeshInstance3D.new()
var _popped := false
var _landed := false
var _flying: Array = []            # each bit: way, spin, size

static var _paint: StandardMaterial3D


func _ready() -> void:
	process_priority = 60                # after the bodies have moved, so the paws stay on the box
	var skin := Scenery.material()
	for part: MeshInstance3D in [_body, _lid]:
		part.material_override = skin
		add_child(part)
	_body.mesh = PresentLooks.body(it.paper, it.pattern)
	_lid.mesh = PresentLooks.lid(it.paper, it.pattern)
	if it.item:
		_thing = HandOver.pile(it.item, it.n, 0.30)
		_thing.visible = false
		add_child(_thing)
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _bit()
	many.instance_count = BITS
	var trim: Array = PresentLooks.TRIM[clampi(it.paper, 0, PresentLooks.TRIM.size() - 1)]
	var tones := [PresentLooks.paper(it.paper), trim[0], trim[1], PresentLooks.paper(it.paper).lightened(0.35), Color("fff3cf")]
	var r := RandomNumberGenerator.new()
	r.seed = hash(it.get("id", ""))
	for i in BITS:
		many.set_instance_color(i, tones[i % tones.size()])
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
		var a := r.randf() * TAU
		var out := r.randf_range(0.3, 1.25)
		var way := Vector3(cos(a) * out, r.randf_range(1.4, 3.5), sin(a) * out)
		if _critter() != null and in_paws:
			# Away from the belly it's held against, or half of it goes up inside a big head.
			way = Vector3(r.randf_range(-1.7, 1.7), r.randf_range(0.6, 3.0), r.randf_range(-1.9, -0.5))
		_flying.append([way, Vector3(r.randf() - 0.5, r.randf() - 0.5, r.randf() - 0.5).normalized(), r.randf_range(0.75, 1.25)])
	_confetti.multimesh = many
	_confetti.material_override = _paint
	_confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_confetti.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	_confetti.visible = false
	add_child(_confetti)
	_place()
	Sfx.play_at("tear", global_position + Vector3.UP * 0.3, -5.0, 1.0, 20.0)


## A little round scrap of paper.
static func _bit() -> ArrayMesh:
	var k := MeshKit.new()
	var ring: Array[Vector3] = []
	for i in 6:
		ring.append(Vector3(cos(TAU * i / 6.0) * 0.027, 0, sin(TAU * i / 6.0) * 0.018))
	for i in 6:
		k.tri(Vector3.ZERO, ring[i], ring[(i + 1) % 6], Color.WHITE)
	return k.commit()


func _place() -> void:
	if ship != null:
		if is_instance_valid(ship) and ship.is_inside_tree():
			global_transform = ship.drawn() * spot
		return
	if not in_paws:
		return
	if who != null and is_instance_valid(who) and who.local:
		var view := Basis(Vector3.UP, who.yaw)
		global_transform = Transform3D(view, who.camera.global_position + who.camera.global_basis * Vector3(0, -0.12, -0.86) - Vector3.UP * 0.30)
	elif _critter() != null:
		# In front of the belly, between both paws.
		var body := _critter()
		var facing := body.global_basis.orthonormalized()
		global_transform = Transform3D(facing, body.global_position + facing * Vector3(0, 0.44, -0.52))
		scale = Vector3.ONE * 0.82
		# A paw on each side, for as long as there is a box to hold.
		var on := smoothstep(0.0, 0.25, _t) * (1.0 - smoothstep(SHAKE + 1.55, SHAKE + 1.95, _t))
		for i in 2:
			ClosePose.arm_to(body, i, global_transform * Vector3((-1.0 if i == 0 else 1.0) * (PresentLooks.LID * 0.5 * PresentLooks.S + 0.035), 0.12, 0.03), on)


func _critter() -> Critter:
	if other != null and is_instance_valid(other):
		return other
	return who._critter if who != null and is_instance_valid(who) and who.is_inside_tree() and not who.local else null


func _hand() -> Vector3:
	if other != null and is_instance_valid(other):
		return other.hand.global_position
	return HandOver._paw(who) if who != null and is_instance_valid(who) and who.is_inside_tree() else Vector3.INF


func _process(delta: float) -> void:
	_t += delta
	_place()
	if _t < SHAKE:
		# It can hardly wait.
		var hard := smoothstep(0.0, SHAKE, _t)
		_body.rotation.z = sin(_t * 41.0) * 0.07 * hard
		_body.scale = Vector3(1.0 + 0.05 * hard, 1.0 - 0.10 * hard, 1.0 + 0.05 * hard)
		_lid.rotation.z = _body.rotation.z + sin(_t * 57.0) * 0.04 * hard
		_lid.position.y = 0.012 * absf(sin(_t * 33.0)) * hard
		return
	var t := _t - SHAKE
	if not _popped:
		_popped = true
		_confetti.visible = true
		Sfx.play_at("unwrap", global_position + Vector3.UP * 0.3, -3.0, 1.0, 22.0)
	var settle := exp(-6.0 * t)
	_body.rotation.z = 0.0
	_body.scale = Vector3(1.0 - 0.10 * settle * sin(t * 26.0), 1.0 + 0.16 * settle * sin(t * 26.0), 1.0 - 0.10 * settle * sin(t * 26.0))
	# The lid: up, over and down behind the box.
	var fall := minf(t, 0.80)
	_lid.position = Vector3(0.42 * fall, 1.95 * fall - 3.0 * fall * fall, 0.50 * fall)
	_lid.rotation = Vector3(-4.2 * fall, 0.8 * fall, -2.6 * fall)
	for i in BITS:
		var bit: Array = _flying[i]
		var way: Vector3 = bit[0]
		var slow := (1.0 - exp(-2.6 * t)) / 2.6
		var at := Vector3(0, 0.23, 0) + way * slow + Vector3(sin(t * 5.0 + i) * 0.05, -0.62 * t * t * 0.9, cos(t * 4.0 + i * 1.7) * 0.05)
		var big: float = bit[2] * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(1.25, 1.95, t))
		_confetti.multimesh.set_instance_transform(i, Transform3D(Basis(bit[1], t * 9.0 + i).scaled(Vector3.ONE * maxf(big, 0.001)), at))
	if _thing != null:
		_lift(t)
	elif not _landed and t > RISE + SHOW:
		_land()
	var away := smoothstep(1.55, 1.95, t)
	if away > 0.0:
		_body.scale = Vector3.ONE * maxf(0.001, 1.0 - away)
		_lid.scale = _body.scale
	if _t > GONE:
		queue_free()


func _lift(t: float) -> void:
	_thing.visible = t < RISE + SHOW + JUMP
	var up := smoothstep(0.0, RISE, t)
	_thing.position = Vector3(0, 0.18 + 0.34 * up + 0.03 * sin(t * 7.0) * up, 0)
	_thing.rotation.y = t * 3.4
	_thing.scale = Vector3.ONE * (0.25 + 0.75 * smoothstep(0.0, 0.32, t)) * (1.0 + 0.12 * sin(minf(1.0, t / 0.4) * PI))
	if t > RISE + SHOW:
		var over := clampf((t - RISE - SHOW) / JUMP, 0.0, 1.0)
		var to := _hand()
		if to != Vector3.INF:
			_thing.global_position = _thing.global_position.lerp(to, smoothstep(0.0, 1.0, over)) + Vector3.UP * sin(over * PI) * 0.12
		_thing.scale = Vector3.ONE * (1.0 - 0.4 * over)
		if over >= 1.0 and not _landed:
			_land()


func _land() -> void:
	_landed = true
	if after.is_valid():
		after.call()
