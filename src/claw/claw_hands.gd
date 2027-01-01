class_name ClawHands
extends RefCounted
## Paws at the claw machine. Hold the button and move the mouse to steer, let go and it comes down. It swings while
## it moves, and where it hangs when you let go is where it lands.

const SEND_EVERY := 0.1
const PER_PIXEL := 0.50              # metres, times how fast the look turns

var claw: ClawMachine
var aim := Vector2.ZERO              # where we want it
var at := Vector2.ZERO               # where it is
var sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _last := Vector2.ZERO            # how fast it went a moment ago
var _on := 0
var _until := -10.0
var _sent := -10.0
var _close := 0.0


func busy() -> bool:
	return _on != 0 and Clock.now < _until and Clock.now > _until - 1.0


func using(id: int) -> bool:
	return busy() and _on == id


func machine() -> Base.Piece:
	return claw.world.base.pieces.get(_on)


func mouse(motion: Vector2) -> bool:
	if not busy() or not Controls.held("reel") or claw.world.me.frozen:
		return false
	var p := machine()
	if p != null:
		var way := Vector3(motion.x, 0, motion.y).rotated(Vector3.UP, claw.world.me.yaw - p.yaw) * (0.0006 + 0.0038 * float(Settings.now.sensitivity)) * PER_PIXEL
		aim = (aim + Vector2(way.x, way.z)).clamp(-ClawData.HALF, ClawData.HALF)
	return true


## Without a mouse that moves: to the side with the wheel.
func wheel(steps: int) -> bool:
	if not busy():
		return false
	aim.x = clampf(aim.x + steps * 0.06, -ClawData.HALF.x, ClawData.HALF.x)
	return true


func lean(who: Player, delta: float) -> void:
	_close = move_toward(_close, 1.0 if busy() else 0.0, delta * 2.0)
	if _close > 0.0:
		who.camera.fov *= lerpf(1.0, 0.82, smoothstep(0.0, 1.0, _close))


## True when it used the keys.
func piece(h: Hands, p: Base.Piece) -> bool:
	if p == null or p.kind != ClawData.KIND or h.player.held in ["brush", "bucket", "paper_roller"] or h.player.held == "hammer":
		return false
	h.cooking.using_kitchen = true           # the same click doesn't cast the rod
	h.keys = ""
	var play := ClawData.play(p)
	var mine: bool = int(play.get("who", 0)) == h.player.id
	if _on == p.id:
		_steer(h, p, play, mine)
		return true
	var held := h.player.held_item if h.player.held == "item" and PrintData.is_one(h.player.held_item) else ""
	var n := ClawData.filled(p).size()
	if not held.is_empty():
		h.prompt = h.put_line("Put it in, %d of %d" % [n + 1, ClawData.MOST], true) if n < ClawData.MOST else "It's full"
		if n < ClawData.MOST and h.puts_in(Controls.tapped("interact")):
			claw.world.base.kitchen.exchange(p, "serve", ClawData.LANE, held, 0)
			h.player.swing()
		return true
	if not play.is_empty():
		h.prompt = "" if mine else "%s is trying" % (Net.name_of(play.who) if int(play.who) > 0 else _visitor(play.visit))
		return true
	var quiet := claw.quiet(p)
	var today: Dictionary = p.data.get("today", {})
	h.prompt = "Claw machine, %d in it" % n
	if int(today.get("day", -1)) == Clock.day() and int(today.get("sum", 0)) > 0:
		h.prompt += ", $%d today" % today.sum
	if not quiet.is_empty():
		h.prompt = quiet
	else:
		h.keys = "Hold LMB and move the mouse, let go to drop"
		if Controls.tapped("reel"):
			_on = p.id
			_until = Clock.now + 0.4
			at = ClawData.HOME
			aim = at
			sway = Vector2.ZERO
			_sway_v = Vector2.ZERO
			_last = Vector2.ZERO
			claw.ask(p.id, "start")
			h.player.swing()
			return true
	if n > 0:
		h.keys += ("    " if h.keys else "") + "RMB  Take one out"
		if Controls.tapped("pick_piece"):
			if not Save.room_for({ClawData.slots(p)[ClawData.filled(p)[-1]].item: 1}):
				h._say("Your pack is full")
				return true
			claw.ask(p.id, "out")
			h.player.swing()
	return true


func _visitor(visit: int) -> String:
	return CafePeople.name_of(claw.world.print_shop.visits[visit].who) if claw.world.print_shop.visits.has(visit) else "Somebody"


func _steer(h: Hands, p: Base.Piece, play: Dictionary, mine: bool) -> void:
	var ours: bool = mine and play.get("phase", "") == "move"
	if not Controls.held("reel") or mine and not ours or not play.is_empty() and not mine:
		if Controls.held("reel"):
			_on = 0                              # the time was up, or somebody was quicker
			return
		claw.ask(p.id, "drop", at + sway)
		_on = 0
		return
	_until = Clock.now + 0.4
	h.prompt = ""
	h.keys = "Let go and it comes down"
	if not ours:
		return                                   # the host hasn't said yes yet
	var delta := h.player.get_physics_process_delta_time()
	var was := at
	at = at.move_toward(aim, ClawData.SPEED * delta)
	# A weight on a string: it stays behind, and then it swings on.
	var push := (at - was) / maxf(delta, 0.001)
	_sway_v += (-sway * 62.0 - _sway_v * 2.6) * delta - (push - _last)
	_last = push
	sway = (sway + _sway_v * delta).limit_length(ClawData.SWAY)
	if Clock.now - _sent >= SEND_EVERY or Clock.now < _sent:
		_sent = Clock.now
		claw.move(p.id, at)
