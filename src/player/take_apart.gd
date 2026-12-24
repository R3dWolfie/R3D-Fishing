class_name TakeApart
extends Node
## Hold the left button on something you built and it comes down: cracks run over it from
## where you look, a ring fills round the crosshair, and what it was made of is yours again.
## Let go in time and nothing has happened. Only with the block set of keys; the classic one
## has a hammer and X for it. A hammer in hand makes it twice as fast.

const FIRST := 0.12              # a click is no hold: nothing shows before this
const REST := 0.3                # between one piece and the next with the button still down

var hands: Hands
var _id := 0                     # the piece, or minus the thing in a cabin
var _time := 0.0
var _rest := 0.0
var _why := ""
var _asked := false
var _seen := false               # somebody showed us a target in this tick
var _ring := HoldRing.new()
var _crack := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _drawn := ""
var _tick := 0
var _tapping := false            # with "tap instead of hold": it goes on by itself


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_ring.hide()
	layer.add_child(_ring)
	_look.shader = preload("res://shaders/crack.gdshader")
	_crack.material_override = _look
	_crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crack.top_level = true
	_crack.visible = false
	add_child(_crack)


## How long this one takes. Big things, and things somebody waits by, take a little longer.
static func seconds(kind: String) -> float:
	if ShipDock.is_dock(kind) or Trees.SECONDS.has(kind):
		return 1.6
	if Base.is_store(kind) or Base.is_machine(kind) or Garden.bed(kind):
		return 0.9
	return 0.45 if Pieces.LIST.get(kind, {}).get("small", false) else 0.65


## At the start of each tick, before anything is looked at.
func begin() -> void:
	if not _seen:
		_stop()
	_seen = false
	if Controls.part >= 0.0:
		_ring.show_value(Controls.part)            # taking a dish off the board and such, see Controls
	elif _time < FIRST:
		_ring.show_value(-1.0)


## A piece of the base in front of us.
func piece(p: Base.Piece, delta: float) -> void:
	if p == null or not _free():
		return
	var base := hands.player.world.base
	if not _hold(p.id, p.kind, delta, func() -> String: return base.why_keep(p.id)):
		return
	if _id == p.id and _time >= FIRST:
		_show(p)
	if _time < seconds(p.kind) * _pace():
		return
	var no := base.take_down(p.id)
	if no:
		_refuse(no)
	else:
		_down()


## Something in the cabin of a houseboat or the Coconut.
func room(ship: Ship, thing: Cabin.Room, delta: float) -> void:
	if thing == null or not _free():
		return
	if not _hold(-ship.id * 100000 - thing.id, thing.kind, delta, Callable()):
		return
	if _time >= seconds(thing.kind) * _pace():
		PieceItems.await_back(thing.kind)
		hands.player.world.shipyard.order(ship.id, "unroom", {"piece": thing.id})
		_down()


## Whether the left button is ours at all right now.
func _free() -> bool:
	var who := hands.player
	if not Controls.block() or not Controls.plan.piece or who.sitting or who.asleep or who.riding != null or who.angler.state != Angler.State.IDLE:
		return false
	return true


func _pace() -> float:
	return 0.5 if hands.player.held == "hammer" else 1.0


## Counts the time on one thing. False while there's nothing to do yet.
func _hold(id: int, kind: String, delta: float, why: Callable) -> bool:
	var on := Controls.held("hit")
	if Settings.now.reel_tap:                     # tap instead of hold: once to start, once to stop
		if Controls.tapped("hit"):
			_tapping = not _tapping or id != _id
		on = _tapping
	if not on or not Pieces.LIST.has(kind):
		return false
	_seen = true
	if id != _id:
		var again := _id != 0
		_stop()
		_tapping = Settings.now.reel_tap
		_seen = true
		_id = id
		if again:
			_rest = maxf(_rest, REST)
	_rest -= delta
	if _rest > 0.0:
		return false
	_time += delta
	if _time < FIRST:
		return false
	if not _asked:
		_asked = true
		_why = why.call() if why.is_valid() else ""
		if _why:
			_refuse(_why)
	if _why:
		return false
	_ring.show_value(_time / (seconds(kind) * _pace()))
	var tick := int(_time / 0.16)
	if tick != _tick:
		_tick = tick
		hands.player.swing()
		Sfx.play("deed_crack", -12.0, 0.85 + 0.05 * tick)
	return true


func _refuse(why: String) -> void:
	_why = why
	hands._say(why)
	Sfx.play("tick", -4.0, 0.6)
	_ring.show_value(-1.0)
	_crack.visible = false


func _down() -> void:
	hands.player.swing()
	_stop()
	_rest = REST


func _stop() -> void:
	_id = 0
	_time = 0.0
	_tick = 0
	_why = ""
	_asked = false
	_tapping = false
	_crack.visible = false
	_ring.show_value(-1.0)
	if not Controls.held("hit"):
		_rest = 0.0


func _show(p: Base.Piece) -> void:
	if Controls.clean:
		_crack.visible = false
		return
	var key := "%s %d" % [p.kind, p.id]
	if _drawn != key:
		_drawn = key
		_crack.mesh = Pieces.sample(p.kind)
		_crack.global_transform = Builder.stand(p.kind, p.cell, p.dir, p.pos, p.yaw)
		_crack.reset_physics_interpolation()
		_look.set_shader_parameter("wide", _crack.mesh.get_aabb().size.length() if _crack.mesh != null else 1.0)
	if not _crack.visible:
		var at: Vector3 = hands._piece_hit.get("position", p.at())
		_look.set_shader_parameter("middle", _crack.global_transform.affine_inverse() * at)
		_look.set_shader_parameter("facing", _crack.global_basis.inverse() * (hands._piece_hit.get("normal", Vector3.UP) as Vector3))
	_look.set_shader_parameter("part", clampf(_time / (seconds(p.kind) * _pace()), 0.0, 1.0))
	_crack.visible = _crack.mesh != null
