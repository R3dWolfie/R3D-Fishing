class_name ReefWays
## In and out of a home under water. A sea door is only a skin of water: you walk or swim
## through and nothing asks. A splash chute takes you along: from inside it slides you out
## into the sea with a push, from outside it draws you gently back in. A room that breaks
## the surface has a lid on top.
##
## All of this happens on your own computer, like the rest of how you move.

const LONG := 3.1                  # how far a chute reaches out
const WIDE := 0.92                 # its radius
const DIP := 0.5                   # how much lower its mouth lies
const OUT_TIME := 0.62
const IN_TIME := 0.95
const PUSH := 11.0                 # metres a second as you leave
const REST := 1.1                  # after a ride, before a chute takes you again
const DRIPS := 5

var life: ReefLife
var chute: Base.Piece              # the one we're in
var _t := 0.0
var _outward := true
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _push := Vector3.ZERO
var _rest := 0.0
var _wet_before := false
var _drips := 0
var _drip_left := 0.0
var _said := -10000
var _shut: Base.Piece              # a chute that has something in front of it just now
var _shut_left := 0.0


## The middle of the opening on the floor line, with -Z looking out to sea.
static func frame(p: Base.Piece, base: Base) -> Transform3D:
	var at := p.node.global_transform
	return at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) if ReefFittings.outward(base, p) > 0.0 else at


## The line down the middle of a chute, 0 at the wall and 1 at its mouth.
static func along(t: float) -> Vector3:
	return Vector3(0, ReefShape.TUBE_Y - DIP * smoothstep(0.0, 1.0, t), -LONG * t)


func clear() -> void:
	chute = null
	_shut = null
	_push = Vector3.ZERO
	_rest = 0.0
	_drips = 0


## What a swimmer gets on top of their own strokes: the push of a chute as it dies away,
## and a hand up over the sill of a sea door.
func shove(me: Player, delta: float) -> Vector3:
	if not me.swimming:
		_push = Vector3.ZERO
		return Vector3.ZERO
	var out := _push * 3.4 * delta
	_push *= exp(-1.7 * delta)
	if _push.length_squared() < 0.2:
		_push = Vector3.ZERO
	for p: Base.Piece in life.doors:
		var here := me.global_position - p.node.global_position
		if absf(here.x) > 2.4 or absf(here.z) > 2.4 or here.y < -1.6 or here.y > 0.3:
			continue
		var local := frame(p, life.base).affine_inverse() * me.global_position
		if local.z < 0.1 and local.z > -2.2 and absf(local.x) < 1.2 and local.y < 0.18 and _push == Vector3.ZERO:
			# Swimming at it too low: rise until our feet clear the step.
			out.y += (0.35 - local.y) * 16.0 * delta
	return out


## True while a chute has us.
func moving(me: Player, delta: float) -> bool:
	_rest = maxf(0.0, _rest - delta)
	if chute != null:
		if not life.base.pieces.has(chute.id) or me.frozen:
			chute = null
			return false
		_t = minf(1.0, _t + delta / (OUT_TIME if _outward else IN_TIME))
		_go(me)
		return true
	_shut_left -= delta
	if _shut != null and _shut_left > 0.0 and life.base.pieces.has(_shut.id):
		# Walking on into it only leans on the skin.
		var at := frame(_shut, life.base)
		var here := at.affine_inverse() * me.global_position
		if absf(here.x) < 1.2 and here.z < 0.4 and here.z > -LONG:
			me.global_position = at * Vector3(clampf(here.x, -0.8, 0.8), 0.02, 0.4)
			me.velocity = Vector3.ZERO
		return false
	if _rest > 0.0 or me.sitting or me.asleep or me.frozen:
		return false
	for p: Base.Piece in life.chutes:
		if me.global_position.distance_squared_to(p.node.global_position) > 30.0:
			continue
		var out := frame(p, life.base)
		var local := out.affine_inverse() * (me.global_position + Vector3.UP * 0.75)
		if absf(local.x) < 0.98 and local.z < 0.12 and local.z > -LONG + 0.2 and local.y > -0.6 and local.y < 2.2:
			_start(me, p, out, true, clampf(-local.z / LONG, 0.0, 0.8))
			return chute != null
		var off := local - along(1.0)
		if me.swimming and off.z < 0.35 and off.z > -1.25 and Vector2(off.x, off.y).length() < 1.05 and (me.velocity.dot(out.basis.z) > 0.25 or off.z > -0.3):
			_start(me, p, out, false, 0.0)
			return chute != null
	return false


func _start(me: Player, p: Base.Piece, at: Transform3D, outward: bool, t: float) -> void:
	_outward = outward
	if outward:
		var why := blocked(me, at)
		if why:
			_say(me, why)
			me.global_position = at * Vector3(0, 0.02, 0.4)
			me.velocity = Vector3.ZERO
			_shut = p
			_shut_left = 0.6
			return
	else:
		_to = standing(me, at)
		if not _to.is_finite():
			_say(me, "Something stands in front of the chute inside")
			_rest = 1.0
			return
	chute = p
	_t = t
	_from = me.global_position
	me.angler.cancel()
	me.dive.put_away()
	me.climbing = false
	Sfx.play("reef_whoosh", -5.0 if outward else -11.0, 1.0 if outward else 0.72)
	if p.parts.has("skin"):
		p.parts.skin.set_instance_shader_parameter("touched", Ocean.clock)


func _go(me: Player) -> void:
	var at := frame(chute, life.base)
	var ease := _t * _t if _outward else _t * _t * (3.0 - 2.0 * _t)
	var spot := at * along(ease if _outward else 1.0 - ease) - Vector3.UP * 0.75
	# From where we were onto the line, and off it to the floor.
	spot = _from.lerp(spot, smoothstep(0.0, 0.3, _t))
	if not _outward:
		spot = spot.lerp(_to, smoothstep(0.7, 1.0, _t))
	me.velocity = Vector3.ZERO
	me.global_position = spot
	me.swimming = _outward or _t < 0.8
	if _t < 1.0:
		return
	chute = null
	_rest = REST
	if _outward:
		_push = (-at.basis.z + Vector3.DOWN * 0.08).normalized() * PUSH
		me.velocity = _push
		me.swimming = true
		me.shake = maxf(me.shake, 0.25)
		Sfx.play("splash", -9.0, 1.25)
		life.puff(at * (along(1.0) + Vector3(0, 0, -0.4)))
		Save.tally_up("chutes")
	else:
		me.swimming = false
		me.global_position = _to


## Why nobody should be shot out there right now, or "".
func blocked(me: Player, at: Transform3D) -> String:
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = World.SOLID
	for far: float in [0.75, 1.5, 2.4]:
		query.transform = Transform3D(Basis.IDENTITY, at * (along(1.0) + Vector3(0, 0, -far)))
		if not me.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return "Something is in the way out there"
	return ""


## A free spot on the floor inside, near the opening.
func standing(me: Player, at: Transform3D) -> Vector3:
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.45
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	for spot: Vector2 in [Vector2(0, 0.75), Vector2(0, 1.2), Vector2(-0.5, 0.7), Vector2(0.5, 0.7), Vector2(0, 1.8), Vector2(-0.9, 1.4), Vector2(0.9, 1.4), Vector2(0, 0.45)]:
		var to := at * Vector3(spot.x, 0.05, spot.y)
		query.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * 0.8)
		if life.base.is_room(Pieces.cell_of(to + Vector3.UP * 0.2)) and me.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return to
	return Vector3.INF


func _say(me: Player, words: String) -> void:
	if Time.get_ticks_msec() - _said > 2500:
		_said = Time.get_ticks_msec()
		me.angler.message.emit(words)


## Rings in the skin as we go through, and a dripping coat for a while once we're in.
func after(me: Player, delta: float) -> void:
	var under := me.swimming
	if under != _wet_before:
		_wet_before = under
		for p: Base.Piece in life.doors:
			if p.node.global_position.distance_to(me.global_position) < 2.0 and p.parts.has("skin"):
				p.parts.skin.set_instance_shader_parameter("touched", Ocean.clock)
				if under:
					life.puff(me.global_position + Vector3.UP * 0.7)
				break
		if not under and life.behind_glass(me.global_position + Vector3.UP * 0.3):
			_drips = DRIPS
			_drip_left = 0.12
			WaterLooks.splash(life, me.global_position + Vector3.UP * 0.05, 1.3)
	if _drips > 0:
		_drip_left -= delta
		if _drip_left <= 0.0 and not under:
			_drips -= 1
			_drip_left = randf_range(0.35, 0.9)
			WaterLooks.splash(life, me.global_position + Vector3(randf_range(-0.25, 0.25), 0.04, randf_range(-0.25, 0.25)), 0.5)
			Sfx.play("drip", -17.0, randf_range(0.9, 1.3))


# ------------------------------------------------------------------ the lid on top

## Out through the lid of a room that breaks the surface, or back in by it.
static func lid_words(base: Base, p: Base.Piece, player: Player) -> String:
	if not p.parts.has("lid"):
		return ""
	return "E  Climb out on top" if base.is_room(Pieces.cell_of(player.global_position + Vector3.UP * 0.2)) else "E  Climb in"


static func through_lid(base: Base, p: Base.Piece, player: Player) -> void:
	var middle := p.at()
	if base.is_room(Pieces.cell_of(player.global_position + Vector3.UP * 0.2)):
		player.teleport(middle + Vector3(0, float(p.parts.lid) + 0.2, 0.62))
	else:
		player.teleport(middle + Vector3(0, 0.06, 0))
	player.swimming = false
	Sfx.play("door", -6.0, 0.9)
