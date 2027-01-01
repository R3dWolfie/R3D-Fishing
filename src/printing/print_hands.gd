class_name PrintHands
extends RefCounted
## Paws at the shop's printer. One line says what comes next: pick something, hold the button and turn the knob
## while the first layer goes down, take it off when it's done, and give it a pat when it wobbles.

const SEND_EVERY := 0.1
const PER_PIXEL := 1.5               # times how fast the look turns
const NOTCH := 0.10                  # of the wheel

var printers: Printers
var value := 0.0                     # our knob, -1 all the way down to 1 all the way up
var _on := 0                         # the printer whose knob we hold
var _until := -10.0
var _sent := -10.0
var _patted := -10.0
var _close := 0.0


## Our paw is on a knob.
func busy() -> bool:
	return _on != 0 and Clock.now < _until and Clock.now > _until - 1.0


func turning(id: int) -> bool:
	return busy() and _on == id


func machine() -> Base.Piece:
	return printers.base.pieces.get(_on)


## The mouse belongs to the knob while the button is down: up is up.
func mouse(motion: Vector2) -> bool:
	if printers.world.benches.hands.mouse(motion) or printers.world.claw.hands.mouse(motion):
		return true
	if not busy() or not Controls.held("reel") or printers.world.me.frozen:
		return false
	_move(-motion.y * (0.0006 + 0.0038 * float(Settings.now.sensitivity)) * PER_PIXEL)
	return true


## So does the wheel, instead of the hotbar.
func wheel(steps: int) -> bool:
	if printers.world.benches.hands.wheel(steps) or printers.world.claw.hands.wheel(steps):
		return true
	if not busy():
		return false
	_move(-steps * NOTCH)
	return true


## While we turn the knob we look closely.
func lean(who: Player, delta: float) -> void:
	printers.world.benches.hands.lean(who, delta)
	printers.world.claw.hands.lean(who, delta)
	_close = move_toward(_close, 1.0 if busy() else 0.0, delta * 2.6)
	if _close > 0.0:
		who.camera.fov *= lerpf(1.0, 0.64, smoothstep(0.0, 1.0, _close))


func _move(by: float) -> void:
	value = clampf(value + by, -1.0, 1.0)


static func _knows(what: String, often: int) -> bool:
	return float(Save.tally.get(what, 0)) >= often


# ------------------------------------------------------------------ looking at one

## True when the printer used the keys.
func piece(h: Hands, p: Base.Piece) -> bool:
	if p == null or h.player.swimming:
		return false
	# Others that are worked the same way: the lathe and the router (src/brass), the claw machine (src/claw).
	if printers.world.benches.hands.piece(h, p) or printers.world.claw.hands.piece(h, p):
		return true
	if p.kind == PrintLooks.KIND:
		return false
	if not PrintWork.ours(p.kind) or h.player.held in ["brush", "bucket", "paper_roller"] or h.player.building() and h.builder.kind in ["power_cable", TidyData.LINE, FairyLights.KIND]:
		return false
	var go := Controls.tapped("interact")
	var melts := h.player.held == "item" and not PrintWork.read_noodles(h.player.held_item).is_empty()
	var places := h.player.building() and h.builder.kind != "" and not (melts and PrintWork.job(p).is_empty())      # a click puts down what we hold
	if not places:
		h.cooking.using_kitchen = true           # the same click doesn't cast the rod
		h.keys = ""
	var j := PrintWork.job(p)
	var step: String = j.get("step", "")
	var name_: String = PrintWork.spec(p).name
	var sparks := PrintWork.sparks(printers.base, p) > 0.0
	match step:
		"done", "noodles":
			_take(h, p, go)
		_ when not sparks:
			h.prompt = "%s, needs sparks" % name_ if step == "" else "%s, waits for sparks" % name_
		"squirt":
			h.prompt = "It warms up"
		"first":
			_knob(h, p)
			return true
		"loose":
			h.prompt = "E  Put it back in place"
			if go and Clock.now - _patted > 0.4:
				_patted = Clock.now
				printers.base.ask(p.id, "shop_print_settle")
				h.player.swing()
		"grow":
			var left := PrintWork.left(p)
			h.prompt = "E  %s, %d seconds to go" % [PrintLooks.title(j.model, j.colors), left] if left > 1 else "E  Nearly done"
			_window(h, p, go)
		_:
			h.prompt = "E  Print something"
			_window(h, p, go)
			if not places:
				_melting(h, p)
	return h.player.held != "hammer" and (not places or go)


func _window(h: Hands, p: Base.Piece, go: bool) -> void:
	h.opens = true
	if go:
		h.wants_panel.emit(PrintPage.KIND, p.id)


func _take(h: Hands, p: Base.Piece, go: bool) -> void:
	var item := PrintWork.item_of(p)
	PrintLooks.learn(item)
	var it := PrintData.read(item)
	h.prompt = "E  Take the noodles" if it.is_empty() else "E  Take the %s  %s" % [PrintLooks.title(it.model, it.colors).to_lower(), "★".repeat(it.stars)]
	if not go:
		return
	if not Save.room_for({item: 1}):
		h._say("Your pack is full")
		return
	printers.base.ask(p.id, "shop_print_take")
	h.player.swing()


## Noodles in the paw, or a bucket that's full.
func _melting(h: Hands, p: Base.Piece) -> void:
	var held := h.player.held_item if h.player.held == "item" else ""
	if not PrintWork.read_noodles(held).is_empty() and Save.count(held) > 0:
		h.prompt = h.put_line("Melt the noodles", true)
		if h.puts_in(false):
			melt(h, p, held)
	elif PrintWork.bucket(p).size() >= PrintWork.BUCKET:
		h.keys = "RMB  Melt the full bucket into filament"
		if Controls.tapped("pick_piece"):
			if not Save.room_for({"filament": 1}):
				h._say("Your pack is full")
				return
			printers.base.ask(p.id, "shop_print_bucket")
			h.player.swing()
			Sfx.play("goods_squish", -8.0, 1.2)


func melt(h: Hands, p: Base.Piece, held: String) -> void:
	if PrintWork.melts(p, held) > 0 and not Save.room_for({"filament": PrintWork.melts(p, held)}):
		h._say("Your pack is full")
		return
	printers.melt(p, held)
	h.player.swing()
	Sfx.play("goods_squish", -8.0, 1.0)


# ------------------------------------------------------------------ the knob

func _knob(h: Hands, p: Base.Piece) -> void:
	h.cooking.using_kitchen = true
	var whose := PrintWork.holds(p)
	if whose != 0 and whose != h.player.id:
		h.prompt = "%s has the knob" % Net.name_of(whose)
		_on = 0
		return
	var off := printers.view.off(p) if turning(p.id) else 0.0
	if not _knows("first_layers", 4) or not turning(p.id):
		h.prompt = "Loops: turn it down. Scraping: turn it up" if turning(p.id) else "The first layer, it has to lie flat"
	h.keys = "Hold LMB and move the mouse up or down"
	if not Controls.held("reel"):
		_on = 0
		return
	if _on != p.id:
		_on = p.id
		_until = Clock.now + 0.3
		var knob: Array = PrintWork.job(p).get("knob", [])
		value = float(knob[2]) if knob.size() == 3 else 0.0
		if (PrintWork.job(p).line as Array).is_empty():
			Save.tally_up("first_layers")
	_until = Clock.now + 0.3
	h.player.shake = maxf(h.player.shake, 0.10 if off < -PrintWork.RIGHT else 0.0)
	if Clock.now - _sent >= SEND_EVERY or Clock.now < _sent:
		_sent = Clock.now
		printers.turn(p, value)
