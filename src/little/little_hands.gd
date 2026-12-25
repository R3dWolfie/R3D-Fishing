class_name LittleHands
extends RefCounted
## What our paws do with them: look into a bucket that moves, fill a bowl, hold something out,
## pet, name, dress and call along.

const ANY := "a float to chase"


static func _called(one: LittleOne, start := true) -> String:
	return one.title() if not one.title().is_empty() else ("It" if start else "it")


# ------------------------------------------------------------------ one that just turned up

static func found(h: Hands, little: Little) -> bool:
	if little.waiting.is_empty() or h.player.building():
		return false
	var who := h.player
	var to: Vector3 = little.waiting.at + Vector3.UP * 0.25 - who.eye()
	var ahead := who.look_basis() * Vector3.FORWARD
	# Only when we really look at it: somebody may be standing beside it.
	if to.length() > Little.REACH + 0.4 or to.dot(ahead) <= 0.0 or (to - ahead * to.dot(ahead)).length() > 0.5:
		return false
	h.prompt = LittleTurnup.PROMPTS[little.waiting.how]
	if Controls.tapped("interact"):
		who.swing()
		little.look()
	return true


# ------------------------------------------------------------------ the basket and the raft

static func nest(h: Hands, little: Little, p: Base.Piece) -> bool:
	if p == null or p.kind not in LittleCare.KINDS or h.player.building():
		return false
	var who := h.player
	var item := who.held_item if who.held == "item" else ""
	# Whoever naps in it can be petted all the same, and with something nice we mean the bowl.
	var seen := little.aimed(who.eye(), who.look_basis() * Vector3.FORWARD)
	if not seen.is_empty() and LittleOne._sees(little, who.eye(), seen[1]) and not (LittleCare.food(item) and little.ones[seen[0]].doing == LittleOne.Do.SLEEP):
		return false
	var here := little.ones.filter(func(one: LittleOne) -> bool: return little.nest_of(one) == p)
	var lines := PackedStringArray()
	var next := little.stage + 1
	var more := p.kind == LittleCare.RAFT and next < LittleCare.STAGES.size()
	lines.append("E  %s, %s" % [LittleCare.STAGES[next].buy, LittleCare.bill(next)] if more else String(Pieces.LIST[p.kind].name if p.kind == LittleCare.BASKET else LittleCare.STAGES[little.stage].name))
	var tight := here.filter(func(one: LittleOne) -> bool: return little.cramped(one))
	if here.is_empty():
		lines.append("Nobody naps here yet")
	elif not tight.is_empty():
		lines.append("%s needs more room to grow%s" % [_called(tight[0]), "" if p.kind == LittleCare.RAFT else ". A raft on the sea would do"])
	elif here.size() == 1:
		lines.append(LittleCare.meals(here[0].record.meals.size()))
	else:
		lines.append("Meals in the bowls: " + ", ".join(here.map(func(one: LittleOne) -> String: return str(one.record.meals.size()))))
	h.prompt = "\n".join(lines)
	h.keys = h._held_keys()
	if more and Controls.tapped("interact") and h._cooldown <= 0.0:
		h._cooldown = 0.5
		h._say(little.buy())
	if LittleCare.food(item):
		var likes := here.filter(func(one: LittleOne) -> bool: return LittleCare.taste(who.world, one.who, item) > 0.0)
		likes.sort_custom(func(a: LittleOne, b: LittleOne) -> bool: return a.record.meals.size() < b.record.meals.size())
		if not likes.is_empty() and likes[0].record.meals.size() < LittleCare.BOWL:
			var one: LittleOne = likes[0]
			h.keys = "LMB  Put it in %s bowl" % ("%s's" % one.title() if one.title() else "its")
			if Controls.tapped("reel"):
				who.swing()
				h._say(who.world.pets.request(Vector3i(PetTarget.LITTLE, one.n, 1), "feed", item))
			return true
		if not likes.is_empty():
			h.keys = "The bowl is full"
		elif here.size() == 1:
			h.keys = "%s likes %s" % [_called(here[0]), LittleCare.LIKES[here[0].who]]
		return true
	return true


# ------------------------------------------------------------------ one of them

## From PetHands, when one of them is what we look at.
static func one(ph: PetHands, n: int, surface: Vector3, behind := 0.0) -> bool:
	var h := ph.hands
	var who := h.player
	var little := who.world.little
	var it := little.ones[n]
	if _helps(h, it):
		return true
	if it.carries() and behind > it.shape.h * 0.9:
		return _climb(h, little.rides[n], it)
	var key := Vector3i(PetTarget.LITTLE, n, 0)
	var pet := little.target(key)
	var item := who.held_item if who.held == "item" else ""
	var hat := it.hat()
	h.prompt = "E  Pet %s" % _called(it, false)
	var choose := who.held in ["hand", "rod"]
	if choose:
		h.prompt += "    RMB  Choices"
		h.keys = h.keys.replace("    RMB  Rods", "")
	if hat:
		h.prompt += "    X  Take hat"
	var asleep := it.doing in [LittleOne.Do.SLEEP, LittleOne.Do.BED]
	var worth := LittleCare.taste(who.world, it.who, item) if LittleCare.food(item) else 0.0
	var full := int(it.record.ate) == Clock.day() and (it.happy() or worth <= float(it.record.score))
	if asleep:
		h.prompt += "\nFast asleep"
	elif LittleCare.food(item) and worth <= 0.0:
		h.prompt += "\nIt likes %s" % LittleCare.LIKES[it.who]
	elif worth > 0.0 and full:
		h.prompt += "\nIt has eaten today"
	elif it.happy():
		h.prompt += "\nIt's having a good day"
	elif worth <= 0.0:
		h.prompt += "\nLikes %s, or %s" % [LittleCare.LIKES[it.who], ANY]
	var feed := worth > 0.0 and not asleep and not full
	var dress := item in PetCatalogue.HATS and hat.is_empty()
	if feed:
		h.keys = "LMB  Feed"
	elif dress:
		h.keys = "LMB  Put on hat"
	if not it.title().is_empty():
		ph._show_name(pet, key)
	if Controls.tapped("interact"):
		ph.stroke(surface)
		h._say(who.world.pets.request(key, "pet", "", "", surface))
	elif Controls.tapped("pick_piece") and choose:
		who.world.pets.open(key)
	elif Controls.tapped("reel") and (feed or dress):
		ph.stroke(surface)
		h._say(who.world.pets.request(key, "feed" if feed else "dress", item, "", surface))
	elif Controls.tapped("take_down") and hat:
		h._say(who.world.pets.request(key, "unhat") if Save.room_for({hat: 1}) else "Your pack is full")
	return true


## It's stuck in something, or it holds something out to us.
static func _helps(h: Hands, it: LittleOne) -> bool:
	var action := "unstick" if it.record.stuck != "" else ("take" if it.record.brings != "" else "")
	if action == "":
		return false
	h.prompt = LittleHabits.STUCK[it.record.stuck] if action == "unstick" else "%s holds something out\nE  Take the %s" % [_called(it), Items.name_of(it.record.brings).to_lower()]
	h.keys = ""
	if Controls.tapped("interact"):
		if action == "take" and not Save.room_for({it.record.brings: 1}):
			h._say("Your pack is full")
			return true
		h.player.swing()
		h._say(LittleHabits.FREED[it.record.stuck] if action == "unstick" else "")
		h.player.world.pets.request(Vector3i(PetTarget.LITTLE, it.n, 0), action)
	return true


## Its back, behind the fins round its neck.
static func _climb(h: Hands, ride: LittleRide, it: LittleOne) -> bool:
	var who := h.player
	if int(it.record.pulls) > 0:
		h.prompt = "%s has a rope round it" % _called(it)
	elif ride.seat_free() < 0:
		h.prompt = "%s has no more room on its back" % _called(it)
	else:
		h.prompt = "E  Climb on"
		if Controls.tapped("interact"):
			ride.little.ride(it.n, "on")
	if who.held in ["hand", "rod"]:
		h.prompt += "    RMB  Choices"
		h.keys = h.keys.replace("    RMB  Rods", "")
		if Controls.tapped("pick_piece"):
			who.world.pets.open(Vector3i(PetTarget.LITTLE, it.n, 0))
	return true


## We sit on one: off with E, and in front the keys every ship has.
static func riding(h: Hands, ride: LittleRide) -> bool:
	var who := h.player
	var seat := ride.rider(who.id)
	var it := ride.one()
	var fishing := who.angler.state != Angler.State.IDLE
	if h.prompt.is_empty() and not fishing:
		h.prompt = "E  Get off"
	if seat > 0 and who.world.play.hands(h, h.get_physics_process_delta_time()):
		return true
	if fishing and ride.can_fish(seat):
		h.keys = h._held_keys()
	elif seat == 0:
		h.keys = "W A S D  Swim    Space  Up    Ctrl  Down    Shift  Faster"
	elif ride.crew[0] == 0:
		h.keys = "W  Sit in front"
		if Controls.held("forward") and h._cooldown <= 0.0:
			h._cooldown = 0.5
			ride.little.ride(it.n, "front")
	else:
		h.keys = h._held_keys() if ride.can_fish(seat) and who.held == "rod" else ""
	if Controls.tapped("lamp") and seat == 0:
		who.lamp = not who.lamp
		Sfx.play("click", -6.0)
	if who.held == "item" and Controls.tapped("reel"):
		who.eat_held()
	if Controls.tapped("interact") and not fishing:
		ride.little.ride(it.n, "off")
	elif Controls.tapped("pick_piece") and not fishing:
		who.world.pets.open(Vector3i(PetTarget.LITTLE, it.n, 0))
	return true
