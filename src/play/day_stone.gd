class_name DayStone
extends Node3D
## The round stone at the edge of the home beach. Whoever skipped a stone the furthest today has
## their number painted on it, and in the morning it's clean again.

## x and z, right where the waves end. It lies at the first of these where nobody has built.
const SPOTS := [Vector2(7.8, -29.0), Vector2(-4.8, -29.0), Vector2(3.4, -28.8), Vector2(-8.4, -28.4)]
const ROOM := 1.7
const FACING := 2.75                    # looks up the beach, to whoever comes down to the water
const PAINT := Color("3f7f92")
const REACH := 4.6

var stones: Stones
var _number: Label3D
var _name_: Label3D
var _hops: MeshInstance3D
var _day := -1
var _spot := -1
var _look := 0.0
var _body := StaticBody3D.new()


func _ready() -> void:
	name = "DayStone"
	_stand.call_deferred()


func _stand() -> void:
	rotation.y = FACING
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.56
	shape.shape = ball
	shape.position.y = 0.30
	_body.add_child(shape)
	add_child(_body)
	settle()
	if Net.dedicated:
		return
	var rock := MeshInstance3D.new()
	rock.mesh = StoneLooks.boulder()
	rock.material_override = Critter.felt()
	Settings.draw_until(rock, 120.0)
	add_child(rock)
	_number = _painted(0.44, 0.0043, 110)
	_name_ = _painted(-0.12, 0.0026, 64)
	_hops = MeshInstance3D.new()
	_hops.mesh = StoneLooks.hops_painted(PAINT)
	_hops.material_override = Critter.felt()
	_hops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(_hops, 40.0)
	add_child(_hops)
	write()


## Out of the way of a deck or a house that stands here, or is built later. Every computer knows the
## same pieces, so it lies at the same spot for everybody.
func settle() -> void:
	var world := stones.play.world
	var now := -1
	for i in SPOTS.size():
		var at := Vector3(SPOTS[i].x, world.terrain.height(SPOTS[i].x, SPOTS[i].y) + 0.04, SPOTS[i].y)
		if not world.base.pieces.values().any(func(p: Base.Piece) -> bool: return absf(p.at().y - at.y) < 3.4 and Vector2(p.at().x - at.x, p.at().z - at.z).length() < ROOM + (1.2 if Pieces.LIST[p.kind].slot != "free" else 0.0)):
			now = i
			position = at
			break
	if now != _spot:
		_spot = now
		visible = now >= 0
		_body.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
		_body.collision_layer = 1 if visible else 0


func _physics_process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0 and Net.active:
		_look = 3.0
		settle()


## Letters lie on the stone at this height of its face, turned the way it is round there.
func _painted(high: float, size: float, letters: int) -> Label3D:
	var line := Label3D.new()
	line.font = UiKit.FONT
	line.transform = StoneLooks.on_face(high) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	line.pixel_size = size
	line.font_size = letters
	line.outline_size = 0
	line.modulate = PAINT
	line.shaded = true
	line.double_sided = false
	line.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	line.visibility_range_end = 40.0
	add_child(line)
	return line


func write() -> void:
	_day = Clock.day()
	if _number == null:
		return
	var row := stones.today()
	_number.text = str(row.hops) if not row.is_empty() else ""
	_name_.text = str(row.name) if not row.is_empty() else ""
	RaceLooks.fit_lines(_name_, 0.56, 64)
	# Only the little stone with its hops is there on a morning when nobody has thrown yet.
	_hops.transform = StoneLooks.on_face(0.12 if not row.is_empty() else 0.20) * Transform3D(Basis.from_scale(Vector3.ONE * (1.15 if not row.is_empty() else 1.6)), Vector3.ZERO)


func pose() -> void:
	if _day != Clock.day():
		write()


## What it says when you look at it. Always false: no key belongs to it.
func look(h: Hands) -> bool:
	var p := h.player
	var middle := global_position + Vector3.UP * 0.45
	var eye := p.eye()
	if not visible or middle.distance_to(eye) > REACH or (middle - eye).normalized().dot(p.look_basis() * Vector3.FORWARD) < 0.95 or not h.prompt.is_empty():
		return false
	var row := stones.today()
	h.prompt = "Best stone today: %s, %s" % [row.name, Stones.HOPS[clampi(row.hops, 1, Stones.MOST)].to_lower()] if not row.is_empty() else "Nobody has skipped a stone today.\nHold one by the water and try"
	return false
