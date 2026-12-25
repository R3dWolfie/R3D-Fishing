class_name LegendShow
extends Node3D
## An old one has been landed. It stands in the water in front of whoever did it, as big as it is,
## looks at everybody, has its picture taken, and goes home. The same for all who are there.

const LONG := 7.0
const UP := 0.7
const DOWN := 6.1
const HAT := 4.0                 # when the thief gives yours back

var id := ""
var who: Player
var weight := 0.0
var from := Vector3.ZERO
var hat: Array = []              # [what, dye], from the thief
var snaps := false               # we're in the picture
var _fish := MeshInstance3D.new()
var _bits := TrickLooks.Bits.new()
var _hat: MeshInstance3D
var _wet: LegendLooks.Wet
var _t := 0.0
var _size := 1.0
var _stand := Vector3.ZERO
var _face := 0.0
var _beat := 0.0
var _done := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_bits)
	var kind := Legends.species(id)
	_size = float(FishDB.get_species(kind).length) * FishDB.scale_of(kind, weight)
	_fish.mesh = FishMesh.get_mesh(kind)
	_fish.material_override = FishLook.wild(false)
	_fish.top_level = true
	_fish.extra_cull_margin = 3.0
	_fish.visible = id != "nobody"
	add_child(_fish)
	FishMesh.animate(_fish, kind)
	if id == "mayor":
		_fish.set_instance_shader_parameter("puff", Vector4(0.20, 0.345, 0.45, 0.50))
	var out := from - who.global_position
	out = Vector3(out.x, 0, out.z).normalized() if Vector2(out.x, out.z).length() > 0.3 else Basis(Vector3.UP, who.yaw) * Vector3.FORWARD
	# Far enough off to see all of it over the edge of a pier.
	_stand = who.global_position + out * (3.9 + _size * 0.45)
	_face = atan2(out.x, out.z)


func _once(what: String, at: float) -> bool:
	if _t < at or _done.has(what):
		return false
	_done[what] = true
	return true


func _splash(many: int, hard: float) -> void:
	var at := Vector3(_stand.x, Ocean.height(_stand.x, _stand.z), _stand.z)
	Sfx.play_at("splash", at, 2.0, clampf(1.25 - _size * 0.16, 0.55, 1.1))
	SeaRipples.touch(at, 0.5 + _size * 0.4, -20.0 - _size * 12.0, 16.0)
	for i in many:
		var a := i * 2.4
		_bits.add(at, Vector3(cos(a), 0, sin(a)) * hard * (0.3 + 0.05 * (i % 5)) + Vector3.UP * hard * (0.6 + 0.12 * (i % 4)), 0.16 + 0.04 * (i % 4), 1.2, Color("e4fbf6"), 9.0)


func _process(delta: float) -> void:
	_t += delta
	_beat += delta
	_bits.step(delta)
	if _t > LONG or not is_instance_valid(who):
		queue_free()
		return
	if _once("in", 0.0):
		_splash(18, 4.6)
		Sfx.play("jingle", -3.0, 0.8)
	if _once("snap", Legends.SNAP):
		if DisplayServer.get_name() != "headless":
			Sfx.play_at("shutter", who.global_position + Vector3.UP, 2.0, 1.0, 30.0)
			_flash()
	if _once("out", DOWN + 0.35):
		_splash(22, 5.2)
	var level := Ocean.height(_stand.x, _stand.z)
	var up := smoothstep(0.0, UP, _t) * (1.0 - smoothstep(DOWN, DOWN + 0.7, _t))
	# It stands on its tail and has a look at everybody in turn.
	var look := 0.42 * sin(_t * 1.15) * smoothstep(0.8, 1.4, _t) * (1.0 - smoothstep(Legends.SNAP - 0.5, Legends.SNAP - 0.1, _t) * (1.0 - smoothstep(Legends.SNAP + 0.5, Legends.SNAP + 1.0, _t)))
	var nod := 0.32 * sin(PI * clampf((_t - 5.2) / 0.8, 0.0, 1.0))
	var tall := 0.62 if id in ["mother", "thief", "nobody"] else (0.40 if id != "sunday" else 0.18)
	var high := maxf(_size * tall * 0.62, minf(who.global_position.y - level, 2.2) * (0.55 if id != "sunday" else 0.0))
	var at := Vector3(_stand.x, level + lerpf(-_size * 0.75, high + 0.05 * sin(_t * 2.2), up), _stand.z)
	var turn := Basis(Vector3.UP, _face + look)
	var lean := Basis(Vector3.RIGHT, tall * 1.25 - nod)
	_fish.global_transform = Transform3D(turn * lean * Basis(Vector3.BACK, 0.05 * sin(_t * 1.7)) * Basis.from_scale(Vector3.ONE * _size), at)
	_fish.set_instance_shader_parameter("swim_phase", _t * 7.0)
	if _beat > 0.10 and up > 0.5:
		_beat = 0.0
		var side := _fish.global_basis.x.normalized() * randf_range(-0.25, 0.25) * _size
		_bits.add(at + side - Vector3.UP * _size * 0.10, Vector3.DOWN * 0.3, 0.10, 0.9, Color("dff4f4"), 9.0)
		if id == "kettle":
			_bits.add(at + turn * Vector3(randf_range(-0.05, 0.05), 0.45, 0.4) * _size, Vector3(randf_range(-0.35, 0.35), 1.5, randf_range(-0.35, 0.35)), randf_range(0.16, 0.30), 1.2, Color("ffffff"), -0.6)
	if id == "nobody":
		_show_nobody(at, up)
	if hat.size() == 2 and Wardrobe.CLOTHES.has(hat[0]):
		_give_back(at, turn)


## The hook hangs in the air where its mouth would be, and somebody has put the ribbon back on.
func _show_nobody(at: Vector3, up: float) -> void:
	if _hat == null:
		_hat = MeshInstance3D.new()
		_hat.mesh = Items.mesh_of("moon_moth")
		_hat.material_override = Scenery.material()
		_hat.top_level = true
		add_child(_hat)
	if _wet == null:
		_wet = LegendLooks.Wet.new()
		_wet.shape()
		add_child(_wet)
	_wet.runs(_fish.global_transform, up * (1.0 - smoothstep(1.4, 4.6, _t)))
	_hat.visible = up > 0.05
	_hat.global_transform = Transform3D(Basis(Vector3.UP, _t * 1.6).scaled(Vector3.ONE * 0.5), at + Vector3(0, 0.25 + 0.06 * sin(_t * 3.0), 0))


func _give_back(at: Vector3, turn: Basis) -> void:
	var s := (_t - HAT) / 0.8
	if s < 0.0 or s > 1.0:
		if _hat != null:
			_hat.visible = false
		return
	if _hat == null:
		_hat = MeshInstance3D.new()
		_hat.mesh = LegendLooks.hat_mesh(1)
		_hat.material_override = Scenery.material()
		_hat.top_level = true
		add_child(_hat)
		Sfx.play_at("trick_flap", at, 0.0, 1.5)
	_hat.visible = true
	var start := at + turn * Vector3(0, 0.7, 0) * _size
	var head := who.eye() + Vector3.UP * 0.35
	_hat.global_transform = Transform3D(Basis(Vector3.UP, s * 9.0).scaled(Vector3.ONE * 1.5), start.lerp(head, s) + Vector3.UP * 1.1 * 4.0 * s * (1.0 - s))


func _flash() -> void:
	if not Settings.now.flashes:
		return
	var light := OmniLight3D.new()
	light.light_color = Color("fff3d6")
	light.omni_range = 12.0
	light.light_energy = 6.0
	add_child(light)
	light.global_position = who.global_position.lerp(_stand, 0.4) + Vector3.UP * 2.2
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.4)
	fade.tween_callback(light.queue_free)
