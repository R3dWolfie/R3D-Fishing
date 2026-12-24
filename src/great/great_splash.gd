class_name GreatSplash
extends Node3D
## Everything wet that flies, falls or hangs in the air on that night. All of it is worked out on the graphics card from the second of the leap and a
## few numbers; here is only where and when.

const PULL := 26.0

var coarse := false
var eye_wet := 0.0
var planks := GreatPlanks.new()
var _crowns: Array[ShaderMaterial] = []
var _shown: Array[MeshInstance3D] = []
var _skirts: Array[ShaderMaterial] = []
var _round: Array[MeshInstance3D] = []
var _drops := ShaderMaterial.new()
var _mist := ShaderMaterial.new()
var _strings := ShaderMaterial.new()
var _curtain: MeshInstance3D
var _many: Array[MultiMeshInstance3D] = []
var _runs := PackedFloat32Array()


func _ready() -> void:
	name = "Splash"
	var wall := _wall(120 if coarse else 360, 8 if coarse else 14)
	for i in 6:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/great_crown.gdshader")
		m.set_shader_parameter("pull", PULL)
		m.set_shader_parameter("steady", float(i > 3))
		var mi := _add(wall, m)
		if i < 4:
			_crowns.append(m)
			_shown.append(mi)
		else:
			_skirts.append(m)
			_round.append(mi)
	_drops.shader = preload("res://shaders/great_drops.gdshader")
	_mist.shader = preload("res://shaders/great_mist.gdshader")
	_scatter(_drops, 2600 if coarse else 9000, 1)
	_scatter(_mist, 40 if coarse else 120, 2)
	_strings.shader = preload("res://shaders/great_curtain.gdshader")
	_curtain = _add(_hangs(90 if coarse else 260, 8 if coarse else 14), _strings)
	_runs.resize(GreatBody.BONES)
	planks.coarse = coarse
	add_child(planks)
	hide()


func _add(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0)
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi


func _scatter(m: ShaderMaterial, many: int, kind: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + kind
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = many
	for i in many:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if kind == 2:
		m.render_priority = 2
	add_child(node)
	_many.append(node)


## Four sheets that hang along her. UV: along, and down; UV2: where on her they begin, and which of them.
static func _hangs(along: int, down: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for k in 4:
		var start := verts.size()
		for i in down:
			for j in along + 1:
				verts.append(Vector3.ZERO)
				norms.append(Vector3.UP)
				uv.append(Vector2(float(j) / along, float(i) / (down - 1)))
				uv2.append(Vector2([-1.45, -0.75, 0.75, 1.45][k], k))
		GreatMeshes._fields(index, start, down, along + 1)
	return GreatMeshes._mesh(verts, norms, uv, uv2, index)


## Three walls, one inside the other. UV: round, and up; UV2: which of them.
static func _wall(around: int, up: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for shell in (2 if up < 12 else 3):
		var start := verts.size()
		for i in up:
			for j in around + 1:
				verts.append(Vector3.ZERO)
				norms.append(Vector3.UP)
				uv.append(Vector2(float(j) / around, float(i) / (up - 1)))
				uv2.append(Vector2(shell, 0))
		GreatMeshes._fields(index, start, up, around + 1)
	return GreatMeshes._mesh(verts, norms, uv, uv2, index)


func show_state(t: float, m: GreatMotion, body: GreatBody, lit: float, _pulse := 0.0) -> void:
	show()
	var list := m.all_hits()
	var a: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	var b := a.duplicate()
	var air := a.duplicate()
	var used := [false, false, false, false]
	var any := false
	for i in list.size():
		var c: Dictionary = list[i]
		var since: float = t - float(c.when)
		if since <= 0.0 or since > 7.4 or float(c.power) <= 0.0:
			continue
		# A later one takes the place of the one four before it.
		var k := i % 4
		used[k] = true
		any = true
		var size: Vector2 = c.size
		var fingers := roundf(clampf(PI * (size.x + size.y) / (6.0 if float(c.sheet) > 0.5 else 8.5), 14.0, 96.0))
		a[k] = Vector4(c.at.x, c.at.y, c.turn, c.power)
		b[k] = Vector4(size.x, size.y, c.when, fingers)
		air[k] = Vector4(c.high, c.drag, c.sheet, 0)
		_shown[k].visible = since < 3.6
		if _shown[k].visible:
			var w := _crowns[k]
			w.set_shader_parameter("place", Vector4(c.at.x, c.at.y, c.turn, 1.0 - smoothstep(2.7, 3.6, since)))
			w.set_shader_parameter("size", size)
			w.set_shader_parameter("power", c.power)
			w.set_shader_parameter("since", since)
			w.set_shader_parameter("drag", c.drag)
			w.set_shader_parameter("sheet", c.sheet)
			w.set_shader_parameter("base", c.high)
			w.set_shader_parameter("fingers", fingers)
			w.set_shader_parameter("warm", lit)
	for k in 4:
		if not used[k]:
			_shown[k].visible = false
	var cuts := PackedVector4Array()
	for i in 2:
		var w := GreatSea.wells[i]
		var much := clampf(w.z / 3.0, 0.0, 1.2)
		cuts.append(Vector4(w.x, w.y, w.w, much))
		_round[i].visible = much > 0.03
		any = any or much > 0.03
		if _round[i].visible:
			_skirts[i].set_shader_parameter("place", Vector4(w.x, w.y, 0.2, clampf(much * 1.4, 0.0, 1.0)))
			_skirts[i].set_shader_parameter("size", Vector2(w.w * 1.04, w.w * 0.92))
			_skirts[i].set_shader_parameter("power", 13.0 + 13.0 * much)
			_skirts[i].set_shader_parameter("fingers", 22.0)
			_skirts[i].set_shader_parameter("since", fposmod(Ocean.clock, 600.0))
			_skirts[i].set_shader_parameter("warm", lit)
	var wet := _run_off(m, t, body)
	for mat: ShaderMaterial in [_drops, _mist]:
		mat.set_shader_parameter("now", t)
		mat.set_shader_parameter("crowns", PackedVector4Array(a))
		mat.set_shader_parameter("crowns_more", PackedVector4Array(b))
		mat.set_shader_parameter("crowns_air", PackedVector4Array(air))
		mat.set_shader_parameter("cuts", cuts)
	_mist.set_shader_parameter("warm", lit)
	_curtain.visible = wet
	for mat: ShaderMaterial in [_drops, _strings]:
		mat.set_shader_parameter("fast", m.fast(t))
		mat.set_shader_parameter("runs", _runs)
	_strings.set_shader_parameter("now", t)
	_strings.set_shader_parameter("come", m.come(t))
	_strings.set_shader_parameter("warm", lit)
	for mat: ShaderMaterial in [_drops, _strings]:
		mat.set_shader_parameter("bone_at", body.places())
		mat.set_shader_parameter("bone_up", body.backs())
		mat.set_shader_parameter("gap", body.gap)
	for node in _many:
		node.visible = any or wet
	planks.show_state(t)


## How much water runs off each point of her: most where she has just left the sea, nothing where
## she's in it, and none any more once she has been out for some seconds.
func _run_off(m: GreatMotion, t: float, body: GreatBody) -> bool:
	var any := false
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	GreatSea.above = 0.0
	var quick := maxf(m.fast(t), 6.0)
	var last := GreatBody.BONES - 3
	var out := 0.0                       # metres since the place where she comes out, from the tail forward
	for i in range(last, -1, -1):
		var y := body.bone(i).y
		if y < 0.0:
			out = 0.0
			_runs[i] = 0.0
			continue
		out += body.gap
		_runs[i] = exp(-out / quick / 3.2) * smoothstep(4.0, 24.0, y) * smoothstep(6.0, 40.0, quick)
		any = any or _runs[i] > 0.02
		# Below her it rains: what runs off her comes down on us.
		var p := body.bone(i)
		if y > eye.y:
			GreatSea.above = maxf(GreatSea.above, 0.55 * _runs[i] * (1.0 - smoothstep(24.0, 62.0, Vector2(p.x - eye.x, p.z - eye.z).length())))
	return any
