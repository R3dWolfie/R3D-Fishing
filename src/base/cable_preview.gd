class_name CablePreview
extends Node3D
## With a cable in hand, every cable end nearby wears a soft bubble. After the first
## click a cable follows your aim from that end: gold where it will hang, rose where
## it can't. Only the person holding the cable sees any of it.

const NEAR := 24.0
const LOOK_EVERY := 0.25
const GOLD := Color(1.0, 0.70, 0.22)
const ROSE := Color(0.96, 0.47, 0.45)
const CREAM := Color(1.0, 0.88, 0.60)
const FAR := Color(0.86, 0.78, 0.70, 0.35)

var _line := MeshInstance3D.new()
var _rings := MultiMeshInstance3D.new()
var _line_mat := ShaderMaterial.new()
var _look_left := 0.0
var _from := -1
static var _ring_mesh: ArrayMesh


func _ready() -> void:
	top_level = true
	visible = false
	var ghost := preload("res://shaders/cable_ghost.gdshader")
	_line_mat.shader = ghost
	_line_mat.set_shader_parameter("sag", 1.0)
	_line_mat.set_shader_parameter("strength", 0.78)
	_line_mat.render_priority = 2
	_line.mesh = PowerLooks.cable_mesh()
	_line.material_override = _line_mat
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.extra_cull_margin = 2.0
	add_child(_line)
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = ghost
	ring_mat.set_shader_parameter("rings", 1.0)
	ring_mat.set_shader_parameter("strength", 0.8)
	ring_mat.render_priority = 2
	_rings.material_override = ring_mat
	_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rings.extra_cull_margin = NEAR
	add_child(_rings)


func stop() -> void:
	visible = false
	_from = -1


## Called every physics tick while the cable is held. Returns the prompt when it
## points at an end it could go to, else "".
func run(base: Base, from: int, aimed: Base.Piece, aim_at: Vector3, eye: Vector3, delta: float) -> String:
	visible = true
	var power := base.power
	var first: Base.Piece = base.pieces.get(from) if from > 0 else null
	_look_left -= delta
	if _look_left <= 0.0 or from != _from:
		_look_left = LOOK_EVERY
		_from = from
		_mark(power, first, eye)
	if first == null or not Power.is_port(first):
		_line.visible = false
		return ""
	var start := Power.pin(first)
	var end := aim_at
	var said := ""
	var tone := CREAM
	if Power.is_port(aimed) and aimed.id != from:
		end = Power.pin(aimed)
		var why := power.cable_why(from, aimed.id)
		var metres := roundi(start.distance_to(end))
		if why.is_empty():
			tone = GOLD
			said = "LMB  Take cable down" if power.wires.has(Power.pair(from, aimed.id)) else "LMB  Hang cable, %d m" % metres
		else:
			tone = ROSE
			said = "Too far, %d m of %d" % [metres, roundi(Power.WIRE_REACH)] if why == "Those ends are too far apart" else why
	elif start.distance_to(end) > Power.WIRE_REACH:
		tone = ROSE
		end = start + (end - start).normalized() * Power.WIRE_REACH
	_line_mat.set_shader_parameter("tone", tone)
	_line.visible = start.distance_squared_to(end) > 0.04
	if _line.visible:
		var way := end - start
		var right := way.normalized()
		var across := right.cross(Vector3.UP if absf(right.y) < 0.99 else Vector3.BACK).normalized()
		# Twice as thick as the real cable, so it reads from across a deck.
		_line.global_transform = Transform3D(Basis(way, across.cross(right) * 2.2, across * 2.2), start)
	return said


## A bubble on every cable end nearby: gold in reach of the first end, faint past it.
func _mark(power: Power, first: Base.Piece, eye: Vector3) -> void:
	var ends: Array[Base.Piece] = []
	for p: Base.Piece in power.devices.values():
		if Power.is_port(p) and Power.pin(p).distance_squared_to(eye) < NEAR * NEAR:
			ends.append(p)
	if _ring_mesh == null:
		# A soap bubble round the pin, brightest at its rim, so it reads from any side.
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3.ONE * 0.19, Color.WHITE, 8, 14)
		_ring_mesh = k.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _ring_mesh
	mm.instance_count = ends.size()
	for i in ends.size():
		var p := ends[i]
		var tone := CREAM
		if first != null:
			if p == first:
				tone = GOLD
			elif Power.span_ok(first, p) and (power.wire_count(p.id) < Power.WIRES_PER_POST or power.wires.has(Power.pair(first.id, p.id))):
				tone = GOLD.lightened(0.2)
			else:
				tone = FAR
		var size := 1.2 if p == first else 1.0
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Power.pin(p)))
		mm.set_instance_color(i, tone)
	_rings.multimesh = mm
