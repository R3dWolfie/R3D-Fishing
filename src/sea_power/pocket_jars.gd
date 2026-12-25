class_name PocketJars
## The jar of sparks you carry. In the pack it's an ordinary thing that stacks; how full
## each one is stays in Save.pocket_jars, fullest last. Set down, it's a small jar on
## whatever grid is there: at home it fills, at a camp it gives.

const KIND := SeaPower.POCKET
const HOLDS := 120.0

static var on_the_way: Array[float] = []      # sent with a build, until the host has said yes


static func clean(value: Variant) -> float:
	return clampf(float(value), 0.0, HOLDS) if (value is int or value is float) and is_finite(float(value)) else 0.0


static func tidy(saved: Variant) -> Array:
	return (saved as Array).slice(0, 200).map(func(v: Variant) -> float: return clean(v)) if saved is Array else []


## One number for every jar in the pack, fullest last.
static func mine() -> Array:
	var list: Array = Save.pocket_jars
	var have := Save.count(KIND)
	for i in list.size():
		list[i] = clean(list[i])
	list.sort()
	while list.size() > have:
		list.pop_front()              # given away or put in a chest: the emptiest goes
	while list.size() < have:
		list.push_front(0.0)
	return list


static func held() -> float:
	var list := mine()
	return list[-1] if not list.is_empty() else 0.0


## The host said how many sparks came out of it, or that a jar came back.
static func receive(amount: float, fresh: bool) -> void:
	var list := mine()
	amount = clean(amount)
	if list.is_empty() or amount <= 0.0:
		return
	if fresh:
		list[0] = amount
	else:
		for i in range(list.size() - 1, -1, -1):
			var fits := minf(amount, HOLDS - float(list[i]))
			list[i] = float(list[i]) + fits
			amount -= fits
			if amount <= 0.01:
				break
		Sfx.play("jar_fill", -8.0, 0.85 + 0.3 * held() / HOLDS)
	list.sort()
	Save.touch()


## The fullest jar leaves the pack with the build. Its sparks go along as a whole number.
static func set_down() -> int:
	if Save.count(KIND) <= 0:
		return 0
	var list := mine()
	var sparks := float(list.pop_back())
	on_the_way.append(sparks)
	return roundi(sparks)


## Called when a build was refused and the jar came back.
static func came_back() -> void:
	if not on_the_way.is_empty():
		receive(on_the_way.pop_front(), true)


# ------------------------------------------------------------------ the player's side

## With a jar in hand, looking at something with sparks: a click pours it in, E fills it.
static func at_grid(sea: SeaPower, h: Hands, p: Base.Piece, go: bool) -> bool:
	var spec: Dictionary = Power.KINDS.get(p.kind, {})
	if p.kind in [KIND, "hand_crank"] or not Power.available() or not (spec.has("store") or spec.has("make") or p.kind == "wire_post"):
		return false                  # the crank wants its E for itself
	var stock := sea.base.power.stock(p.id)
	if stock.y <= 0.0:
		return false
	var mine_now := held()
	var room := total_room()
	var lines := PackedStringArray([sea.base.power.title(p)])
	h.held_line = ""
	var fills := room > 0.5 and stock.x >= 1.0
	var pours := mine_now >= 1.0 and stock.y - stock.x >= 1.0
	var click := Controls.tapped("reel")
	var ways := PackedStringArray()
	if pours:
		ways.append("LMB  Pour your jar in")
	if fills:
		ways.append("E  Fill your jar")
	if not ways.is_empty():
		lines.append("    ".join(ways))
	# Where only one of them can be done, either key does it.
	if fills and (go or click and not pours):
		sea.base.ask(p.id, "sea_fill", {"room": minf(room, HOLDS)})
	elif pours and (click or go):
		var list := mine()
		var out := float(list.pop_back())
		list.push_front(0.0)
		Save.touch()
		sea.base.ask(p.id, "sea_pour", {"sparks": out})
		Sfx.play("jar_fill", -8.0, 0.8)
	h.prompt = "\n".join(lines)
	h.keys = ""
	return true


static func total_room() -> float:
	var room := 0.0
	for sparks: float in mine():
		room = maxf(room, HOLDS - sparks)
	return room


static func on_piece(sea: SeaPower, h: Hands, p: Base.Piece, go: bool) -> void:
	h.prompt += "\nE  Pick up"
	if go:
		if Save.room_for({KIND: 1}):
			sea.base.ask(p.id, "sea_lift")
		else:
			h._say("Your pack is full")


static func hold_words() -> String:
	return "LMB  Set down    The jar is %s" % SeaWords.fullness(held() / HOLDS)


# ------------------------------------------------------------------ on the host

static func request(sea: SeaPower, p: Base.Piece, who: Player, peer: int, what: String, with: Dictionary) -> String:
	var power := sea.base.power
	match what:
		"sea_fill":
			var got := power.draw_off(p.id, clean(with.get("room")))
			if got < 0.5:
				return "No sparks to spare here"
			sea.jar_sparks.rpc_id(peer, got, false)
		"sea_pour":
			var sparks := clean(with.get("sparks"))
			var taken := Power.give(p.id, sparks)
			if taken <= 0.0:
				return "The jars here are full"
			if sparks - taken > 0.5:
				sea.jar_sparks.rpc_id(peer, sparks - taken, false)
		"sea_lift":
			if p.kind != KIND:
				return "That stays where it is"
			var why := sea.base.why_keep(p.id)
			if why:
				return why
			if who.local and not Save.room_for({KIND: 1}):
				return "Your pack is full"
			var word: Variant = Net.ask_mods("on_take_down", [peer, p.kind])
			if word is String and word:
				return word
			var sparks := clean(p.data.get("sparks", 0.0))
			sea.base._remove.rpc(p.id)
			sea.base._give.rpc_id(peer, {KIND: 1})
			sea.jar_sparks.rpc_id(peer, sparks, true)
	return ""
