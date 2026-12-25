class_name SparkMill
## The kitchen's step from paws to sparks. Like the hand mill it turns by hand, but its
## glass hopper takes a whole harvest of wheat, and on a grid it grinds by itself, faster,
## while you are out fishing. It draws through Power.take like the water filter.

const KIND := "spark_mill"
const LANE := "spark"
const HOPPER := 10
const SACK := 12
## One flour on full sparks takes this long; by hand it is two turns of the stone.
const SECONDS := 4.0
const DRAW := 2.5
## How fast the motor turns the stone, in radians a second. Also in shaders/bakery.gdshader.
const SPIN := 7.0
const AIM := Vector3(-0.02, 0.27, -0.02)

const PIECE_LIST := {
	KIND: {"name": "Spark mill", "tab": "Home", "slot": "free", "cost": {"stone": 3, "copper": 2, "glass": 1}, "size": Vector3(0.58, 0.52, 0.44),
		"small": true, "dry": true, "about": "Holds a whole harvest of wheat. Grinds by itself on sparks, or by hand. Put it on a table or counter"},
}
const IDEAS := {
	"spark_kitchen": {"name": "Spark kitchen", "about": "A mill that grinds your wheat on sparks while you're out", "price": 140, "needs": "baking",
		"branch": "Home", "card": Vector2i(3, 2), "pieces": [KIND]},
}
const POWER := {"draw": DRAW, "external": true}


static func hopper(p: Base.Piece) -> int:
	return HOPPER if p.kind == KIND else BakeRules.HOPPER


static func sack(p: Base.Piece) -> int:
	return SACK if p.kind == KIND else BakeRules.SACK


# ---------------------------------------------------------------- on the host

## Pouring wheat in and taking the flour out, the host's half of a kitchen exchange.
static func apply(p: Base.Piece, action: String, lane: String, item: String, reply: Dictionary) -> String:
	var m: Dictionary = p.data.get_or_add("mill", {})
	match action:
		"load":
			if lane != LANE or item != "wheat":
				return "The mill takes wheat"
			if int(m.get("wheat", 0)) >= HOPPER:
				return "The hopper is full"
			m.wheat = int(m.get("wheat", 0)) + 1
		"take":
			var n := int(m.get("flour", 0))
			if lane != LANE or item != Baking.FLOUR or n <= 0:
				return "No flour in the sack yet"
			m.flour = 0
			reply.give = item
			reply.count = n
			reply.hold = true
		_:
			return "Pour in wheat or take the flour"
	return ""


## Every half second from Base._advance: grind on whatever sparks the grid can give.
## True when the others need to hear (a new flour, the motor starting or stopping).
static func advance(p: Base.Piece, seconds: float) -> bool:
	if not p.data.has("mill") or seconds <= 0.0:
		return false
	var m: Dictionary = p.data.mill
	var running := false
	var changed := false
	if int(m.get("wheat", 0)) > 0 and int(m.get("flour", 0)) < SACK:
		var want := DRAW * seconds
		var got := Power.take(p.id, want)
		if got > 0.0:
			running = true
			m.work = float(m.get("work", 0.0)) + seconds * (got / want) / SECONDS
			while float(m.work) >= 1.0 and int(m.wheat) > 0 and int(m.get("flour", 0)) < SACK:
				m.work = float(m.work) - 1.0
				m.wheat = int(m.wheat) - 1
				m.flour = int(m.get("flour", 0)) + 1
				m.puff_at = Clock.now
				changed = true
	if running != bool(m.get("motor", false)):
		# The stone keeps the angle the motor left it at, so it never jumps.
		if running:
			m.motor_at = Clock.now
		else:
			m.turned = fposmod(float(m.get("turned", 0.0)) + SPIN * (Clock.now - float(m.get("motor_at", Clock.now))), TAU)
			m.erase("motor_at")
		m.motor = running
		changed = true
	return changed


# ---------------------------------------------------------------- what it says

## After its name: by hand or on sparks, or why it stands still.
static func words(power: Power, p: Base.Piece) -> String:
	var m := BakeRules.mill(p)
	if m.get("motor", false):
		return "grinding on sparks"
	if int(m.get("flour", 0)) >= SACK:
		return "the sack is full"
	var grid: Power.Grid = power._grid_of.get(p.id) if Power.available() else null
	if grid == null or not PowerWords.supplied(grid):
		if not Power.available():
			return "by hand"
		return "by hand. " + ("A crank or jar close by runs it by itself" if Ideas.has("first_sparks") else "The First sparks idea lets it run by itself")       # it has no window to say it
	if PowerWords._switched_off(power, grid):
		return "switched off"
	return "out of sparks" if PowerWords._why_dark(power, grid) else "on sparks"


## The look-at line and keys, from BakeHands.
static func use(bake: BakeHands, p: Base.Piece, item: String, left: bool, take: bool, kitchen: Kitchen) -> void:
	var hands := bake.cooking.hands
	var m := BakeRules.mill(p)
	var wheat := int(m.get("wheat", 0))
	var flour := int(m.get("flour", 0))
	var can_pour := item == "wheat" and wheat < HOPPER
	var can_turn := wheat > 0 and flour < SACK
	hands.prompt = "Spark mill, %s%s" % ["%d wheat in, " % wheat if wheat > 0 else "", words(kitchen.base.power, p)]
	var keys := PackedStringArray()
	if flour > 0:
		keys.append("E  Take %d flour" % flour)
	if can_pour:
		keys.append("LMB  Pour in wheat, %d of %d" % [wheat, HOPPER])
	if can_turn and not m.get("motor", false):
		keys.append("Hold LMB and circle to grind")
	elif not can_pour and wheat == 0:
		keys.append("Hold wheat to pour it in")
	hands.keys = "    ".join(keys)
	if wheat == 0 and flour == 0 and not can_pour:
		TidyHands.fetch(hands, ["wheat"], take, HOPPER)
	if take and flour > 0:
		kitchen.exchange(p, "take", LANE, Baking.FLOUR)
		return
	bake._add_or_turn(p, LANE, "grind", item, can_pour, can_turn, left, kitchen)
