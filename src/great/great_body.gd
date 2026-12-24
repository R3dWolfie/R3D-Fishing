class_name GreatBody
extends Node3D
## One of them, big or small: its parts, and where they go. Somebody else says where the head
## is and which way the body lies (lay), how far the mane is folded, what the eyes do.

const BONES := 44                  # points the body is bent along, the same in the shader
const NECK := 2.69                 # the body starts this far behind the middle of the head
const BIG := {"unit": 10.5, "long": 143.0, "thick": [2.4, 3.7, 4.7, 5.0, 5.0, 4.9, 4.7, 4.4, 3.9, 3.2, 2.1, 0.9]}
const SMALL := {"unit": 0.2, "long": 46.0, "thick": [2.4, 2.9, 3.1, 2.9, 2.4, 1.9, 1.4, 0.8]}

var kind: Dictionary = BIG
var coarse := false
var made := false
var mirror := false                # its light in the water too
var head := Node3D.new()
var mats: Array[ShaderMaterial] = []
var lids := PackedFloat32Array()
var fold := 0.0
var lit := 0.0
var dim := 1.0
var gap := 40.0
var _at := PackedVector4Array()
var _up := PackedVector4Array()
var _task := -1


func _init(what := BIG) -> void:
	kind = what
	lids.resize(12)
	_at.resize(BONES)
	_up.resize(BONES)
	gap = length() / (BONES - 4)


func length() -> float:
	return float(kind.long) * float(kind.unit)


func _ready() -> void:
	head.name = "Head"
	add_child(head)
	head.scale = Vector3.ONE * float(kind.unit)
	if GreatMeshes.made(kind.long, kind.thick, coarse):
		_dress()
	else:
		_task = WorkerThreadPool.add_task(func() -> void: GreatMeshes.all(kind.long, kind.thick, coarse))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## True once there's something to see.
func ready_to_show() -> bool:
	if not made and _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_dress()
	return made


func _dress() -> void:
	made = true
	var parts := GreatMeshes.all(kind.long, kind.thick, coarse)
	for way in (2 if mirror else 1):
		for part: int in parts:
			if way == 1 and part in [4, 6]:
				continue                           # whiskers are too thin for the water
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/great_gleam.gdshader") if part == 6 else preload("res://shaders/great.gdshader") if way == 0 else preload("res://shaders/great_mirror.gdshader")
			m.set_shader_parameter("part", part)
			m.set_shader_parameter("unit", float(kind.unit))
			m.set_shader_parameter("gap", gap)
			if way == 1:
				m.render_priority = 5              # after the sea
			mats.append(m)
			var mi := MeshInstance3D.new()
			mi.mesh = parts[part]
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			var far := 4000.0 if part in [1, 2, 3] or way == 1 else 40.0
			mi.custom_aabb = AABB(-Vector3.ONE * far, Vector3.ONE * far * 2.0)       # the shader puts it elsewhere
			(self if part in [1, 2, 3] else head).add_child(mi)


func tell(key: String, value: Variant) -> void:
	for m in mats:
		m.set_shader_parameter(key, value)


## Where the head is (its -Z looks ahead), and a function that says where the body is so many
## metres behind it: [place, up]. Close to the head the body goes straight on from it.
func lay(at: Transform3D, body: Callable, size := 1.0) -> void:
	head.transform = Transform3D(at.basis.scaled(Vector3.ONE * float(kind.unit)), at.origin)
	var back := at.basis.z
	var up := at.basis.y
	var unit := float(kind.unit)
	for i in BONES:
		var s := (i - 1) * gap
		var stiff := at.origin + back * (NECK * unit + s) + up * 0.12 * unit
		var free := smoothstep(4.5 * unit, 19.0 * unit, s)
		var here := stiff
		var over := up
		if free > 0.0:
			var there: Array = body.call(NECK * unit + s)
			here = stiff.lerp(there[0], free)
			over = up.lerp(there[1], free)
		_at[i] = Vector4(here.x, here.y, here.z, size)
		_up[i] = Vector4(over.x, over.y, over.z, 0.0)
	for m in mats:
		m.set_shader_parameter("bone_at", _at)
		m.set_shader_parameter("bone_up", _up)
		m.set_shader_parameter("head", head.transform)


func show_state(now: float) -> void:
	for m in mats:
		m.set_shader_parameter("now", now)
		m.set_shader_parameter("fold", fold)
		m.set_shader_parameter("lit", lit)
		m.set_shader_parameter("dim", dim)
		m.set_shader_parameter("lids", lids)


## What the eyes are on, somewhere in the world.
func look_at_spot(spot: Vector3) -> void:
	tell("look", head.transform.affine_inverse() * spot)


## Where point number `i` of the body is, for tests.
func bone(i: int) -> Vector3:
	return Vector3(_at[i].x, _at[i].y, _at[i].z)
