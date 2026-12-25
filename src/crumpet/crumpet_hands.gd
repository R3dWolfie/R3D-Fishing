class_name CrumpetHands
extends RefCounted
## What E does on Crumpet and beside it: climb on, hold out a vegetable, pick an apple, sit in the
## puddle or in the grass, pet a small turtle, sit on its head and steer.

const ARM := 3.0
const SOAK := 9.0                      # seconds in the puddle until you're warm right through
const COMFORTS := 6                    # it's as good for you as a room this cosy

static var _soaked := 0.0
static var _told := false


## Everything that isn't sitting. True when that's what the keys are for now.
static func hands(h: Hands) -> bool:
	var who := h.player
	var c := who.world.crumpet
	if c.global_position.distance_squared_to(who.global_position) > 20.0 * 20.0:
		return false
	if who.world.shipyard.aboard(who.id) == c:
		return _aboard(h, c)
	if who.frozen or who.asleep or who.world.shipyard.aboard(who.id) != null and who._overboard > 0.0:
		return false
	if _pet(h, c) or _feed(h, c):
		return true
	if who.angler.state != Angler.State.IDLE or not _looks_at(who, c):
		return false
	h.prompt = "E  Climb onto Crumpet" if Save.crumpet.met else "E  Climb onto the old turtle"
	if Controls.tapped("interact"):
		c.climb_on(who)
	return true


## Is there turtle in front of us, close by, and nothing in between?
static func _looks_at(who: Player, c: Crumpet) -> bool:
	var space := c.drawn().affine_inverse()
	var from := space * who.eye()
	var look := (space.basis * (who.look_basis() * Vector3.FORWARD)).normalized()
	for i in range(1, 15):
		var t := i * 0.25
		if CrumpetHull.gap(from + look * t) < 0.1:
			var to := who.eye() + who.look_basis() * Vector3.FORWARD * maxf(t - 0.3, 0.1)
			return who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(who.eye(), to, who.collision_mask)).is_empty()
	return false


static func _go() -> bool:
	return Controls.tapped("interact")


static func _aboard(h: Hands, c: Crumpet) -> bool:
	var who := h.player
	if not who.deck.up:
		if c.rider(who.id) != 0:
			return true
		h.prompt = "E  Get up"
		h.keys = "W  Swim    A D  Turn    Shift  Faster"
		if Controls.tapped("lamp"):
			who.lamp = not who.lamp
			Sfx.play("click", -6.0)
		if _go() or Controls.tapped("up"):
			c.get_up()
		return true
	var held := "" if who.building() else h._held_keys()
	h.keys = held + "    Space  Hop" if held else "Space  Hop"
	if who.building() and Controls.tapped("reel"):
		h._say("Crumpet would rather not be built on")
	if not (_pet(h, c) or _feed(h, c) or _ashore(h, c) or _spots(h, c)) and who.held == "rod" and who.angler.state == Angler.State.IDLE and Controls.tapped("pick_piece"):
		h.wants_panel.emit("rod", 0)
	if h.prompt.begins_with("Crumpet is"):
		h.keys = "Space  Hop"                 # its turn, not ours
	elif who.held == "item" and Controls.tapped("reel"):
		who.eat_held()
	return true


## The small turtle we look at.
static func _pet(h: Hands, c: Crumpet) -> bool:
	var who := h.player
	var n := c.kids.aimed(who)
	if n < 0:
		return false
	h.prompt = "E  Pet %s" % CrumpetData.NAMES[n]
	if _go() and h._cooldown <= 0.0:
		h._cooldown = 0.6
		c.ask("pet", {"n": n})
		who.swing()
	return true


## Something green in our paw, and its face in front of us.
static func _feed(h: Hands, c: Crumpet) -> bool:
	var who := h.player
	if who.held != "item" or not CrumpetData.likes(who.held_item):
		return false
	# In front of it, from the water, a boat or a pier, or over its nose from on top.
	var to := c.drawn() * CrumpetHull.MOUTH - who.eye()
	if to.length() > Crumpet.ARM or to.normalized().dot(who.look_basis() * Vector3.FORWARD) < 0.62:
		return false
	if c.face.asleep():
		h.prompt = "Crumpet is asleep"
	elif c.face.busy():
		h.prompt = "Crumpet is chewing"
	else:
		h.prompt = "E  Give Crumpet the %s" % Items.name_of(who.held_item).to_lower()
		if _go() and h._cooldown <= 0.0:
			h._cooldown = 0.6
			c.offer("feed", who.held_item)
			who.swing()
	return true


## A pier, a beach or somebody's floor right beside it: over there with dry feet.
static func _ashore(h: Hands, c: Crumpet) -> bool:
	var who := h.player
	if CrumpetWalk.inside(Vector2(who.deck.at.x, who.deck.at.z), 1.9) and not CrumpetWalk.on_neck(who.deck.at) or who.angler.state != Angler.State.IDLE:
		return false
	var eye := who.eye()
	var hit := who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + who.look_basis() * Vector3.FORWARD * 4.2, World.SOLID))
	if hit.is_empty() or hit.normal.y < 0.7 or hit.position.y < Ocean.height(hit.position.x, hit.position.z) + 0.15:
		return false
	var to: Vector3 = hit.position + Vector3.UP * 0.035
	if CrumpetHull.gap(c.global_transform.affine_inverse() * (to + Vector3.UP * 0.6)) < 0.35 or not c.yard._exit_clear(eye, to):
		return false
	h.prompt = "E  Step over"
	if _go():
		who._overboard = 1.5
		c.ask("detach")
		who.step_off_ship(to)
		Sfx.play("step", -8.0)
	return true


## Its head, the tree, the puddle and the grass, whichever we look at.
static func _spots(h: Hands, c: Crumpet) -> bool:
	var who := h.player
	var space := c.drawn().affine_inverse()
	var from := space * (c.deck_pose(who.deck.at, true).origin + Vector3.UP * Player.EYE)
	var look := (space.basis * (who.look_basis() * Vector3.FORWARD)).normalized()
	if CrumpetWalk.on_head(who.deck.at):
		if who.deck.at.z < -12.7 and who.deck.pace.length() > 1.4 and c.face.since_sneeze() > 14.0 and h._cooldown <= 0.0:
			h._cooldown = 1.0
			c.ask("sneeze")                    # running over its nose tickles
		if c.steered():
			return true
		if c.fed < CrumpetData.LIFTS:
			h.prompt = "After %d vegetables it lets you steer. %d so far" % [CrumpetData.LIFTS, c.fed]
			return true
		h.prompt = "E  Sit down and steer"
		if _go() and h._cooldown <= 0.0:
			h._cooldown = 0.5
			who._seat_next = 0
			c.ask("head")
		return true
	var n := _apple(c, from, look)
	if n >= 0:
		h.prompt = "E  Pick a honey apple"
		if _go() and h._cooldown <= 0.0:
			h._cooldown = 0.4
			if Save.room_for({CrumpetData.APPLE: 1}):
				c.ask("apple", {"n": n})
				who.swing()
			else:
				h._say("Your pack is full")
		return true
	if c.ripe() == 0 and _past(from, look, CrumpetModel.tree_at() + Vector3(-1.2, 2.6, 0)) < 0.9:
		h.prompt = "No ripe apples left. More tomorrow"
		return true
	if look.y > -0.12 or who.angler.state != Angler.State.IDLE or who.building():
		return false
	# Where our eyes meet the ground.
	var at := from
	for i in 24:
		at += look * 0.14
		if at.y < (CrumpetHull.PUDDLE_TOP if CrumpetHull.wet(at) else CrumpetWalk.height(at.x, at.z)):
			break
	if from.distance_to(at) > ARM + 0.2:
		return false
	if CrumpetHull.wet(at):
		h.prompt = "E  Sit in the warm puddle"
		if _go():
			_sit(who, c, _soak_at(who, c))
		return true
	if look.y < -0.45 and CrumpetWalk.inside(Vector2(at.x, at.z)) and CrumpetWalk.hold(at).distance_to(at) < 0.05:
		h.prompt = "E  Sit in the grass"
		if _go():
			_sit(who, c, at)
		return true
	return false


static func _past(from: Vector3, look: Vector3, to: Vector3) -> float:
	var d := to - from
	var along := d.dot(look)
	return INF if along < 0.2 or along > 4.2 else (d - look * along).length()


static func _apple(c: Crumpet, from: Vector3, look: Vector3) -> int:
	var ripe := c.ripe()
	var best := -1
	var least := 0.55
	for i in CrumpetModel.APPLES:
		if ripe & (1 << i):
			var off := _past(from, look, CrumpetModel.tree_at() + CrumpetModel.HANGS[i])
			if off < least:
				least = off
				best = i
	return best


## A free place on the puddle's edge, looking at its middle.
static func _soak_at(who: Player, c: Crumpet) -> Vector3:
	var best := Vector3.ZERO
	var least := INF
	for i in 6:
		var a := TAU * i / 6.0 + 0.4
		var at := Vector3(CrumpetHull.PUDDLE.x + sin(a) * 0.86, 0, CrumpetHull.PUDDLE.y + cos(a) * 0.86)
		var taken := false
		for other: Player in who.world.players.values():
			if other != who and who.world.shipyard.aboard(other.id) == c and other.deck.up and Vector2(other.deck.at.x - at.x, other.deck.at.z - at.z).length() < 0.6:
				taken = true
		var far := Vector2(who.deck.at.x - at.x, who.deck.at.z - at.z).length() + (9.0 if taken else 0.0)
		if far < least:
			least = far
			best = at
	return best


static func _sit(who: Player, c: Crumpet, at: Vector3) -> void:
	who.set_meta("crumpet_from", who.deck.at)
	who.deck.at = Vector3(at.x, CrumpetWalk.height(at.x, at.z) - CrumpetWalk.SIT, at.z)
	who.deck.resting = true
	who.deck.landed = true
	who.sitting = true
	_soaked = 0.0
	if CrumpetHull.wet(at):
		var to := CrumpetHull.PUDDLE - Vector2(at.x, at.z)
		who.yaw = wrapf(c.rotation.y + atan2(-to.x, -to.y), -PI, PI)
		who.pitch = -0.05
		Sfx.play("splash", -16.0, 1.4)
		who.angler.cancel()


static func stand(who: Player, c: Crumpet) -> void:
	var from: Vector3 = who.get_meta("crumpet_from", who.deck.at)
	who.deck.resting = false
	who.sitting = false
	who.deck.stand(CrumpetWalk.hold(from), c)


## Sat down in the grass or the puddle. True when that's all the hands do now.
static func resting(h: Hands, delta: float) -> bool:
	var who := h.player
	var c := who.world.crumpet
	if not who.deck.up or not who.deck.resting or who.world.shipyard.aboard(who.id) != c:
		return false
	h.prompt = "E  Stand up"
	h.keys = h._held_keys()
	if _pet(h, c):
		return true
	if _go() or Controls.tapped("up") or Controls.move_vector() != Vector2.ZERO:
		stand(who, c)
		return true
	if who.held == "item" and Controls.tapped("reel"):
		who.eat_held()
	if CrumpetHull.wet(who.deck.at):
		var before := _soaked
		_soaked += delta
		if _soaked > SOAK:
			Save.buffs["warm"] = maxf(float(Save.buffs.get("warm", 0.0)), 240.0)
			Save.buffs[Cosy.BUFF] = maxf(float(Save.buffs.get(Cosy.BUFF, 0.0)), Cosy.lasts(COMFORTS))
			if before <= SOAK:
				h._say("Warm right through. You feel well rested")
	return true
