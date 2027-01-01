class_name ClawData
extends RefCounted
## The claw machine: what it costs, where things lie in it, how long everything takes and how well it grips.
## Everything it knows is in its piece's data:
##
##   slots   [{item, by, r} or {}] x14     what lies in it, whose it is and how it's turned
##   play    {who, visit, phase, at, x, z, ...}     somebody tries right now, see ClawRules
##   lit     it has sparks
##   misses  {who: how often they missed since they last won anything}
##   today   {day, tries, sum, won}
##   owner   key of whoever filled it first

const KIND := "claw_machine"
const IDEA := "claw_machine"
const LANE := "pr_claw"

const PIECES := {
	KIND: {"name": "Claw machine", "tab": "Work", "slot": "free", "cost": {"plank": 6, "copper": 6, "glass": 8, "gear": 2}, "size": Vector3(1.30, 2.06, 1.02), "dry": true,
		"about": "Fill it with your own prints. Visitors try to get one out. Needs sparks"},
}
const IDEAS := {
	IDEA: {"name": "Claw machine", "about": "Visitors pay a little and try to lift your prints out. Runs on sparks", "price": 1500, "needs": "print_shop", "branch": "Big plans", "card": Vector2i(3, 2),
		"pieces": [KIND], "tip": "Give it sparks and put a few prints in. Then have a go yourself"},
}
const POWER := {"draw": 1.5, "external": true, "rank": 2}

const MOST := 14
const COLS := 5
const ROWS := 3
const STEP := Vector2(0.20, 0.22)
const FLOOR := 0.60                 # what the things lie on
const SIZE := 0.185                 # of a thing in it
const HOME := Vector2(-0.40, 0.22)  # the claw waits over the hole at the front left
const HALF := Vector2(0.46, 0.28)   # how far the claw goes

const SPEED := 0.46                 # metres a second
const REACH := 0.135                # how far from its middle a claw still touches a thing
const KINDER := 0.14                # a better grip for every miss in a row
const CLUMSY := 0.55               # how much less well visitors do
const SURE := 4                     # after so many it holds whatever it touches
const SWAY := 0.07

# What a go is made of, in seconds.
const DOWN := 0.85
const SHUT := 0.45
const UP := 0.95
const CARRY := 1.35
const OPEN := 0.35
const FALL := 0.60
const ALL := DOWN + SHUT + UP + CARRY + OPEN + FALL

const AT_ONCE := 2                  # people who came for it, besides guests on their way out
const MOST_HERE := 4
const GAP := 32.0                   # seconds between two, with a good mix in it less
const STAYS := 0.45                 # so many guests have a go on the way out
const AROUND := 32.0
const CHEAP := 2
const DEAR := 6


static func slots(p: Base.Piece) -> Array:
	var list: Array = p.data.get("slots", [])
	while list.size() < MOST:
		list.append({})
	return list


static func filled(p: Base.Piece) -> Array:
	return range(MOST).filter(func(i: int) -> bool: return not slots(p)[i].is_empty())


## Where the i-th place is. The hole takes one of fifteen.
static func spot(i: int) -> Vector2:
	var n := i if i < COLS * (ROWS - 1) else i + 1
	return Vector2((n % COLS - 2) * STEP.x + 0.012 * sin(i * 2.7), (n / COLS - 1) * STEP.y + 0.012 * cos(i * 3.3))


static func play(p: Base.Piece) -> Dictionary:
	return p.data.get("play", {})


## What a go costs a visitor: a coin or two, and a bit more for a box full of good things.
static func price(p: Base.Piece) -> int:
	var all := filled(p)
	var sum := 0
	for i: int in all:
		sum += PrintShopData.price(slots(p)[i].item)
	return clampi(roundi(2.0 + sum / float(maxi(all.size(), 1)) / 13.0), CHEAP, DEAR)


## How gladly people come: different things, and nice ones. About 0.6 to 1.5.
static func pull(p: Base.Piece) -> float:
	var kinds := {}
	var stars := 0.0
	var all := filled(p)
	for i: int in all:
		var it := PrintData.read(slots(p)[i].item)
		kinds[it.model] = true
		stars += int(it.stars)
	return 0.45 + 0.07 * mini(kinds.size(), 8) + 0.16 * stars / maxf(all.size(), 1.0) if not all.is_empty() else 0.0


## Only what belongs there, whatever an old or a strange save says. Nobody is in the middle of a go.
static func tidy(data: Dictionary) -> void:
	var rows: Array = data.slots if data.get("slots") is Array else []
	var kept: Array = []
	for i in MOST:
		var raw: Variant = rows[i] if i < rows.size() else {}
		if raw is Dictionary and PrintData.is_one(raw.get("item")):
			PrintLooks.learn(raw.item)
			kept.append({"item": raw.item, "by": str(raw.get("by", "")).left(64), "r": float(raw.r) if raw.get("r") is float and is_finite(raw.r) else 0.0})
		else:
			kept.append({})
	data["slots"] = kept
	data.erase("play")
	data.erase("lit")
	var m := {}
	for key: Variant in data.misses if data.get("misses") is Dictionary else {}:
		if key is String and data.misses[key] is int and m.size() < 12:
			m[key.left(64)] = clampi(data.misses[key], 0, 9)
	data["misses"] = m
	var t: Variant = data.get("today")
	data["today"] = {"day": int(t.get("day", 0)), "tries": int(t.get("tries", 0)), "sum": int(t.get("sum", 0)), "won": int(t.get("won", 0))} if t is Dictionary and t.values().all(func(n: Variant) -> bool: return n is int) else {"day": 0, "tries": 0, "sum": 0, "won": 0}


static func add_refund(p: Base.Piece, cost: Dictionary) -> void:
	for row: Dictionary in slots(p):
		if not row.is_empty():
			cost[row.item] = int(cost.get(row.item, 0)) + 1
