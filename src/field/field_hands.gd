class_name FieldHands
extends RefCounted
## What the keys do on the tractor, beside it and at its shed.


## Aboard. True: nothing else gets the keys.
static func ride(h: Hands, t: Tractor) -> bool:
	var who := h.player
	var yard := t.yard
	var drives := t.crew[0] == who.id
	var held := t.berth == Ship.Berth.HELD
	var out := PackedStringArray()
	if t.berth == Ship.Berth.RISING:
		h.prompt = "Into the shed"
	elif drives:
		h.prompt = (_charge(t) if held else FieldWork.words(t)) + "\nE  Get out"
	else:
		h.prompt = "E  Get out"
	if drives:
		out.append_array(["W  Set off" if held else "W  Drive", "R  Next tool", "RMB  Trailer", "F  Lights", "Space  Horn"])
		if Controls.tapped("lamp"):
			yard.order(t.id, "lamp")
		elif Controls.tapped("turn"):
			yard.world.fields.ask("tool", t.id, 1)
			Sfx.play("fit_click", -10.0)
		elif Controls.tapped("up"):
			yard.world.fields.ask("horn", t.id)
		elif held and Controls.move_vector().y != 0.0 and h._cooldown <= 0.0:
			h._cooldown = 0.5
			yard.order(t.id, "launch")
	else:
		if t.crew[0] == 0:
			out.append("W  Take the wheel")
			if Controls.held("forward") and h._cooldown <= 0.0:
				h._cooldown = 0.5
				yard.order(t.id, "helm")
		out.append("RMB  Trailer")
		if h._snack():
			out.insert(0, "LMB  Eat")
	h.keys = "    ".join(out)
	if Controls.tapped("interact") and t.berth != Ship.Berth.RISING:
		yard.order(t.id, "leave")
	elif Controls.tapped("pick_piece"):
		h.wants_panel.emit("basket", t.id)
	elif not drives and h._snack() and Controls.tapped("reel"):
		who.eat_held()
	return true


static func _charge(t: Tractor) -> String:
	var shed := t.yard.dock_piece(t.dock)
	if t.jar >= 0.995:
		return "Charged, and the water barrel is full" if t.water >= 0.99 else "Charged. The water barrel is filling"
	var why := Lively.why(t.yard.world.base.power, shed) if shed != null else ""
	return why if not why.is_empty() else "Charging, %d%%" % int(t.jar * 100.0)


## Beside it: climb on, or look into the trailer. True when it used the keys.
static func beside(h: Hands, t: Tractor) -> bool:
	var full := not t.crew.has(0)
	h.prompt = "The tractor is full" if full else ("E  Drive the tractor" if t.crew[0] == 0 else "E  Ride along")
	h.prompt += "    RMB  Trailer"
	if t.berth == Ship.Berth.HELD:
		var shed := t.yard.dock_piece(t.dock)
		if shed != null:
			h.prompt = _charge(t) + "\n" + h.prompt
	if Controls.tapped("interact") and not full:
		t.yard.order(t.id, "board")
	elif Controls.tapped("pick_piece"):
		h.wants_panel.emit("basket", t.id)
	return true


## At the shed itself: ring for the tractor, or sell what's on the trailer.
static func shed(h: Hands, p: Base.Piece, go: bool) -> void:
	var yard := h.player.world.shipyard
	var t := yard.moored(p.id) as Tractor
	if t == null:
		var away := yard.home_ship(p.id)
		h.prompt = "Tractor shed"
		if away != null:
			h.prompt = "E  Ring for the tractor" if not away.occupied() else "Somebody is out with the tractor"
			if go and not away.occupied():
				yard.order(p.id, "bell")
		return
	var list := TractorShed.load_of(p, t.items)
	var sold := TractorShed.sold_today(p)
	if not list.is_empty():
		h.prompt = "E  Sell %d off the trailer, $%d\nThe market boat takes %d of each a day, %d in all" % [TractorShed.count(list), TractorShed.worth(list), TractorShed.OF_EACH, TractorShed.IN_ALL]
		if go:
			yard.world.fields.ask("sell", p.id)
	elif t.items.keys().any(TractorShed.takes):
		h.prompt = "The market boat has enough of that for today"
	else:
		var n := TractorShed.count(PackOrder.only(sold, func(item: String) -> bool: return item != "day"))
		h.prompt = _charge(t) + ("\nA load of vegetables can be sold here" if n == 0 else "\nSold today: %d of %d" % [n, TractorShed.IN_ALL])
