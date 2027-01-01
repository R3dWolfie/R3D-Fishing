class_name BrassHands
extends RefCounted
## Paws at the lathe and the router when something is made by hand. Everything is one button: hold it and move the
## mouse for the chisel and the brush, hold it and let go in time for the clamps.

const SEND_EVERY := 0.1
const PER_PIXEL := 0.62              # of the thickest, times how fast the look turns
const NOTCH := 0.05                  # of the wheel
const BRUSH := 0.55                  # metres, the same way

var benches: Benches
var value := 1.0                     # the chisel's height, or how tight the clamp is
var brush := Vector2.ZERO
var _on := 0                         # the machine whose tool we hold
var _step := ""
var _until := -10.0
var _sent := -10.0
var _since := 0.0
var _close := 0.0


func busy() -> bool:
	return _on != 0 and Clock.now < _until and Clock.now > _until - 1.0


func using(id: int) -> bool:
	return busy() and _on == id


func machine() -> Base.Piece:
	return benches.base.pieces.get(_on)


func mouse(motion: Vector2) -> bool:
	if not busy() or not Controls.held("reel") or benches.world.me.frozen:
		return false
	var k := 0.0006 + 0.0038 * float(Settings.now.sensitivity)
	match _step:
		"turn": value = clampf(value - motion.y * k * PER_PIXEL, 0.0, 1.05)
		"dust":
			# To the right is to the right for whoever looks at it, from any side.
			var me := benches.world.me
			var p := machine()
			if p != null:
				var way := Vector3(motion.x, 0, motion.y).rotated(Vector3.UP, me.yaw - p.yaw) * k * BRUSH
				var half := BrassWork.PLANK * 0.5
				brush = (brush + Vector2(way.x, way.z)).clamp(-half, half)
	return true


func wheel(steps: int) -> bool:
	if not busy():
		return false
	if _step == "turn":
		value = clampf(value - steps * NOTCH, 0.0, 1.05)
	elif _step == "dust":
		brush.x = wrapf(brush.x + steps * 0.07, -BrassWork.PLANK.x * 0.5, BrassWork.PLANK.x * 0.5)
	return true


## While we work on it we look closely.
func lean(who: Player, delta: float) -> void:
	_close = move_toward(_close, 1.0 if busy() else 0.0, delta * 2.6)
	if _close > 0.0:
		who.camera.fov *= lerpf(1.0, 0.68, smoothstep(0.0, 1.0, _close))


# ------------------------------------------------------------------ looking at one

## True when it used the keys.
func piece(h: Hands, p: Base.Piece) -> bool:
	if p == null or h.player.swimming:
		return false
	if p.kind == PrintLooks.KIND:
		return _toy(h, p)
	if not BrassData.is_bench(p) or h.player.held in ["brush", "bucket", "paper_roller"] or h.player.building():
		return false
	var step := BrassWork.step(p)
	if step.is_empty():
		if not Ideas.has(BrassData.IDEA):
			return false
		if Controls.tapped("pick_piece"):
			h.wants_panel.emit(BrassPage.KIND, p.id)
			return true
		h.keys = "RMB  Make something by hand"
		return false
	h.cooking.using_kitchen = true           # the same click doesn't cast the rod
	h.keys = ""
	var j := BrassWork.job(p)
	var whose := BrassWork.holds(p)
	if whose != 0 and whose != h.player.id:
		h.prompt = "%s is working on it" % Net.name_of(whose)
		_on = 0
		return true
	match step:
		"done":
			_take(h, p)
		"carve":
			h.prompt = "It carves the %s, %d seconds to go" % [String(BrassData.THINGS[j.model].name).to_lower(), BrassWork.left(j)] if float(j.get("rate", 0.0)) > 0.0 else "Waits for sparks, or for somebody to stay near"
		"turn":
			if not _knows("turned", 4) or not using(p.id):
				h.prompt = "Follow the dots with the chisel"
			h.keys = "Hold LMB and move the mouse up or down"
			_tool(h, p, step)
		"clamp":
			h.prompt = "Clamp the plank, %d of 2\nLet go when the needle stands straight up" % (j.grips.size() + 1)
			if BrassData.metal(j.model):
				h.prompt = h.prompt.replace("the plank", "the brass")
			h.keys = "Hold LMB and let go in time"
			_tool(h, p, step)
		"dust":
			h.prompt = "Brush the dust away"
			h.keys = "Hold LMB and move the mouse"
			_tool(h, p, step)
	if BrassWork.early(p) and not using(p.id):
		h.keys += "    RMB  Take it off"
		if Controls.tapped("pick_piece"):
			benches.base.ask(p.id, "made_off")
			h.player.swing()
	return true


static func _knows(what: String, often: int) -> bool:
	return float(Save.tally.get(what, 0)) >= often


func _take(h: Hands, p: Base.Piece) -> void:
	var item := BrassWork.item_of(p)
	PrintLooks.learn(item)
	h.prompt = "E  Take the %s  %s" % [Items.name_of(item).to_lower(), "★".repeat(PrintData.read(item).stars)]
	if not Controls.tapped("interact"):
		return
	if not Save.room_for({item: 1}):
		h._say("Your pack is full")
		return
	benches.base.ask(p.id, "made_take")
	h.player.swing()


func _tool(h: Hands, p: Base.Piece, step: String) -> void:
	var j := BrassWork.job(p)
	if not Controls.held("reel"):
		if _on == p.id and _step == "clamp" and step == "clamp" and busy():
			benches.base.ask(p.id, "made_clamp", {"value": value})
			h.player.swing()
		_on = 0
		return
	if _on != p.id or _step != step:
		if step == "clamp" and not Controls.tapped("reel"):
			return                               # the second clamp wants a press of its own
		_on = p.id
		_step = step
		_since = Clock.now
		var paw: Array = j.get("paw", [])
		match step:
			"turn":
				value = float(paw[2]) if paw.size() == 4 else 1.0
				if (j.line as Array).is_empty():
					Save.tally_up("turned")
			"clamp": value = 0.0
			"dust": brush = Vector2(paw[2], paw[3]) if paw.size() == 4 else Vector2(0, BrassWork.PLANK.y * 0.4)
	_until = Clock.now + 0.3
	if step == "clamp":
		# It goes quickly until the jaw touches, and then it's hard work.
		var t := clampf((Clock.now - _since) / BrassWork.SQUEEZE, 0.0, 1.0)
		value = 1.0 - pow(1.0 - t, 1.5)
		h.player.shake = maxf(h.player.shake, 0.08 if value > BrassWork.SNUG + 0.19 else 0.0)
	elif step == "turn":
		h.player.shake = maxf(h.player.shake, 0.09 if benches.view.off(p) < -BrassWork.RIGHT * 1.6 else 0.0)
	if Clock.now - _sent >= SEND_EVERY or Clock.now < _sent:
		_sent = Clock.now
		benches.use(p, brush if step == "dust" else Vector2(value, 0.0))


# ------------------------------------------------------------------ one that stands at home

func _toy(h: Hands, p: Base.Piece) -> bool:
	var words := BrassToys.words(p)
	h.prompt = PrintLooks.words(p)
	if words.is_empty():
		return false
	h.prompt += "\nE  " + words
	if not Controls.tapped("interact"):
		return false
	benches.base.ask(p.id, "made_play")
	h.player.swing()
	return true
