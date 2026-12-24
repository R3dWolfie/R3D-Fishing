class_name LittleBody
extends Node3D
## One of them as everybody sees it. This node is the head and looks along -Z, the rest follows
## it along a line of points. Whoever owns it moves the node and calls follow(), or lays it down
## with rest(). Blinking, breathing, looking about and the fins go by themselves.

const BONES := 16
const LAYER := 1 << 9                # what a lamp of its own leaves out, or it would only light its own nose
## How the fins at its sides are held.
enum Fins { SWIM, STAND, TUCK }

var who := "bold"
var grown := 0.0
var shape: LittleShape
var asleep := 0.0                   # 0 to 1: eyes shut, slow breath
var awake := 0.0                    # how much the lines in its stripes shine
var eager := 0.0                 # wide pupils: somebody has something nice, or there's something to chase
var purring := 0.0
var gloss := 0.0                    # how wet it is: it comes out shining and dries slowly
var gape := 0.0
var flare := 0.85                   # the fins round its neck: 0 folded, 1 open
var gaze := Vector2.ZERO            # where the eyes look, to the side and up
var fins := Fins.SWIM
var pace := 0.3                     # 0 to 1, how hard the tail works
var fierce := 0.0                   # wide awake and in no mood to play
var ember := 0.0                    # its coat keeps its colour in the dark
var carrying := 0.0              # 1: somebody sits on it, so its comb lies flat and its tail is steadier
var hold := false                   # for pictures: nothing moves by itself
var open_eyes := -1.0               # for one kind of look, below 0 it decides itself

var _points := PackedVector3Array()          # in the world, from the neck to the tip of the tail
var _step := 0.05
var _skin := MeshInstance3D.new()
var _fins := MeshInstance3D.new()
var _eyes := MeshInstance3D.new()
var _sides: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _beat := 0.0
var _wag := 0.0
var _drift := 0.0
var _blink := 2.0
var _shut := 0.0
var _look := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_in := 1.0
var _own := 0.0
var _hat := false
var _sewing := -1                             # the task that makes its meshes, or -1
var _sewn: Array[LittleKit] = []


func _init() -> void:
	for path: String in ["res://shaders/little_skin.gdshader", "res://shaders/little_fin.gdshader", "res://shaders/little_eye.gdshader", "res://shaders/little_fin.gdshader"]:
		var mat := ShaderMaterial.new()
		mat.shader = load(path)
		_mats.append(mat)
	_mats[3].set_shader_parameter("loose", true)
	_skin.material_override = _mats[0]
	_fins.material_override = _mats[1]
	_eyes.material_override = _mats[2]
	for mi: MeshInstance3D in [_skin, _fins, _eyes]:
		add_child(mi)
	for i in 2:
		var side := MeshInstance3D.new()
		side.material_override = _mats[3]
		add_child(side)
		_sides.append(side)
	_own = randf() * 50.0
	_blink = randf_range(1.0, 5.0)
	_drift = _own


## With a hat on, the tuft on its head is folded away.
## `later` sews it beside the game, and it puts it on a few frames from now.
func setup(name_: String, how_grown: float, hat := false, later := false) -> void:
	if shape != null and who == name_ and is_equal_approx(grown, how_grown) and hat == _hat:
		return
	_hat = hat
	who = name_
	grown = how_grown
	shape = LittleShape.new(grown)
	var coat: Dictionary = LittleModel.COATS[who]
	_sew(coat, hat, later)
	var reach := AABB(Vector3.ONE * -shape.long * 1.3, Vector3.ONE * shape.long * 2.6)
	for mi: MeshInstance3D in [_skin, _fins, _eyes]:
		mi.custom_aabb = reach                    # it bends, the engine can't know how far
	for i in 2:
		_sides[i].position = LittleModel.side_root(shape, i * 2.0 - 1.0)
	var eyes := PackedVector3Array()
	for e: Array in shape.eyes():
		eyes.append(Vector3(e[0].x, e[0].y, e[1] * lerpf(0.3, 1.0, e[2])))
	eyes.resize(5)
	for mat in _mats:
		for pair: Array in [["coat", "coat"], ["light_", "light"], ["stripe", "stripe"], ["pale", "pale"], ["fin", "fin"], ["rim", "rim"], ["tip", "tail"]]:
			mat.set_shader_parameter(pair[0], coat[pair[1]])
		mat.set_shader_parameter("tail_white", coat.tail_white)
		mat.set_shader_parameter("from", _from())
		mat.set_shader_parameter("to", _to())
	_mats[0].set_shader_parameter("grown", grown)
	_mats[0].set_shader_parameter("half_head", shape.h)
	_mats[0].set_shader_parameter("eye_at", eyes)
	_mats[2].set_shader_parameter("iris", coat.iris)
	_mats[2].set_shader_parameter("droop", coat.droop)
	_mats[2].set_shader_parameter("cosy", coat.cosy)
	flare = coat.flare
	_step = (_to() - _from()) / (BONES - 1)
	straighten()


func _sew(coat: Dictionary, hat: bool, later: bool) -> void:
	_unpick()
	if not later:
		_wear(LittleModel.sew(shape, coat, hat))
		return
	var out: Array[LittleKit] = []
	var of := shape
	_sewn = out
	_sewing = WorkerThreadPool.add_task(func() -> void: out.append_array(LittleModel.sew(of, coat, hat)))


func _wear(kits: Array[LittleKit]) -> void:
	var all: Array[MeshInstance3D] = [_skin, _fins, _eyes, _sides[0], _sides[1]]
	for i in all.size():
		all[i].mesh = kits[i].commit()


## Waits for whoever is sewing, so that nobody sews for a body that's gone.
func _unpick() -> void:
	if _sewing >= 0:
		WorkerThreadPool.wait_for_task_completion(_sewing)
		_sewing = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_unpick()


func _from() -> float:
	return shape.h * 0.62


func _to() -> float:
	return shape.back + shape.fan


## In one line behind the head.
func straighten() -> void:
	var at := global_transform if is_inside_tree() else transform
	_points.clear()
	for i in BONES:
		_points.append(at * Vector3(0, 0, _from() + _step * i))
	_send()


## The body comes after the head, each piece where the one before it was.
func follow(delta: float, straighter := 1.0) -> void:
	var at := global_transform
	_points[0] = at * Vector3(0, 0, _from())
	var way := at.basis.z.normalized()
	var stiff := 1.0 - exp(-2.4 * delta)
	for i in range(1, BONES):
		var off := _points[i] - _points[i - 1]
		off = off.normalized() if off.length_squared() > 1e-8 else way
		# Never round a corner sharper than its own belly allows.
		var most := (0.34 if i > 2 else 0.22) * lerpf(1.0, 0.55, carrying)
		var turn := way.angle_to(off)
		if turn > most:
			var round_ := way.cross(off)
			off = way.rotated(round_.normalized(), most) if round_.length_squared() > 1e-6 else way
		off = off.lerp(way, minf(stiff * 0.35 * straighter, 1.0)).normalized()
		_points[i] = _points[i - 1] + off * _step
		way = off
	_send()


## Slowly out into one line behind its head, for lying along something.
func stretch(delta: float) -> void:
	var at := global_transform
	for i in BONES:
		_points[i] = _points[i].lerp(at * Vector3(0, 0, _from() + _step * i), 1.0 - exp(-1.1 * delta))
	_send()


## Lies on something flat, `under` metres below this node (below 0: right on its belly). `curl` is
## how far round it goes in all, in radians and to the left, and `lift` how high the tail is held.
func rest(curl := 0.0, lift := 0.0, flat := 0.0) -> void:
	var local := PackedVector3Array()
	var p := Vector3(0, 0, _from())
	var floor_ := -shape.under(0.0)
	var turn := 0.0
	for i in BONES:
		local.append(p)
		var t := float(i + 1) / (BONES - 1)
		turn += curl / (BONES - 1) * (0.5 + t)
		p += Vector3(-sin(turn), 0, cos(turn)) * _step
		var s := clampf((p.length() if curl == 0.0 else _from() + _step * (i + 1)) / shape.back, 0.0, 1.0)
		var lying := floor_ + shape.under(s) * lerpf(1.0, 0.75, flat * s)
		p.y = lerpf(0.0, lying, smoothstep(0.0, 0.45, t)) + lift * shape.h * t * t * t
	var at := global_transform
	_points.clear()
	for q in local:
		_points.append(at * q)
	_send(flat)


## Along any line: `line` says where it is so many metres behind the middle of its head.
func lay(line: Callable) -> void:
	_points.clear()
	for i in BONES:
		_points.append(line.call(_from() + _step * i))
	_send()


## How high the head is over what it lies on.
func height() -> float:
	return shape.under(0.0)


func _send(flat := 0.0) -> void:
	var back := (global_transform if is_inside_tree() else transform).affine_inverse()
	var spine := PackedVector3Array()
	var rights := PackedVector3Array()
	for p in _points:
		spine.append(back * p)
	var right := Vector3.RIGHT
	for i in BONES:
		var way := (spine[mini(i + 1, BONES - 1)] - spine[maxi(i - 1, 0)]).normalized()
		right = (right - way * right.dot(way)).normalized()
		# Asleep the tail lies on its side.
		rights.append(right.rotated(way, flat * smoothstep(0.35, 0.95, float(i) / (BONES - 1)) * 1.35))
	for i in 2:
		_mats[i].set_shader_parameter("spine", spine)
		_mats[i].set_shader_parameter("rights", rights)


## Any point of the line down its back, 0 behind the head and 1 at the end of the tail.
func spot(t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (BONES - 1)
	var i := mini(int(f), BONES - 2)
	return _points[i].lerp(_points[i + 1], f - i)


## On its back, `s` metres behind the middle of its head: where the skin is, up away from it, and
## -Z towards the head. The same sums as in shaders/little_bend.gdshaderinc.
func on_back(s: float) -> Transform3D:
	var along := clampf((s - _from()) / (_to() - _from()), 0.0, 1.0)
	var f := along * (BONES - 1)
	var last := mini(int(f), BONES - 2)
	var right := global_basis.x.normalized()
	var back := global_basis.z.normalized()
	for i in last + 1:
		back = (_points[i + 1] - _points[i]).normalized()
		right = (right - back * right.dot(back)).normalized()
	var up := back.cross(right)
	var at := _points[last].lerp(_points[last + 1], f - last)
	at += right * sin(_beat - along * 4.4) * _wag * along * along
	return Transform3D(Basis(right, up, back), at + up * shape.top(s))


func _process(delta: float) -> void:
	if _sewing >= 0 and WorkerThreadPool.is_task_completed(_sewing):
		_unpick()
		_wear(_sewn)
	if shape == null or not is_visible_in_tree():
		return
	if hold:
		delta = 0.0
	var slow := lerpf(1.0, 0.45, clampf(grown / 3.0, 0.0, 1.0))            # big ones take their time
	_beat += delta * lerpf(2.2, 11.0, pace) * slow
	_drift += delta * lerpf(2.4, 1.2, asleep) * lerpf(1.0, 0.6, clampf(grown / 3.0, 0.0, 1.0))
	gloss = move_toward(gloss, 1.0 if fins == Fins.SWIM else 0.0, delta * (2.0 if fins == Fins.SWIM else 0.08))
	_mind_eyes(delta)
	var breath := sin(_drift * (1.0 if asleep > 0.5 else 1.4)) * lerpf(0.012, 0.030, asleep) + sin(_drift * 26.0) * 0.004 * purring
	_mats[0].set_shader_parameter("breath", breath)
	_mats[0].set_shader_parameter("gape", gape)
	_mats[0].set_shader_parameter("purr", purring)
	_wag = shape.long * lerpf(0.035, 0.105, pace) * (1.0 - asleep) * lerpf(1.0, 0.42, carrying)
	# Water takes the red out of everything. A little of their own keeps them orange down there.
	var own := maxf(ember, 0.13 * smoothstep(0.5, 4.0, -global_position.y))
	for i in 4:
		var mat := _mats[i]
		mat.set_shader_parameter("alight", awake)
		mat.set_shader_parameter("beat", _beat)
		mat.set_shader_parameter("wag", _wag)
		mat.set_shader_parameter("drift", _drift)
		mat.set_shader_parameter("flare", clampf(flare + 0.06 * sin(_drift * 0.7), 0.0, 1.1))
		mat.set_shader_parameter("flutter", lerpf(1.0, 0.35, asleep))
		mat.set_shader_parameter("fierce", fierce)
		mat.set_shader_parameter("wet", gloss)
		mat.set_shader_parameter("ember", own)
	_mats[1].set_shader_parameter("combed", carrying)
	for i in 2:
		var s := i * 2.0 - 1.0
		var row := sin(_beat * 0.5 + 0.6 * s * (1.0 - pace))
		var turn := Vector3(0.0, -0.55 * s, -0.42 * s + 0.36 * s * row)        # swimming: out to the side, rowing
		if fins == Fins.STAND:
			turn = Vector3(0.0, 0.22 * s, -0.58 * s)
		elif fins == Fins.TUCK:
			turn = Vector3(0.0, -1.05 * s, -0.42 * s)
		_sides[i].rotation = _sides[i].rotation.lerp(turn, 1.0 - exp(-8.0 * delta)) if delta > 0.0 else turn


func _mind_eyes(delta: float) -> void:
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(2.5, 7.0)
		_shut = 1.0
	_shut = move_toward(_shut, 0.0, delta * 5.0)
	# Now and then it looks at something only it can see.
	_glance_in -= delta
	if _glance_in < 0.0:
		_glance_in = randf_range(0.8, 3.5)
		_glance = Vector2(randf_range(-0.5, 0.5), randf_range(-0.25, 0.35)) if randf() < 0.5 else Vector2.ZERO
	_look = _look.lerp((gaze + _glance).limit_length(1.0), 1.0 - exp(-14.0 * delta)) if not hold else gaze
	var lids: float = LittleModel.COATS[who].lids if open_eyes < 0.0 else open_eyes
	lids *= 1.0 - 0.45 * purring
	var open := PackedFloat32Array()
	for i in 10:
		# The small ones behind close a moment later than the big one.
		var late := clampf(_shut * 2.0 - 0.18 * (i % 5), 0.0, 1.0)
		open.append(clampf(lids * (1.0 - asleep) * (1.0 - sin(late * PI)), 0.0, 1.15))
	_mats[2].set_shader_parameter("open", open)
	_mats[2].set_shader_parameter("gaze", _look)
	_mats[2].set_shader_parameter("pupil", lerpf(lerpf(lerpf(1.0, 0.42, clampf(grown / 3.5, 0.0, 1.0)), 1.0, eager), 0.0, fierce))
	_mats[2].set_shader_parameter("shine", awake * lerpf(0.22, 1.5, fierce))
	_mats[2].set_shader_parameter("hard", fierce)
