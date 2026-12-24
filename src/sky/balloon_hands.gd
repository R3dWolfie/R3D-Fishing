class_name BalloonHands
extends RefCounted
## What E, Space and the left mouse do aboard the Dandelion: the burner, the rim, and what
## goes over it.

const UNDER := 4.5                      # this close to where it lands somebody is "below"

static var _dock_at := -9.0


## Everything E and the keys do in the basket. True: nothing else gets them.
static func ride(h: Hands, ship: Balloon) -> bool:
	var who := h.player
	var yard := ship.yard
	var at_burner := ship.crew[0] == who.id and not who.deck.up
	var held := ship.berth == Ship.Berth.HELD
	var down := held or ship.landed or ship.gap < 1.2
	var stage := ship.dock_near() if at_burner and ship.berth == Ship.Berth.FREE else null
	var go := Controls.tapped("interact")
	if who.held != "item" or not (FindData.is_chart(who.held_item) or who.held_item in FindData.KITS):
		h.keys = keys(h, ship)
	if ship.berth == Ship.Berth.RISING:
		h.prompt = "Coming down onto the stage"
		return true
	if at_burner:
		if stage != null:
			h.prompt = "E  Land on the stage"
			if go:
				yard.order(ship.id, "dock")
		elif down:
			h.prompt = "E  Step out"
			if go:
				yard.order(ship.id, "leave")
		else:
			h.prompt = "E  Let go of the burner"
			if go:
				who.deck.stand(ship.spec.seats[0], ship)
				Sfx.play("click", -10.0, 0.8)
		if Balloon.wet() and not held and ship.gap > 0.6:
			h.prompt = "It stays low until the rain stops\n" + h.prompt
		if held and Controls.tapped("up") and h._cooldown <= 0.0:
			h._cooldown = 0.5
			yard.order(ship.id, "launch")
		elif Controls.tapped("lamp"):
			yard.order(ship.id, "lamp")
		if Controls.tapped("pick_piece"):
			h.wants_panel.emit("basket", ship.id)
		return true
	if who.angler.state != Angler.State.IDLE:
		return true                              # a line is out: E is for the net
	if StarScope.in_basket(h, ship, go):
		return true
	if not down and _over_the_rim(h, ship, go):
		return true
	if _burner_free(ship, who) and _at_burner(who, ship):
		h.prompt = "E  Take the burner"
		if go:
			who.take_bench(ship, 0)
		return true
	if down:
		h.prompt = "E  Step out"
		if go:
			yard.order(ship.id, "leave")
	if who.held == "item" and Controls.tapped("reel"):
		who.eat_held()
	elif Controls.tapped("pick_piece") and not (who.held == "rod"):
		h.wants_panel.emit("basket", ship.id)
	elif Controls.tapped("pick_piece"):
		h.wants_panel.emit("rod", 0)
	return true


static func keys(h: Hands, ship: Balloon) -> String:
	var who := h.player
	var out := PackedStringArray()
	if ship.crew[0] == who.id and not who.deck.up:
		if ship.berth == Ship.Berth.HELD:
			out.append("Space  Up and away")
		else:
			out.append("Space  Up    Ctrl  Down    WASD  Nudge")
		out.append("F  Lantern    RMB  Basket")
		return "    ".join(out)
	out.append("Space  Hop")
	if who.held == "rod":
		match who.angler.state:
			Angler.State.WAIT: out.append("LMB  Reel in    Wheel  Hook up and down")
			Angler.State.FIGHT: return "LMB  Hold to reel"
			_: out.append(("LMB  Cast    " if ship.can_fish(ship.rider(who.id)) else "") + "RMB  Rods")
	else:
		out.append("RMB  Basket")
	return "    ".join(out)


static func _burner_free(ship: Balloon, who: Player) -> bool:
	var other: Player = who.world.players.get(ship.crew[0])
	return ship.crew[0] == 0 or ship.crew[0] == who.id or other == null or other.deck.up


## Looking at the handle, the burner or the dial.
static func _at_burner(who: Player, ship: Balloon) -> bool:
	var look := who.look_basis() * Vector3.FORWARD
	for spot: Vector3 in [BalloonModel.HANDLE, BalloonModel.BURNER, BalloonModel.DIAL]:
		var to := ship.global_transform * spot - who.eye()
		if to.normalized().dot(look) > (0.93 if spot != BalloonModel.DIAL else 0.96):
			return true
	return false


# ------------------------------------------------------------------ over the rim

## Leaning out: a sandbag, or what we hold, for whoever is below.
static func _over_the_rim(h: Hands, ship: Balloon, go: bool) -> bool:
	var who := h.player
	if Balloon.leaning(who).length() < 0.35 or ship.gap < 3.0:
		return false
	var aloft := who.world.aloft
	var from := aloft.out_from(who)
	var friend := aloft.below(ship, aloft.lands(ship, from))
	var lines := PackedStringArray()
	if friend != null:
		var them := Net.name_of(friend.id)
		if who.held == "item" and who.held_item == CoupleThings.NOTE:
			lines.append("LMB  Write to %s" % them)
			if Controls.tapped("reel"):
				h.wants_panel.emit("letter", friend.id)
				return true
		elif who.held == "item" and HandOver.givable(who.held_item) and HandOver.has(who.held_item) > 0:
			lines.append("LMB  Let %s down to %s" % [HandOver.words(who.held_item, 1), them])
			if Controls.tapped("reel"):
				aloft.let_down(friend.id, who.held_item)
				return true
	if ship.bags > 0:
		lines.append("E  Drop a sandbag%s" % (" on %s" % Net.name_of(friend.id) if friend != null else ""))
		if go:
			aloft.drop_bag(ship, from)
	elif lines.is_empty():
		lines.append("The sandbags are gone. Land to fill them again")
	h.prompt = "\n".join(lines)
	return true


# ------------------------------------------------------------------ from outside

static func way_in(ship: Balloon) -> String:
	return "E  Climb into %s" % ship.title if ship.crew.has(0) else "%s is full" % ship.title


## The first step aboard: at the burner, or on our feet where there's room.
static func arrive(who: Player, ship: Balloon) -> void:
	var seat := ship.rider(who.id)
	var back := ship.yard.world.aloft.came_back(ship)
	who.yaw = wrapf(ship.rotation.y + ship.seat_turn(seat), -PI, PI)
	if back.is_finite():
		if back.y < 0.5 or seat != 0:
			who.deck.stand(back, ship)
	elif seat != 0:
		who.deck.stand(ship.spec.seats[seat], ship)
	Sfx.play("balloon_creak", -12.0, 1.1)
