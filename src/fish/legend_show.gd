class_name LegendShow
extends Node3D
## An old one has been landed. It shows itself in the water in front of whoever did it, each in its
## own way, has its picture taken, and goes home. The same for all who are there.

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
var _out := Vector3.FORWARD      # away from whoever landed it
var _small: Array[MeshInstance3D] = []
var _steam := TrickLooks.Bits.new(90)
var _lid := 0.0
var _nose: MeshInstance3D
var _face := 0.0
var _beat := 0.0
var _done := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_bits)
	add_child(_steam)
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
	_out = out
	# Far enough off to see all of it over the edge of a pier.
	var level := Ocean.height(who.global_position.x, who.global_position.z)
	_stand = who.global_position + out * maxf(3.9 + _size * 0.45, FishTrick.sea_from(who, out, level) + (_size * 0.30 if id == "mother" else _size * 0.45) + 0.5)
	if id == "mother":
		for i in 6:
			var one := MeshInstance3D.new()
			one.mesh = FishMesh.get_mesh(FishDB.ids().find("sprat"))
			one.material_override = FishLook.wild(false)
			one.top_level = true
			one.set_instance_shader_parameter("swim_amount", 0.2)
			add_child(one)
			_small.append(one)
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
	_steam.step(delta)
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
	_fish.set_instance_shader_parameter("swim_phase", _t * 7.0)
	match id:
		"mother": _swim_by(level, up, delta)
		"sunday": _sleep_by(level, up)
		_: _come_up(level, up, delta)
	var at := _fish.global_position
	if _beat > 0.10 and up > 0.5:
		_beat = 0.0
		var side := _fish.global_basis.x.normalized() * randf_range(-0.25, 0.25) * _size
		_bits.add(at + side - Vector3.UP * _size * 0.10, Vector3.DOWN * 0.3, 0.10, 0.9, Color("dff4f4"), 9.0)
	if id == "nobody":
		_show_nobody(at, up)
	if hat.size() == 2 and Wardrobe.CLOTHES.has(hat[0]):
		_give_back(at, Basis(Vector3.UP, _face))


## Those who have a face to show come up to their chests and look round.
func _come_up(level: float, up: float, delta: float) -> void:
	var tall := 0.62 if id in ["thief", "nobody"] else 0.40
	var look := 0.42 * sin(_t * 1.15) * smoothstep(0.8, 1.4, _t) * (1.0 - smoothstep(Legends.SNAP - 0.5, Legends.SNAP - 0.1, _t) * (1.0 - smoothstep(Legends.SNAP + 0.5, Legends.SNAP + 1.0, _t)))
	var nod := 0.32 * sin(PI * clampf((_t - 5.2) / 0.8, 0.0, 1.0))
	var high := _size * (0.25 if tall > 0.5 else 0.18)          # the tail stays in the water, or it hangs in the air
	var place := _stand
	var stretch := Vector3.ONE
	var roll := 0.05 * sin(_t * 1.7)
	match id:
		"thief":
			# Down, and up again somewhere else, as thieves do.
			var gone := smoothstep(3.0, 3.35, _t) * (1.0 - smoothstep(3.35, 3.7, _t))
			up *= 1.0 - gone
			place += _out.cross(Vector3.UP) * (1.1 if _t > 3.35 else -0.5)
			look += 0.5 * signf(sin(_t * 3.4)) * smoothstep(0.7, 0.9, _t) * (1.0 - smoothstep(1.9, 2.2, _t))
			roll += 0.10 * sin(_t * 5.0)
		"mayor":
			# Bows to the left and to the right, and breathes for three.
			var breath := sin(_t * 2.6)
			stretch = Vector3(1.0 + 0.045 * breath, 1.0 - 0.03 * breath, 1.0 + 0.045 * breath)
			high += 0.13 * absf(sin(_t * 2.6))
			nod += 0.24 * maxf(0.0, sin(_t * 1.9 - 0.6)) * smoothstep(3.4, 3.8, _t)
			roll += 0.14 * sin(_t * 1.3)
		"kettle":
			_puffs(delta)
			roll += 0.05 * sin(_t * 31.0) * maxf(0.0, sin(_t * 1.6))
			high += 0.05 * absf(sin(_t * 9.0))
	var at := Vector3(place.x, level + lerpf(-_size * 0.75, high + 0.05 * sin(_t * 2.2), up), place.z)
	var turn := Basis(Vector3.UP, _face + look)
	_fish.global_transform = Transform3D(turn * Basis(Vector3.RIGHT, tall * 1.25 - nod) * Basis(Vector3.BACK, roll) * Basis.from_scale(stretch * _size), at)


## She's too long to stand up. She goes past once, slowly, all of her, and looks at you as she does.
func _swim_by(level: float, up: float, _delta: float) -> void:
	var s := clampf(_t / LONG, 0.0, 1.0)
	s = clampf(s + 0.11 * sin(TAU * s), 0.0, 1.0)              # slowest where you can see her best
	var way := _out.cross(Vector3.UP)
	var at := _stand + way * lerpf(-4.4, 4.4, s) + _out * 1.4 * pow(2.0 * s - 1.0, 2.0)
	at.y = level + lerpf(-_size * 0.45, _size * 0.035 + 0.06 * sin(_t * 1.6), up)
	var ahead := (way + _out * 0.9 * (2.0 * s - 1.0) + Vector3.UP * 0.05 * cos(_t * 1.6)).normalized()
	# In the middle she rolls a little on her side, to see who that is.
	var peek := smoothstep(0.24, 0.40, s) * (1.0 - smoothstep(0.66, 0.84, s))
	_fish.global_transform = Transform3D(Basis.looking_at(ahead) * Basis(Vector3.BACK, 0.34 * peek + 0.05 * sin(_t * 1.1)) * Basis.from_scale(Vector3.ONE * _size), at)
	_fish.set_instance_shader_parameter("swim_phase", _t * 4.4)
	_fish.set_instance_shader_parameter("swim_amount", 0.11)
	if fposmod(_t, 0.22) < _delta:
		SeaRipples.touch(at - ahead * _size * 0.3, 0.9, 9.0, 12.0)
	for i in _small.size():
		# Hers hop along beside her.
		var one := _small[i]
		var beat := _t * 6.5 - i * 0.9
		var hop := maxf(0.0, sin(beat))
		var p := at + ahead * (_size * 0.62 - 0.62 * i) - _out * (0.95 + 0.35 * (i % 2))
		p.y = Ocean.height(p.x, p.z) - 0.10 + 0.55 * hop - (1.0 - up) * 0.8
		one.global_transform = Transform3D(Basis.looking_at((ahead + Vector3.UP * 0.8 * cos(beat) * signf(hop)).normalized()).scaled(Vector3.ONE * (0.42 + 0.04 * (i % 3))), p)
		one.set_instance_shader_parameter("swim_phase", _t * 24.0 + i)


## Nobody wakes it for this. It drifts past.
func _sleep_by(level: float, up: float) -> void:
	var way := _out.cross(Vector3.UP)
	var breath := sin(_t * 1.25)
	var at := _stand + way * lerpf(-0.8, 0.8, _t / LONG)
	at.y = level + lerpf(-_size * 0.5, _size * (0.07 + 0.012 * breath), up)
	var flat := way.rotated(Vector3.UP, 0.55 - 0.16 * _t + 0.10 * sin(_t * 1.1))
	_fish.global_transform = Transform3D(Basis.looking_at(flat) * Basis(Vector3.BACK, 0.48 + 0.13 * sin(_t * 0.9)) * Basis(Vector3.RIGHT, 0.12 * sin(_t * 0.8)) \
		* Basis.from_scale(Vector3(1.0 + 0.03 * breath, 1.0 + 0.05 * breath, 1.0) * _size), at)
	_fish.set_instance_shader_parameter("swim_amount", 0.02)
	if _nose == null:
		_nose = MeshInstance3D.new()
		_nose.mesh = TrickLooks.puff()
		_nose.material_override = TrickLooks.film()
		_nose.top_level = true
		add_child(_nose)
	LegendView.bubble(_nose, _fish.global_transform * Vector3(0.10, -0.03, -0.50), _size, 0.0 if up > 0.6 else 1.0)
	for n in 3:
		if _once("z%d" % n, 0.9 + 1.7 * n):
			LegendView._snore(self, _fish.global_transform * Vector3(0.0, 0.42, -0.40), -7.0)


## Single puffs like a train, a jet for the picture, and a lid that can't keep still.
func _puffs(delta: float) -> void:
	var hot := 0.35 + 0.65 * smoothstep(1.6, 2.3, _t) * (1.0 - smoothstep(3.6, 4.4, _t))
	_lid -= delta
	if _lid <= 0.0:
		_lid = lerpf(0.30, 0.03, smoothstep(0.4, 0.9, hot))
		_steam.add(_fish.global_transform * Vector3(0, 0.17, -0.47), Vector3.UP * lerpf(1.5, 4.4, hot) - _fish.global_basis.z.normalized() * 0.5 + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)),
			lerpf(0.40, 0.60, hot), 1.5, Color("ffffff").lerp(Color("dbe9f2"), randf()), -0.7, true)
	_fish.set_instance_shader_parameter("split", hot * (0.25 + 1.6 * absf(sin(_t * lerpf(12.0, 26.0, hot)))))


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
