class_name FishView
extends MeshInstance3D
## What you see of a fish. Follows `target`, which comes from the host.

static var _material: ShaderMaterial

var species := 0
var weight := 0.0
var target := Vector3.ZERO
var pinned := false          # hooked by us: follow exactly
var _phase := randf() * TAU
var _facing := Vector3.FORWARD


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
	set_instance_shader_parameter("swim_amount", 0.16 if kind == 3 else 0.1)
	Settings.draw_until(self, 75.0)
	if s.glow:
		var light := OmniLight3D.new()
		light.light_color = Color("7dffcf") if kind == 4 else Color("bfe6ff")
		light.omni_range = 5.0
		light.light_energy = 0.9
		light.position = Vector3(0, 0.4, -0.62) if kind == 4 else Vector3.ZERO
		light.distance_fade_enabled = true
		light.distance_fade_begin = 30.0
		light.distance_fade_length = 10.0
		add_child(light)


func _process(delta: float) -> void:
	var before := position
	position = target if pinned else position.lerp(target, 1.0 - exp(-9.0 * delta))
	var moved := (position - before) / maxf(delta, 0.0001)
	var speed := moved.length()
	_phase += delta * (4.0 + speed * 3.0)
	set_instance_shader_parameter("swim_phase", _phase)
	if speed > 0.15:
		_facing = _facing.slerp(moved / speed, 1.0 - exp(-6.0 * delta)).normalized()
		var flat := _facing
		flat.y = clampf(flat.y, -0.7, 0.7)
		if Vector2(flat.x, flat.z).length() > 0.05:
			basis = Basis.looking_at(flat).scaled(scale)
