class_name LegendBody
extends Node3D
## What goes with one of the old ones wherever it swims: the cloud of small ones round Mother
## Sprat, the snoring, the steam, and nothing at all round Nobody. Also how it says hello, and how
## a hat gets stolen.

const CLOUD := 38
const HELLO := 1.6
const STEAL := 1.7

var v: FishView
var id := ""
var _beat := 0.0
var _hello := 99.0
var _to: Player
var _steal := 99.0
var _from := Vector3.ZERO
var _over := Vector3.ZERO
var _cloud: MultiMeshInstance3D
var _bits := TrickLooks.Bits.new()


static func dress(view: FishView) -> void:
	var one := LegendBody.new()
	one.v = view
	one.id = Legends.id_of(view.species)
	view.old = one
	view.extra_cull_margin = 3.0
	view.get_parent().add_child(one)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_bits)
	if id == "mother" and DisplayServer.get_name() != "headless":
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = FishMesh.get_rough(FishDB.ids().find("sprat"))
		many.instance_count = CLOUD
		_cloud = MultiMeshInstance3D.new()
		_cloud.multimesh = many
		_cloud.material_override = FishLook.wild(false)
		_cloud.top_level = true
		_cloud.custom_aabb = AABB(Vector3.ONE * -7.0, Vector3.ONE * 14.0)
		_cloud.set_instance_shader_parameter("swim_amount", 0.14)
		add_child(_cloud)


## It has met them before.
func greet(who: Player) -> void:
	_to = who
	_hello = 0.0


func snatch(who: Player) -> void:
	_to = who
	_steal = 0.0
	_from = v.position
	var way := Vector3(who.global_position.x - _from.x, 0, who.global_position.z - _from.z)
	_over = _from + way * 1.9 if way.length() > 1.0 else _from + Vector3(0, 0, 4)


func _level() -> float:
	return Ocean.height(v.position.x, v.position.z)


func _again(every: float, delta: float) -> bool:
	_beat += delta
	if _beat < every:
		return false
	_beat = 0.0
	return true


func _process(delta: float) -> void:
	if not is_instance_valid(v) or v.is_queued_for_deletion():
		queue_free()
		return
	_bits.step(delta)
	if _cloud == null:
		return
	# Round and round her, each on its own small path.
	_cloud.global_position = v.position
	_cloud.set_instance_shader_parameter("swim_phase", Clock.now * 16.0)
	for i in CLOUD:
		var own := i * 0.6180339887
		var a := TAU * own + Clock.now * (0.55 + 0.25 * fposmod(own * 7.0, 1.0))
		var wide := 1.5 + 1.9 * fposmod(own * 3.7, 1.0)
		var at := Vector3(cos(a) * wide * 1.25, 0.9 * sin(own * 40.0 + Clock.now * 0.8), sin(a) * wide)
		at.y = minf(at.y, _level() - 0.25 - v.position.y)
		var way := Vector3(-sin(a) * 1.25, 0.12 * cos(own * 40.0 + Clock.now * 0.8), cos(a))
		_cloud.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(way).scaled(Vector3.ONE * (0.30 + 0.14 * fposmod(own * 11.0, 1.0))), at))


## Called at the end of the view's own frame, after any trick has had its say.
func pose(delta: float) -> void:
	_hello += delta
	_steal += delta
	var near := v.position.y > _level() - 3.0
	match id:
		"nobody":
			v.visible = false
			if v.trick == null and _again(0.55, delta):
				SeaRipples.touch(v.position, 0.5, -10.0, 8.0)
		"sunday":
			if v.trick == null:
				# On its back in the sun would be better, but the blanket slips.
				v.position.y = _level() - v._size.z * 0.055
				v.basis = Basis(Vector3.UP, atan2(-v._facing.x, -v._facing.z) + 0.12 * sin(Clock.now * 0.21)) * Basis(Vector3.BACK, 0.06 * sin(Clock.now * 0.7)) * Basis.from_scale(v._size * Vector3(1.0 + 0.02 * sin(Clock.now * 1.5), 1.0 + 0.05 * sin(Clock.now * 1.5), 1.0))
				if _again(2.1, delta):
					LegendView._snore(self, v.position + v.basis * Vector3(0.05, 0.3, -0.45), -9.0)
		"mayor":
			if v.trick == null:
				v.set_instance_shader_parameter("puff", Vector4(0.20, 0.345, 0.45, 0.44))
				if near and _again(0.9, delta):
					_bits.add(v.position + Vector3(randf_range(-0.6, 0.6), 0.4, randf_range(-0.6, 0.6)), Vector3.UP * 0.8, 0.12, 1.3, Color("dff6f2"), -0.8)
		"kettle":
			if v.trick == null and near and _again(0.16, delta):
				var at := Vector3(v.position.x + randf_range(-0.6, 0.6), _level(), v.position.z + randf_range(-0.6, 0.6))
				_bits.add(at, Vector3.UP * 0.9, 0.30, 1.5, Color("ffffff"), -0.5)
				SeaRipples.touch(at, 0.3, -7.0, 6.0)
				if randf() < 0.05:
					Sfx.play_at("old_whistle", v.position, -16.0, 0.7, 40.0)
	if _steal < STEAL:
		# Out, over, and the hat has changed heads.
		v.visible = true
		# It hangs in front of your face for a moment.
		var s := lerpf(_steal / STEAL, 0.5 + 4.0 * pow(_steal / STEAL - 0.5, 3.0), 0.55)
		var high := (_to.global_position.y if is_instance_valid(_to) else 1.0) + 2.15 - _from.y
		var at := _from.lerp(_over, s) + Vector3.UP * high * 4.0 * s * (1.0 - s)
		var ahead := (_over - _from) + Vector3.UP * high * 4.0 * (1.0 - 2.0 * s)
		if _steal - delta <= 0.0:
			Sfx.play_at("splash", _from, 0.0, 1.0)
		elif _steal > STEAL * 0.5 and _steal - delta <= STEAL * 0.5:
			Sfx.play_at("trick_flap", at, 2.0, 1.4)
			Sfx.play_at("trick_peek", at, -2.0, 1.3)
		elif s > 0.97:
			Sfx.play_at("splash", _over, -2.0, 1.0)
		v.position = at
		v.basis = Basis.looking_at(ahead.normalized()) * Basis(Vector3.BACK, 0.2 * sin(_steal * 9.0)) * Basis.from_scale(v._size)
	elif _hello < HELLO and is_instance_valid(_to):
		# Up out of the water for a look, and a nod.
		v.visible = id != "nobody"
		var s := _hello / HELLO
		var up := smoothstep(0.0, 0.2, s) * (1.0 - smoothstep(0.78, 1.0, s))
		if _hello - delta <= 0.0:
			Sfx.play_at("splash", v.position, -6.0, 1.1)
		var to := _to.eye() - v.position
		v.position.y = lerpf(v.position.y, _level() + v._size.z * 0.22, up)
		v.basis = Basis.looking_at(Vector3(to.x, to.length() * 0.35, to.z).normalized()) * Basis(Vector3.RIGHT, -0.30 * sin(TAU * clampf((s - 0.3) / 0.45, 0.0, 1.0)) * up) * Basis.from_scale(v._size)
