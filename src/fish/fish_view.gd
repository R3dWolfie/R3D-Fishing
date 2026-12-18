class_name FishView
extends MeshInstance3D
## What you see of a fish. Follows `target`, which comes from the host.

static var _material: ShaderMaterial

var species := 0
var weight := 0.0
var target := Vector3.ZERO
var pinned := false          # hooked by us: follow exactly
var world: World
var split := 0.0             # how far it has come apart, or opened
var _act := ""
var _light: OmniLight3D
var _look_left := 0.0
var _want := 0.0
var _phase := randf() * TAU
var _facing := Vector3.FORWARD
var stride := 1              # far fish move every few frames; the shoal sets it
var _held := 0.0
var _count := 0


func setup(kind: int, kilos: float, at: Vector3) -> void:
	species = kind
	weight = kilos
	target = at
	position = at
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/fish.gdshader")
	mesh = FishMesh.get_mesh(kind)
	material_override = _material
	var s := FishDB.get_species(kind)
	scale = Vector3.ONE * float(s.length) * FishDB.scale_of(kind, kilos)
	FishMesh.animate(self, kind)
	Settings.draw_until(self, 75.0)
	_act = s.get("act", "")
	_look_left = randf() * 0.2
	if s.glow or _act:
		_light = OmniLight3D.new()
		_light.light_color = s.get("shine", Color("7dffcf") if kind == 4 else Color("bfe6ff"))
		_light.omni_range = 5.0
		_light.light_energy = 0.9 if s.glow else 0.25
		_light.position = Vector3(0, 0.4, -0.62) if kind == 4 else Vector3.ZERO
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 30.0
		_light.distance_fade_length = 10.0
		add_child(_light)


## Something is up: somebody close, a hook, or a lamp calling.
func _startled() -> bool:
	if world == null:
		return false
	for p: Player in world.players.values():
		if p.line == Player.Line.FIGHT and p.hook.distance_to(position) < 1.0 * maxf(1.0, scale.z):
			# On the hook it comes apart again and again.
			return fposmod(Clock.now, 6.5) < 2.8
		if p.swimming and p.global_position.distance_to(position) < 4.2 + scale.z:
			return true
	var since := world.sealife.since_call()
	return since < 6.0 and absf(world.sealife.call_at.distance_to(position) - since * 13.0) < 9.0


func _decide() -> void:
	match _act:
		"scare":
			_want = float(_startled())
		"night":
			_want = 1.0 if Clock.is_night() or position.y < -22.0 or _startled() else 0.0
		"always":
			_want = 1.0 if _startled() else 0.5 + 0.5 * sin(_phase * 0.12)


func _process(delta: float) -> void:
	if stride > 1:
		_held += delta
		_count += 1
		if _count < stride:
			return
		delta = _held
		_held = 0.0
		_count = 0
	var before := position
	position = target if pinned else position.lerp(target, 1.0 - exp(-9.0 * delta))
	var moved := (position - before) / maxf(delta, 0.0001)
	var speed := moved.length()
	_phase += delta * (4.0 + speed * 3.0)
	set_instance_shader_parameter("swim_phase", _phase)
	if _act:
		_look_left -= delta
		if _look_left <= 0.0:
			_look_left = 0.15
			_decide()
		# Apart in a blink, together again in its own time.
		var was := split
		split = move_toward(split, _want, delta * (3.4 if _want > split else 0.8))
		if split != was:
			var s := smoothstep(0.0, 1.0, split)
			set_instance_shader_parameter("split", s)
			if not FishDB.get_species(species).glow:
				_light.light_energy = 0.25 + 1.5 * s
	if speed > 0.15:
		_facing = _facing.slerp(moved / speed, 1.0 - exp(-6.0 * delta)).normalized()
		var flat := _facing
		flat.y = clampf(flat.y, -0.7, 0.7)
		if Vector2(flat.x, flat.z).length() > 0.05:
			basis = Basis.looking_at(flat).scaled(scale)
