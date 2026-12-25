class_name Sleds
extends Node3D
## A tray, a slope, and somebody in front of you. Whoever sits in front steers a little, the rest is
## the hill. The one in front works out where the tray goes and everybody follows them, so nothing
## more is sent than who sits on it. It never goes into walls, trees or the sea: it turns aside or
## stops in a heap of soft snow.

const PULL := 7.6                    # what the slope does, metres a second squared
const SNOW_DRAG := 0.40
const AIR := 0.034                   # grows with the square of the speed
const GRASS := 2.7
const BRAKE := 4.2
const PUSH := 2.4                    # with two paws, up to PADDLE
const PADDLE := 1.7
const TURNS := 1.55                  # radians a second
const FASTEST := 11.0
const FALL := 13.0
const SKID := 0.62                   # half as long as the tray is felt to be
const REACH := 3.2
const FRONT := [Vector3(0, 0, 0.12), Vector3(0, 0, -0.33)]      # where somebody sits alone, and with a friend
const BEHIND := Vector3(0, 0, 0.66)
const LOW := 0.24                    # our eyes are closer to the snow
const LIFT := -0.06                 # a body that sits: its foot is this far over the wood


## One tray that's out. The front one's number is its own.
class Tray:
	var front := 0
	var back := 0
	var paint := 1
	var turn := 0.0                  # which way it points
	var at := Vector3.INF            # shown
	var lean := Basis.IDENTITY
	var pace := 0.0
	var node: MeshInstance3D
	var went := 0.0
	var hiss: AudioStreamPlayer3D
	var flew := 0.0


var snow: Snow
var trays := {}                      # front peer -> Tray
var _at := Vector3.ZERO              # ours, on the ground
var _go := Vector2.ZERO
var _up := 0.0                       # how fast we rise or fall
var _over := 0.0                     # how far above the snow
var _turn := 0.0
var _still := 0.0
var _held := true                    # both paws in the snow: it waits for a friend, and for a push
var _looked := 0.0                   # how far our eyes turned with the tray
var _spot := Vector3.INF             # snow a tray could go down on
var _was := Vector3.INF              # where we put ourselves last
var _bent: Array = []                # bodies that sit on one, to be put right afterwards


func reset() -> void:
	for t: Tray in trays.values():
		if is_instance_valid(t.node):
			t.node.queue_free()
	trays.clear()
	_spot = Vector3.INF


func send_to(peer: int) -> void:
	for t: Tray in trays.values():
		_sits.rpc_id(peer, t.front, t.back, t.paint, t.turn)


## The tray this player sits on, or null.
func on(peer: int) -> Tray:
	if trays.has(peer):
		return trays[peer]
	for t: Tray in trays.values():
		if t.back == peer:
			return t
	return null


# ------------------------------------------------------------------ our own paws

func keys(_p: Player) -> String:
	return "LMB  Sit down on it" if _spot.is_finite() else ""


func _holds(p: Player) -> bool:
	return p.held == "item" and p.held_item == SnowThings.TRAY


func first(h: Hands, _delta: float) -> bool:
	var p := h.player
	var t := on(p.id)
	if t != null:
		h.prompt = "E  Get up"
		if t.front == p.id:
			h.keys = "W  Push off" if _held else "A, D  Steer    S  Brake"
		if Controls.tapped("interact") or Controls.tapped("up") or Controls.tapped("take_down"):
			_ask_up.rpc_id(1)
		return true
	if not snow._free(p) or p.building():
		return false
	var there := _look_at(p)
	if there != null:
		h.prompt = "E  Sit behind %s" % Net.name_of(there.front)
		if Controls.tapped("interact"):
			_ask_behind.rpc_id(1, there.front)
		return true
	return false


func hands(h: Hands, _delta: float) -> bool:
	var p := h.player
	_spot = Vector3.INF
	if not _holds(p) or not snow._free(p):
		return false
	if snow._look_at(p) != 0:
		return false
	var ground := p.global_position + Basis(Vector3.UP, p.yaw) * Vector3.FORWARD * 0.7
	ground.y = snow.world.terrain.height(ground.x, ground.z)
	var why := why_not(p, ground)
	if why.is_empty():
		_spot = ground
	elif Controls.tapped("reel"):
		p.angler.message.emit(why)
		return true
	if _spot.is_finite() and Controls.tapped("reel"):
		_ask_sit.rpc_id(1, _spot, p.yaw)
		return true
	return false


func why_not(p: Player, ground: Vector3) -> String:
	if SeasonSky.snow < 0.03:
		return "It slides on snow. That's in winter"
	if not snow.lies(ground) or absf(p.global_position.y - ground.y) > 0.9:
		return "It needs snow under it. There's always some on the hill"
	if snow._clear(ground + Vector3.UP * 0.1, Vector3.UP * 0.05, 0.45) < 0.5:
		return "There's no room for it here"
	return ""


## A friend on a tray with room behind them, if we look at them or their tray.
func _look_at(p: Player) -> Tray:
	var eye := p.eye()
	var look := p.look_basis() * Vector3.FORWARD
	for t: Tray in trays.values():
		if t.back != 0 or not t.at.is_finite() or t.pace > 1.2:
			continue
		var to := t.at + Vector3.UP * 0.45 - eye
		if to.length() < REACH and look.angle_to(to) < 0.42:
			return t
	return null


# ------------------------------------------------------------------ the host

@rpc("any_peer", "reliable", "call_local")
func _ask_sit(at: Vector3, turn: float) -> void:
	var peer := Net.sender()
	if not at.is_finite() or not is_finite(turn) or snow._who(peer, at) == null or on(peer) != null or not snow.lies(at):
		return
	if snow.has_snow(peer):
		snow._paws_are.rpc(peer, 0)
	# The rim is painted like their scarf.
	var worn: Array = Net.character_of(Net.roster.get(peer, {})).wear.get("neck", ["", 1])
	_sits.rpc(peer, 0, int(worn[1]), wrapf(turn, -PI, PI))


@rpc("any_peer", "reliable", "call_local")
func _ask_behind(front: int) -> void:
	var peer := Net.sender()
	var t: Tray = trays.get(front)
	if t == null or t.back != 0 or on(peer) != null or front == peer:
		return
	var friend: Player = snow.world.players.get(front)
	if friend == null or snow._who(peer, Together.where(friend), REACH + 1.4) == null:
		return
	_sits.rpc(front, peer, t.paint, t.turn)


@rpc("any_peer", "reliable", "call_local")
func _ask_up() -> void:
	if not multiplayer.is_server():
		return
	var t := on(Net.sender())
	if t == null:
		return
	if t.front == Net.sender():
		_gets_up.rpc(t.front)
	else:
		_sits.rpc(t.front, 0, t.paint, t.turn)


## Host: whoever is gone, asleep or in the sea isn't on a tray any more.
func _physics_process(_delta: float) -> void:
	if not Net.active or not snow.world.hosting or Engine.get_physics_frames() % 15 != 0:
		return
	for t: Tray in trays.values().duplicate():
		var a: Player = snow.world.players.get(t.front)
		var c: Player = snow.world.players.get(t.back)
		if a == null or a.frozen or a.asleep or a.swimming or a.boat() != null:
			_gets_up.rpc(t.front)
		elif t.back != 0 and (c == null or c.frozen or c.asleep or c.boat() != null):
			_sits.rpc(t.front, 0, t.paint, t.turn)


# ------------------------------------------------------------------ everybody hears

@rpc("authority", "reliable", "call_local")
func _sits(front: int, back: int, paint: int, turn: float) -> void:
	var t: Tray = trays.get(front)
	var fresh := t == null
	if fresh:
		t = Tray.new()
		t.front = front
		t.turn = turn
		trays[front] = t
	var was := t.back
	t.back = back
	t.paint = clampi(paint, 0, Wardrobe.COLORS.size() - 1)
	var me := snow.world.me
	if me == null:
		return
	var p: Player = snow.world.players.get(front)
	if fresh and p != null and not Net.dedicated:
		Sfx.play_at("snow_pat", p.global_position, -4.0, 0.7, 24.0)
	if fresh and me.id == front:
		_go = Vector2.ZERO
		_up = 0.0
		_over = 0.0
		_still = 0.0
		_held = true
		_turn = turn
		_looked = 0.0
		_at = me.global_position + Vector3(-sin(turn), 0, -cos(turn)) * 0.6
		_at.y = _high(_at.x, _at.z)
		_down(me)
	elif back == me.id and was != back:
		_looked = 0.0
		_down(me)
	elif was == me.id and back != was:
		_stand(me, t)


@rpc("authority", "reliable", "call_local")
func _gets_up(front: int) -> void:
	var t: Tray = trays.get(front)
	if t == null:
		return
	trays.erase(front)
	if is_instance_valid(t.node):
		t.node.queue_free()
	var me := snow.world.me
	if me != null and (me.id == front or me.id == t.back):
		_stand(me, t)


func _down(me: Player) -> void:
	me.sitting = true
	_was = Vector3.INF
	me._homely_seat = null
	me.velocity = Vector3.ZERO
	me.rest_paws()
	me._sway.clear()


func _stand(me: Player, t: Tray) -> void:
	me.sitting = false
	var base := _at if t.front == me.id else (t.at if t.at.is_finite() else me.global_position)
	var turn := _turn if t.front == me.id else t.turn
	if me.global_position.distance_to(base) > 4.0:
		me.take_up_again()                       # we're somewhere else already
		return
	# Beside it, on the side where there's room.
	var best := me.global_position + Vector3.UP * 0.1
	for side: float in [1.0, -1.0, 0.0]:
		var spot := base + Basis(Vector3.UP, turn) * Vector3(0.95 * side, 0, 0.1 if t.front == me.id else 0.6)
		spot.y = _high(spot.x, spot.z) + 0.06
		if snow._clear(spot, Vector3.UP * 0.05, 0.36) > 0.5:
			best = spot
			break
	me.teleport(best)
	me.take_up_again()


# ------------------------------------------------------------------ down we go

func _high(x: float, z: float) -> float:
	return snow.world.terrain.height(x, z)


## The snow as the whole tray feels it, so the corners of the land are round: {y, down, up}
func _ground(at: Vector3) -> Dictionary:
	var f := _high(at.x, at.z - SKID)
	var b := _high(at.x, at.z + SKID)
	var l := _high(at.x - SKID, at.z)
	var r := _high(at.x + SKID, at.z)
	return {"y": (f + b + l + r + _high(at.x, at.z) * 2.0) / 6.0, "down": Vector2(l - r, f - b) / (SKID * 2.0), "up": Vector3(l - r, SKID * 2.0, f - b).normalized()}


## True while we sit on one: it says where we are.
func riding(p: Player, delta: float) -> bool:
	var t := on(p.id)
	if t == null:
		return false
	if p.frozen or _was.is_finite() and p.global_position.distance_to(_was) > 4.0:
		if not p.frozen:
			_was = Vector3.INF
			_ask_up.rpc_id(1)                     # somebody put us somewhere else
		return false
	p.swimming = false
	p.climbing = false
	if t.front == p.id:
		_slide(p, t, delta)
	else:
		var friend: Player = snow.world.players.get(t.front)
		if friend == null or not t.at.is_finite():
			return true
		p.global_position = seat(t, false)
		_turn_eyes(p, t.turn)
	_was = p.global_position
	p.velocity = Vector3.ZERO
	p._breathe(delta)
	p._get_hungry(delta)
	return true


## We look where the tray goes unless we look round ourselves.
func _turn_eyes(p: Player, turn: float) -> void:
	if _looked == 0.0:
		_looked = turn
	p.yaw = wrapf(p.yaw + angle_difference(_looked, turn), -PI, PI)
	_looked = turn


func _slide(p: Player, t: Tray, delta: float) -> void:
	var steer := float(Controls.held("right")) - float(Controls.held("left")) if not Controls.menu_open else 0.0
	var on_it := _ground(_at)
	var down: Vector2 = on_it.down
	var fast := _go.length()
	var ahead := Vector2(-sin(_turn), -cos(_turn))
	var white := snow.lies(_at)
	if _held:
		_go = Vector2.ZERO
		_turn = wrapf(_turn - steer * TURNS * 0.5 * delta, -PI, PI)
		if not Controls.menu_open and Controls.held("forward"):
			_held = false
			_go = ahead * 1.3
			Sfx.play("snow_roll", -6.0, 0.9)
	elif _over <= 0.02:
		# The last bit of beach holds it, however it slopes: nobody slides into the sea.
		_go += down * PULL * smoothstep(0.30, 0.90, _at.y) / (1.0 + down.length_squared() * 0.6) * delta
		_go = _go.move_toward(Vector2.ZERO, ((SNOW_DRAG if white else GRASS) + AIR * fast * fast) * delta)
		if not Controls.menu_open and Controls.held("back"):
			_go = _go.move_toward(Vector2.ZERO, BRAKE * delta)
			_held = _go.length() < 0.35
		if not Controls.menu_open and Controls.held("forward") and _go.dot(ahead) < PADDLE:
			_go += ahead * PUSH * delta
		# The edges bite: what goes sideways gets less, and the rest follows the front.
		var along := ahead * _go.dot(ahead)
		_go = along + (_go - along) * exp(-2.6 * delta)
		_turn = wrapf(_turn - steer * TURNS * clampf(fast / 2.2, 0.25, 1.0) * delta, -PI, PI)
		if fast > 0.7 and steer == 0.0:
			_turn = lerp_angle(_turn, atan2(-_go.x, -_go.y), 1.0 - exp(-1.5 * delta))
		elif fast <= 0.7 and down.length() > 0.12 and steer == 0.0:
			_turn = lerp_angle(_turn, atan2(-down.x, -down.y), 1.0 - exp(-0.8 * delta))
	else:
		_turn = wrapf(_turn - steer * TURNS * 0.35 * delta, -PI, PI)
	_go = _go.limit_length(FASTEST)
	_mind(delta)
	var go := Vector3(_go.x, 0, _go.y) * delta
	var free := snow._clear(_at + Vector3.UP * (0.12 + _over), go, 0.44) if go.length() > 0.0001 else 1.0
	if free < 0.98:
		if _go.length() > 1.4:
			_soft_stop(p)
		_go *= 0.0 if _go.length() < 3.0 else 0.25
	var before := _at.y + _over
	_at += go * free
	var under := _ground(_at)
	_at.y = under.y
	# Where the land drops away faster than we fall we're in the air for a moment.
	_up = maxf(_up - FALL * delta, -9.0)
	var high := before + _up * delta
	if high <= under.y + 0.012:
		if _up < -2.2 and _over > 0.03:
			_bump(p, -_up)
		_up = clampf((under.y - before) / maxf(delta, 0.001), -7.0, 5.0)
		_over = 0.0
	else:
		_over = high - under.y
	fast = _go.length()
	t.turn = _turn
	t.pace = fast
	_still = _still + delta if fast < 0.2 else 0.0
	p.global_position = _seat_at(_at + Vector3.UP * _over, _lean_of(under.up, _turn), t.back != 0, true)
	_turn_eyes(p, _turn)


## Something ahead: away from it to whichever side is free, and slower. The sea and the end of the
## snow are the same.
func _mind(delta: float) -> void:
	var fast := _go.length()
	if fast < 0.6:
		return
	var far := fast * 0.85 + 0.7
	var way := Vector3(_go.x, 0, _go.y) / fast
	var up := Vector3.UP * (0.20 + _over)
	var hill := _slope_along(_at, way, far)
	var ahead := snow._clear(_at + up, way * far + hill, 0.46)
	if ahead < 0.98:
		var l := way.rotated(Vector3.UP, 0.55)
		var r := way.rotated(Vector3.UP, -0.55)
		var left := snow._clear(_at + up, l * far + _slope_along(_at, l, far), 0.46)
		var right := snow._clear(_at + up, r * far + _slope_along(_at, r, far), 0.46)
		var to := 1.0 if left > right + 0.02 else (-1.0 if right > left + 0.02 else 1.0)
		var turn := to * 2.3 * (1.0 - ahead) * delta
		_go = _go.rotated(-turn)
		_turn = wrapf(_turn + turn, -PI, PI)
		if maxf(left, right) < 0.95 or ahead < 0.45:
			_go = _go.move_toward(Vector2.ZERO, fast * fast / maxf(far * ahead, 0.35) * 0.62 * delta)
	var there := _at + way * (fast * 0.75 + 0.6)
	if _high(there.x, there.z) < 0.50:
		_go = _go.move_toward(Vector2.ZERO, (5.0 + fast * 1.2) * delta)
		if _high(_at.x, _at.z) < 0.34:
			_go = Vector2.ZERO
	if Vector2(there.x, there.z).length() > SeaMap.EDGE - 6.0:
		_go = _go.move_toward(Vector2.ZERO, 14.0 * delta)


## The way there along the ground, so a slope isn't taken for a wall.
func _slope_along(at: Vector3, way: Vector3, far: float) -> Vector3:
	var to := at + way * far
	return Vector3.UP * (_high(to.x, to.z) - _high(at.x, at.z))


func _soft_stop(p: Player) -> void:
	p.shake = maxf(p.shake, 0.30)
	Sfx.play("snow_puff", -4.0, 0.7)
	_whump.rpc(_at + Vector3(_go.x, 0, _go.y).normalized() * 0.8, 26)


func _bump(p: Player, hard: float) -> void:
	p.shake = maxf(p.shake, clampf(hard * 0.09, 0.15, 0.55))
	p.kick.x -= 0.02 * hard * 0.3
	Sfx.play("snow_bump", -5.0 + minf(hard, 6.0) * 0.5, randf_range(0.92, 1.05))
	_whump.rpc(_at, 12)


## Everybody sees the heap it stops in, and the snow that jumps when it comes down.
@rpc("any_peer", "unreliable", "call_local")
func _whump(at: Vector3, n: int) -> void:
	if Net.dedicated or not at.is_finite() or snow.world.me == null or on(Net.sender()) == null or snow.world.me.global_position.distance_to(at) > 70.0:
		return
	snow.fx.puff(at + Vector3.UP * 0.15, clampi(n, 1, 30), Vector3.UP * 1.6, 2.0, 0.055)
	if Net.sender() != snow.world.me.id:
		Sfx.play_at("snow_puff" if n > 20 else "snow_bump", at, -6.0, 0.8, 34.0)


# ------------------------------------------------------------------ where it is and who sits where

static func _lean_of(up: Vector3, turn: float) -> Basis:
	var ahead := Vector3(-sin(turn), 0, -cos(turn))
	var z := -(ahead - up * ahead.dot(up)).normalized()
	return Basis(up.cross(z).normalized(), up, z)


## Where somebody's feet are, as players and critters count it, when the tray is here.
func _seat_at(at: Vector3, lean: Basis, two: bool, front: bool) -> Vector3:
	return at + lean * ((FRONT[1 if two else 0] if front else BEHIND) + Vector3.UP * LIFT)


func seat(t: Tray, front: bool) -> Vector3:
	return _seat_at(t.at, t.lean, t.back != 0, front)


## How much lower our eyes are, and how much wider they open: for Player's camera.
func view(p: Player, _delta: float) -> void:
	var t := on(p.id)
	if t == null:
		return
	var much: float = Settings.now.shake
	# Our head is where the slope puts it, and from behind we look past the one in front.
	var beside := Vector3(0.34, 0.16, -0.10) if t.back == p.id else Vector3.ZERO
	p.camera.global_position += t.lean * (Vector3.UP * (Player.EYE - LOW) + beside) - Vector3.UP * Player.EYE
	p.camera.fov += clampf((t.pace - 2.0) * 1.7, 0.0, 13.0) * much
	if t.pace > 3.0 and much > 0.0:
		var rough := minf(t.pace * 0.0009, 0.008) * much
		p.camera.global_position += Vector3(0, sin(Clock.now * 41.0) * rough, 0)


func pose(delta: float) -> void:
	for t: Tray in trays.values():
		var p: Player = snow.world.players.get(t.front)
		if p == null:
			continue
		_show(t, p, delta)
	_sounds()
	_bent = _bent.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	for c: Critter in _bent.duplicate():
		if not trays.values().any(func(t: Tray) -> bool: return _of(t.front, c) or _of(t.back, c)):
			ClosePose.let_be(c)
			_bent.erase(c)


func _of(peer: int, c: Critter) -> bool:
	var p: Player = snow.world.players.get(peer)
	return p != null and (p._critter == c or p._shadow == c)


func _show(t: Tray, p: Player, delta: float) -> void:
	if not is_instance_valid(t.node):
		t.node = MeshInstance3D.new()
		t.node.mesh = SnowLooks.tray(Wardrobe.color(t.paint))
		t.node.material_override = Critter.felt()
		add_child(t.node)
	var before := t.at
	var foot := p.get_global_transform_interpolated().origin if p.local else p.global_position
	# Out of where they sit follows where the tray is.
	var flat := foot - Basis(Vector3.UP, t.turn) * (FRONT[1 if t.back != 0 else 0] as Vector3)
	var under := _ground(flat)
	if not p.local and before.is_finite():
		var went := (flat - before) * Vector3(1, 0, 1)
		var pace := went.length() / maxf(delta, 0.001)
		t.pace = lerpf(t.pace, minf(pace, 14.0), 1.0 - exp(-7.0 * delta))
		if t.pace > 0.9 and went.length() > 0.002:
			t.turn = lerp_angle(t.turn, atan2(-went.x, -went.z), 1.0 - exp(-6.0 * delta))
	var over := maxf(0.0, foot.y - float(under.y) - LIFT * float(under.up.y)) if not p.local else _over
	if over < 0.10 and not p.local:
		over = 0.0
	var lean := _lean_of(under.up, t.turn)
	t.lean = Basis(t.lean.get_rotation_quaternion().slerp(lean.get_rotation_quaternion(), 1.0 - exp(-14.0 * delta))) if before.is_finite() else lean
	t.at = Vector3(flat.x, float(under.y) + over, flat.z)
	t.node.global_transform = Transform3D(t.lean, t.at)
	_put(p, t, true)
	var friend: Player = snow.world.players.get(t.back)
	if friend != null:
		if not friend.local:
			friend.global_position = seat(t, false)
			friend.rotation.y = t.turn
		_put(friend, t, false)
	if over < 0.05:
		t.went += t.pace * delta
		if t.went > 0.42:
			t.went = 0.0
			for side: float in [-1.0, 1.0]:
				snow.fx.groove(t.at + t.lean * Vector3(0.34 * side, 0, 0.5), -t.lean.z, Vector2(0.24, 0.62), 0.75)
		_spray(t, delta)


## The one who sits there, leaning with the tray.
func _put(p: Player, t: Tray, front: bool) -> void:
	var place := Transform3D(t.lean, seat(t, front))
	for c: Critter in ([p._critter, p._shadow] if p.local else [p._critter]):
		if t.back != 0:
			ClosePose.lean_back(c)               # no room for tails, capes and bags between two
		if c not in _bent:
			_bent.append(c)
		c.global_transform = place
		c.be_still()
		c.sitting = true
		c.pace = 0.0
		c._body.position.z = 0.0
		ClosePose.feet_out(c, 1.62)
		if p.local and c.seen == Critter.Seen.INSIDE:
			continue
		if front:
			# Paws on the rope, up when it goes fast and it's fun.
			var glad := smoothstep(6.5, 8.5, t.pace) * (1.0 if t.back != 0 else 0.0)
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				var rope := t.node.global_transform * Vector3(0.12 * s, 0.42, -0.78)
				var up := place * Vector3(0.52 * s, 1.35, -0.12)
				ClosePose.arm_to(c, i, rope.lerp(up, glad if i == 1 else glad * 0.9), 1.0)
		else:
			# Round the one in front.
			for i in 2:
				var s := -1.0 if i == 0 else 1.0
				ClosePose.arm_to(c, i, place * Vector3(0.36 * s, 0.60, -0.50), 1.0)


## Two fans of snow beside the front, more in a curve.
func _spray(t: Tray, delta: float) -> void:
	if t.pace < 2.4 or not snow.lies(t.at):
		return
	t.flew += delta * t.pace * 5.5
	while t.flew > 1.0:
		t.flew -= 1.0
		var s := -1.0 if randf() < 0.5 else 1.0
		var out := t.lean * Vector3(s * randf_range(0.7, 1.5), randf_range(0.7, 1.7), -t.pace * 0.35)
		snow.fx.puff(t.at + t.lean * Vector3(0.50 * s, 0.05, randf_range(-0.6, 0.3)), 1, out, 0.35, 0.042)


func _sounds() -> void:
	for t: Tray in trays.values():
		if t.hiss == null or not is_instance_valid(t.hiss):
			t.hiss = AudioStreamPlayer3D.new()
			var round_: AudioStreamWAV = Sfx._streams["snow_slide"]
			round_.loop_mode = AudioStreamWAV.LOOP_FORWARD
			round_.loop_end = int(round_.get_length() * round_.mix_rate)
			t.hiss.stream = round_
			t.hiss.bus = "Effects"
			t.hiss.max_distance = 45.0
			t.hiss.unit_size = 9.0
			t.hiss.volume_db = -60.0
			t.node.add_child(t.hiss)
			t.hiss.play()
		var fast := clampf(t.pace / 8.0, 0.0, 1.0)
		t.hiss.volume_db = lerpf(-46.0, -7.0, sqrt(fast)) if t.pace > 0.3 else -60.0
		t.hiss.pitch_scale = 0.75 + 0.45 * fast


func paws_at(who: Player, want: Array[Vector3], sure: Array) -> void:
	var t := on(who.id)
	if t == null or not is_instance_valid(t.node):
		return
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		if t.front == who.id:
			want[i] = who._paws.to_local(t.node.global_transform * Vector3(0.14 * s, 0.50, -0.78)).normalized() * 0.84
		else:
			want[i] = Vector3(0.23 * s, -0.24, -0.62)
		sure[i] = true
