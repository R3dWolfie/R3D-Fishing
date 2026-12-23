class_name SeaWords
## What the pieces of a home on the sea floor say. One short sentence and no sums: sun,
## warmth and how the home is doing are told in words, and shown by the pieces themselves.

const SUN := ["Too dark here for a leaf", "Hardly any sun here. Shallower is better", "A little sun here", "Good sun here", "Full sun here"]
const SUNNY := ["", "hardly any sun", "a little sun", "good sun", "full sun"]
const WARM := ["A cap here lights a small home, day and night", "A cap here lights a good home, day and night", "A cap here runs a big home, day and night", "A cap here runs anything, day and night"]

static var _promised := []           # [kind, place, pieces in the base, words, how good]


static func title(power: Power, p: Base.Piece) -> String:
	var words: String = Pieces.LIST[p.kind].name
	match p.kind:
		SeaPower.POT:
			return ScrapPot.title(power, p)
		SeaPower.DIAL:
			return HomeDial.title(power, p)
		SeaPower.GRANNY, SeaPower.POCKET:
			return "%s, %s" % [words, fullness(power.own_charge(p) / float(Power.KINDS[p.kind].store))]
		SeaPower.LEAF:
			if (power._meters.get(p.id, Vector4i.ZERO) as Vector4i).x <= 0:
				return "%s, %s" % [words, why_dark(power.base, p.pos)]
			return "%s, %s" % [words, SUNNY[maxi(1, sun_step(SeaPower.leaf_share(power.base, p.pos)))]]
		SeaPower.CAP:
			var spring := power.base.world.springs.near(p.pos, 0.6)
			return "%s on %s" % [words, WarmSprings.title(spring)] if spring >= 0 else words
	return words


static func fullness(share: float) -> String:
	if share <= 0.005:
		return "empty"
	if share < 0.15:
		return "nearly empty"
	if share < 0.4:
		return "a quarter full"
	if share < 0.65:
		return "half full"
	return "nearly full" if share < 0.97 else "full"


## 0 none, 4 full sun.
static func sun_step(share: float) -> int:
	if share <= 0.0:
		return 0
	return 4 if share > 0.8 else (3 if share > 0.45 else (2 if share > 0.2 else 1))


## Why a leaf gives nothing right now.
static func why_dark(base: Base, foot: Vector3) -> String:
	if not SeaPower.line_free(base, foot):
		return "a room is in the way of its line"
	if not base.under_sky(SeaPower.leaf_at(foot)):
		return "something shades it"
	if SeaPower.leaf_share(base, foot) <= 0.0:
		return "too deep for sunlight"
	return "asleep till morning" if Clock.sun() <= 0.02 else "waking up"


## Said while the hammer holds something that makes sparks: is this a good spot?
static func promise(base: Base, kind: String, at: Vector3) -> String:
	var many := base.pieces.size()
	if _promised.size() == 5 and _promised[0] == kind and _promised[1] == at and _promised[2] == many:
		return _promised[3]
	var words := ""
	var good := 1.0
	match kind:
		SeaPower.LEAF:
			good = SeaPower.leaf_share(base, at)
			words = SUN[sun_step(good)]
		SeaPower.CAP:
			var spring := base.world.springs.near(at, 0.6)
			words = WARM[WarmSprings.LIST[spring][2]] if spring >= 0 else ""
		"tide_wheel":
			var middle := at + Vector3.UP
			var turns := Power.tide_at(middle, base._still_water(middle) - middle.y)
			good = clampf((turns - 1.7) / 4.0, 0.0, 1.0)
			words = "The tide is strong here" if turns > 5.0 else ("The tide is good here" if turns > 3.2 else "A gentle tide here. Deeper is better")
		"sunflower_panel":
			good = 1.0 if base.under_sky(at) else 0.0
			words = "Full sun here" if good > 0.0 else "Something shades this spot"
	if words and at.y < -0.3 and not base.power.reaches_room(at):
		words += ". Too far from a room to light it"
		good = 0.0
	_promised = [kind, at, many, words, good]
	return words


## The same for the eye: what you're about to place turns gold where it will do well and
## stays blue where it won't.
static func glance() -> Color:
	return Color(0.42, 0.68, 1.0).lerp(Color(1.0, 0.82, 0.30), _promised[4] if _promised.size() == 5 else 1.0)


## The card at the side: only when there's something to do or to know.
static func own(power: Power, p: Base.Piece, grid: Power.Grid) -> String:
	match p.kind:
		SeaPower.POT:
			return ScrapPot.state(power, p)
		SeaPower.DIAL:
			return HomeDial.table(power, p, grid)
		SeaPower.LEAF, SeaPower.CAP:
			return "Too far from a room to light it" if grid.sinks.is_empty() else ""
		SeaPower.FISH, SeaPower.BASKET, SeaPower.JELLY:
			return _use(power, p, grid)
	return ""


static func _use(power: Power, p: Base.Piece, grid: Power.Grid) -> String:
	if not p.data.get("power_on", true):
		return ""
	if not PowerWords.supplied(grid):
		return PowerWords.NO_GRID
	if (power._meters.get(p.id, Vector4i.ZERO) as Vector4i).y >= 50:
		return ""
	if p.kind == SeaPower.JELLY and Clock.sun() > 0.02 and PowerWords._dusk(power, grid):
		return "Comes on at dusk"
	var why := PowerWords._why_dark(power, grid)
	if why.is_empty() and p.kind == SeaPower.FISH:
		return "Sleeps till somebody swims by"
	return why if why else "The home is short of sparks"
