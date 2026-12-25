class_name GreatBody
extends Node3D
## Her parts, and where they go. Somebody else says where the head
## is and which way the body lies (lay), how far the mane is folded, what the eyes do.

const BONES := 64                  # points the body is bent along, the same in the shader
const LAYER := 1 << 9              # her own light isn't for herself
const NECK := 2.69                 # the body starts this far behind the middle of the head
const BIG := {"unit": 10.5, "long": 143.0, "thick": [2.4, 3.7, 4.7, 5.0, 5.0, 4.9, 4.7, 4.4, 3.9, 3.2, 2.1, 0.9]}

var kind: Dictionary = BIG
var coarse := false
var made := false
var mirror := false                # its light in the water too
var in_water: Array[MeshInstance3D] = []        # what the water shows of her
var in_glass := false              # or all of it, in water without a ripple (GreatNest)
var head := Node3D.new()
var mats: Array[ShaderMaterial] = []
var lids := PackedFloat32Array()
var rays := PackedFloat32Array()   # the mane, see GreatMotion.folds
var hair := PackedVector3Array()   # points along the whiskers, in the world
var lit := 0.0
var gap := 40.0
var _at := PackedVector4Array()
var _up := PackedVector4Array()
var _task := -1


func _init(what := BIG) -> void:
	kind = what
	lids.resize(12)
	rays.resize(32)
	rays.fill(1.0)
	hair.resize(48)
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
			m.shader = preload("res://shaders/great_gleam.gdshader") if part == 6 else preload("res://shaders/great.gdshader") if way == 0 else load("res://shaders/nest_mirror.gdshader") if in_glass else preload("res://shaders/great_mirror.gdshader")
			m.set_shader_parameter("part", part)
			m.set_shader_parameter("unit", float(kind.unit))
			m.set_shader_parameter("gap", gap)
			m.set_shader_parameter("plain", coarse)
			if way == 1 and not in_glass:
				m.render_priority = 5              # after the sea
			mats.append(m)
			var mi := MeshInstance3D.new()
			mi.mesh = parts[part]
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = LAYER
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			var free: bool = part in [1, 2, 3, 4]          # laid out in the world, the rest hangs on the head
			var far := 4000.0 if free or way == 1 else 40.0
			mi.custom_aabb = AABB(-Vector3.ONE * far, Vector3.ONE * far * 2.0)       # the shader puts it elsewhere
			(self if free else head).add_child(mi)
			if way == 1:
				in_water.append(mi)


func tell(key: String, value: Variant) -> void:
	for m in mats:
		m.set_shader_parameter(key, value)


## Where the head is (its -Z looks ahead) and where the points of the body are, with the way her
## back looks at each. Close to the head the body goes straight on from it.
func pose(at: Transform3D, places: PackedVector4Array, backs: PackedVector4Array) -> void:
	head.transform = Transform3D(at.basis.scaled(Vector3.ONE * float(kind.unit)), at.origin)
	var back := at.basis.z
	var up := at.basis.y
	var unit := float(kind.unit)
	for i in BONES:
		var s := (i - 1) * gap
		var stiff := at.origin + back * (NECK * unit + s) + up * 0.12 * unit
		var free := smoothstep(3.0 * unit, 15.0 * unit, s)
		var here := stiff.lerp(Vector3(places[i].x, places[i].y, places[i].z), free)
		var over := up.lerp(Vector3(backs[i].x, backs[i].y, backs[i].z), free)
		_at[i] = Vector4(here.x, here.y, here.z, 1.0)
		_up[i] = Vector4(over.x, over.y, over.z, 0.0)
	for m in mats:
		m.set_shader_parameter("bone_at", _at)
		m.set_shader_parameter("bone_up", _up)
		m.set_shader_parameter("head", head.transform)


## The haze between here and there: its colour at the horizon and higher up, and how thick it is.
func air(low: Color, high: Color, thick: float, under: bool) -> void:
	tell("haze", thick)
	tell("haze_low", Vector3(low.r, low.g, low.b))
	tell("haze_high", Vector3(high.r, high.g, high.b))
	tell("eye_wet", float(under))


func show_state(now: float) -> void:
	for m in mats:
		m.set_shader_parameter("now", now)
		m.set_shader_parameter("rays", rays)
		m.set_shader_parameter("hair", hair)
		m.set_shader_parameter("lit", lit)
		m.set_shader_parameter("lids", lids)


## What the eyes are on, somewhere in the world.
func look_at_spot(spot: Vector3) -> void:
	tell("look", head.transform.affine_inverse() * spot)


## Where point number `i` of the body is, for tests.
func bone(i: int) -> Vector3:
	return Vector3(_at[i].x, _at[i].y, _at[i].z)


func places() -> PackedVector4Array:
	return _at


func backs() -> PackedVector4Array:
	return _up
