class_name SnowAnimal
extends Node3D
## What stands in the snow: one ball, or two with a face, and whatever somebody gave it. In spring it
## tells you by its looks: it leans, the nose drops, it gets small, and then its things lie there.

const LEANS := 0.10                  # how far it has melted when it begins to lean
const NOSE := 0.30                   # when the nose begins to slide
const NOSE_OFF := 0.46               # and falls
const FLAT := 0.92                   # when only its things are left

var id := 0
var row := {}
var solid: StaticBody3D              # so nobody walks through it. None while it's pushed
var _key := []
var _body := Node3D.new()
var _head := Node3D.new()
var _ball: MeshInstance3D
var _nose: MeshInstance3D
var _hat: MeshInstance3D
var _neck: MeshInstance3D
var _arms: MeshInstance3D
var _feet: MeshInstance3D
var _snow: Array[MeshInstance3D] = []
var _made: Array[Node] = []
var _shown := -1.0
var _shapes: Array[CollisionShape3D] = []
var turn := Basis.IDENTITY           # how far a single ball has rolled
var ground := Basis.IDENTITY         # how the land lies under it


func _ready() -> void:
	add_child(_body)
	add_child(_head)


static func built(r: Dictionary) -> bool:
	return float(r.get("head", 0.0)) > 0.0


## How high the middle of its head is over the ground, before anything melts.
static func head_at(r: Dictionary) -> float:
	var low := float(r.r) / SnowFigure.WIDE
	var high := float(r.head) / SnowFigure.SKULL_WIDE
	return neck_at(r) + Figure.HEAD.y * high - 0.0 * low


## Where the head's space begins: the ball sinks a little into the one below.
static func neck_at(r: Dictionary) -> float:
	var low := float(r.r) / SnowFigure.WIDE
	var high := float(r.head) / SnowFigure.SKULL_WIDE
	return (SnowFigure.HIGH * 2.0 - 0.055) * low + 0.045 * high


## As tall as it is with its head on.
static func tall(r: Dictionary) -> float:
	return head_at(r) + float(r.head) * 0.92 if built(r) else float(r.r) * 2.0


func dress(to: Dictionary) -> void:
	row = to
	var key := [row.r, row.head, row.ears, row.nose, row.arms, row.buttons, row.hat, row.neck]
	if key == _key:
		_place()
		return
	_key = key
	_shown = -1.0
	for n: Node in _made:
		n.queue_free()
	_made.clear()
	_snow.clear()
	_ball = null
	_nose = null
	_hat = null
	_neck = null
	_arms = null
	_feet = null
	if not Net.dedicated:
		if built(row):
			_dress_up()
		else:
			_ball = _part(_body, SnowLooks.rolled(), true)
	_solid()
	_place()


func _part(on: Node3D, mesh: Mesh, snow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = SnowLooks.skin() if snow else Critter.felt()
	on.add_child(mi)
	_made.append(mi)
	if snow:
		_snow.append(mi)
	Settings.draw_until(mi, 150.0 if snow else 90.0)
	return mi


func _dress_up() -> void:
	var ears := clampi(int(row.ears), 0, SnowLooks.EARS.size() - 1)
	_part(_body, SnowLooks.body(ears), true)
	_feet = _part(self, SnowLooks.feet(), true)
	_part(_head, SnowLooks.head(ears), true)
	_part(_head, SnowLooks.face(ears, row.nose), false)
	if row.nose:
		_nose = _part(_head, SnowLooks.carrot(), false)
	if row.arms:
		_arms = _part(_body, SnowLooks.arms(), false)
	if row.buttons:
		_part(_body, SnowLooks.buttons(), false)
	if not (row.hat as Array).is_empty():
		_hat = _part(_head, SnowLooks.worn("hat", row.hat[0], row.hat[1], ears), false)
	if not (row.neck as Array).is_empty():
		_neck = _part(_body, SnowLooks.worn("neck", row.neck[0], row.neck[1], ears), false)


## Balls and bodies stop you like a stone does, on every computer.
func _solid() -> void:
	if solid != null:
		solid.queue_free()
		solid = null
		_shapes.clear()
	if int(row.by) != 0 or row.get("rolls", false):
		return
	solid = StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	solid.set_meta("snow", id)
	add_child(solid)
	for part: Array in ([[float(row.r) * 0.92, float(row.r) * 0.84]] + ([[float(row.head), head_at(row)]] if built(row) else [])):
		var shape := SphereShape3D.new()
		shape.radius = part[0]
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position.y = part[1]
		solid.add_child(col)
		_shapes.append(col)


func _place() -> void:
	position = row.at
	if built(row):
		rotation.y = float(row.yaw)


## Called a few times a second, or every frame for the one that's pushed.
func melt(much: float) -> void:
	if absf(much - _shown) < 0.004 or Net.dedicated and _shown >= 0.0 and much < FLAT:
		return
	_shown = much
	var left := 1.0 - smoothstep(0.35, FLAT, much)         # what is left of its size
	var low := float(row.r) / SnowFigure.WIDE
	for mi in _snow:
		mi.set_instance_shader_parameter("wet", smoothstep(0.04, 0.5, much))
		mi.visible = much < FLAT
	for col in _shapes:
		col.disabled = left < 0.4
	if not built(row):
		var r := float(row.r) * lerpf(0.18, 1.0, left)
		_body.scale = Vector3(r, r * lerpf(0.5, 1.0, left), r)
		_body.position.y = r * lerpf(0.5, 1.0, left) * 0.90
		_body.basis = turn.scaled_local(Vector3.ONE * r) if much < 0.02 else Basis.from_scale(_body.scale)
		return
	var side := 1.0 if id % 2 else -1.0
	var lean := smoothstep(LEANS, 0.6, much)
	var wide := lerpf(0.30, 1.0, left)
	var tall_ := lerpf(0.16, 1.0, left)
	_body.basis = Basis(Vector3.BACK, 0.13 * lean * side) * Basis.from_scale(Vector3(wide, tall_, wide) * low)
	if _feet != null:
		_feet.basis = Basis(Vector3.UP, -rotation.y) * ground * Basis(Vector3.UP, rotation.y) * Basis.from_scale(Vector3(lerpf(0.75, 1.0, left), lerpf(0.55, 1.0, left), lerpf(0.75, 1.0, left)) * low)
	var high := float(row.head) / SnowFigure.SKULL_WIDE * lerpf(0.34, 1.0, left)
	# The head goes to the other side and slips forward a bit.
	var top := _body.basis * Vector3(0, (neck_at(row) - 0.045 * high) / low, 0)
	_head.position = top + Vector3(0.10 * lean * side, 0.045 * high - 0.05 * lean, -0.07 * lean) * low
	_head.basis = Basis(Vector3.BACK, 0.26 * lean * side) * Basis(Vector3.RIGHT, -0.16 * lean) * Basis.from_scale(Vector3.ONE * high)
	if _nose != null:
		_put_nose(much, high)
	if _hat != null or _neck != null or _arms != null:
		_put_things(much, side, low)
	_head.visible = true
	for mi: Node in _made:
		if mi is MeshInstance3D and mi.get_parent() == _head and mi != _nose and mi != _hat and mi not in _snow:
			mi.visible = much < FLAT
		elif mi is MeshInstance3D and mi.get_parent() == _body and mi != _neck and mi != _arms and mi not in _snow:
			mi.visible = much < FLAT


func _put_nose(much: float, high: float) -> void:
	var fig := SnowFigure.new()
	if much < NOSE_OFF:
		var slip := smoothstep(NOSE, NOSE_OFF, much)
		var at := fig.on_head(0.0, lerpf(-0.17, -0.42, slip), -0.030)
		_nose.transform = at * Transform3D(Basis(Vector3.RIGHT, -0.85 * slip), Vector3.ZERO)
		return
	# In the snow at its feet.
	var there := Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, 0.10) * Basis.from_scale(Vector3.ONE * high), Vector3(0.16, 0.045, -float(row.r) * 1.35))
	_nose.transform = _head.transform.affine_inverse() * there


## A hat and a scarf on the grass, and two sticks.
func _put_things(much: float, side: float, low: float) -> void:
	if much < FLAT:
		if _hat != null:
			_hat.transform = Transform3D.IDENTITY
		if _neck != null:
			_neck.transform = Transform3D.IDENTITY
		if _arms != null:
			_arms.transform = Transform3D(Basis.IDENTITY, Vector3(0, -0.10 * smoothstep(0.3, 0.8, much), 0))
		return
	var size := float(row.head) / SnowFigure.SKULL_WIDE
	if _hat != null:
		# Down on its rim, a little askew.
		var foot := Vector3(0.05, Figure.HEAD.y + 0.19, 0)
		_hat.transform = _head.transform.affine_inverse() * Transform3D(Basis(Vector3.BACK, 0.16 * side) * Basis.from_scale(Vector3.ONE * size), Vector3.ZERO).translated(-(foot * size) + Vector3(-0.05, 0.03, 0.06))
	if _neck != null:
		var foot := Vector3(0, 0.555, 0)
		_neck.transform = _body.transform.affine_inverse() * Transform3D(Basis.from_scale(Vector3(low, low * 0.35, low)), Vector3.ZERO).translated(Vector3(0.12 * side, 0.03, -0.16) - foot * low * 0.35)
	if _arms != null:
		_arms.transform = _body.transform.affine_inverse() * Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3.ONE * low), Vector3(0, 0.05, -0.55 * low))


## Where E and a look find something: the hat, the scarf or the whole.
func middle() -> Vector3:
	return row.at + Vector3.UP * (head_at(row) * 0.7 if built(row) else float(row.r))
