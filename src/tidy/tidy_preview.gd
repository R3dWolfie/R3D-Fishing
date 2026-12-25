class_name TidyPreview
extends Node3D
## With a basket line in your paws every end nearby wears a soft bubble, and after the first
## click the rope follows your look: gold where it will hang, rose where it can't. The same
## look as the spark cable's preview.

const NEAR := 24.0

var _rope := MeshInstance3D.new()
var _rings := MultiMeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _seen := -10000
var _marked := []
static var _bubble: ArrayMesh


func _ready() -> void:
	top_level = true
	var ghost := preload("res://shaders/cable_ghost.gdshader")
	_mat.shader = ghost
	_mat.set_shader_parameter("sag", 0.75)
	_mat.set_shader_parameter("strength", 0.8)
	_mat.render_priority = 2
	_rope.mesh = PowerLooks.cable_mesh()
	_rope.material_override = _mat
	_rope.extra_cull_margin = 2.0
	var ring := ShaderMaterial.new()
	ring.shader = ghost
	ring.set_shader_parameter("rings", 1.0)
	ring.set_shader_parameter("strength", 0.8)
	ring.render_priority = 2
	_rings.material_override = ring
	_rings.extra_cull_margin = NEAR
	for m: GeometryInstance3D in [_rope, _rings]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)


func _process(_delta: float) -> void:
	if visible and Engine.get_physics_frames() - _seen > 4:
		visible = false                  # nobody holds a line any more
		TidyHands._from = 0


func run(tidy: Tidy, from: int, aimed: int, eye: Vector3, look: Vector3) -> String:
	visible = true
	_seen = Engine.get_physics_frames()
	_mark(tidy, from, aimed, eye)
	var first: Base.Piece = tidy.ends.get(from)
	_rope.visible = first != null
	if first == null:
		return "LMB  Start at the %s" % TidyWords.store_name(tidy.ends[aimed]).to_lower() if aimed else ""
	var start := TidyData.pin(first)
	var end := eye + look * 5.0
	var tone := CablePreview.CREAM
	var said := ""
	if aimed:
		end = TidyData.pin(tidy.ends[aimed])
		var why := tidy.line_why(from, aimed)
		var metres := roundi(start.distance_to(end))
		if why.is_empty():
			tone = CablePreview.GOLD
			said = "LMB  Take the line down" if tidy.lines.has(Power.pair(from, aimed)) else "LMB  %s the %s, %d m" % ["Send everything on to" if Base.is_store(first.kind) and Base.is_store(tidy.ends[aimed].kind) else "Hang it on", TidyWords.store_name(tidy.ends[aimed]).to_lower(), metres]
		else:
			tone = CablePreview.ROSE
			said = "Too far, %d m of %d" % [metres, roundi(TidyData.SPAN)] if why == "Those ends are too far apart" else why
	elif start.distance_to(end) > TidyData.SPAN:
		tone = CablePreview.ROSE
		end = start + (end - start).normalized() * TidyData.SPAN
	_mat.set_shader_parameter("tone", tone)
	var way := end - start
	if way.length_squared() > 0.04:
		var right := way.normalized()
		var across := right.cross(Vector3.UP if absf(right.y) < 0.99 else Vector3.BACK).normalized()
		_rope.global_transform = Transform3D(Basis(way, across.cross(right) * 2.0, across * 2.0), start)
	return said


func _mark(tidy: Tidy, from: int, aimed: int, eye: Vector3) -> void:
	var now := [from, aimed, Vector3i(eye * 0.5), tidy.ends.size(), tidy.lines.size()]
	if now == _marked:
		return
	_marked = now
	var near: Array[Base.Piece] = []
	for p: Base.Piece in tidy.ends.values():
		if TidyData.pin(p).distance_squared_to(eye) < NEAR * NEAR:
			near.append(p)
	if _bubble == null:
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3.ONE * 0.19, Color.WHITE, 8, 14)
		_bubble = k.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _bubble
	mm.instance_count = near.size()
	var first: Base.Piece = tidy.ends.get(from)
	for i in near.size():
		var p := near[i]
		var tone := CablePreview.CREAM
		if first != null:
			tone = CablePreview.GOLD if p == first else (CablePreview.GOLD.lightened(0.2) if Tidy.span_ok(first, p) else CablePreview.FAR)
		var size := 1.5 if p.id == aimed else (1.2 if p == first else 0.9)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), TidyData.pin(p)))
		mm.set_instance_color(i, tone)
	_rings.multimesh = mm
