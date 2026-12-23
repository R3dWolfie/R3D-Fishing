class_name NightPlaces
## Six places on the sea floor where something wakes at night: where they are, what they're
## called, and when what happens. Everything is worked out from the shared world clock, so it's
## the same moment on every screen and nothing has to be sent.
##
## The spots stand on the frozen heights. They were looked for once with the whole map loaded:
## flat, 7 m of free sand round them, away from ore, trees, springs, caves, arches, the wrecks, the
## lens pieces, buried chests, bait and every place an island may stand, and with room for a
## round ship of 6 m radius to hang still 17 to 23 m away. The second spot is a spare, for
## worlds where somebody had already built on the first.

const SNOW := 0
const CHOIR := 1
const TREE := 2
const BURST := 3
const SCHOOL := 4
const SKY := 5

## id, name, spot, spare, ring: how wide the pebbles lie, seat: which way the stone lies from
## the middle, what the card says, and what's written on its back about the next one.
const LIST := [
	{"id": "snow", "name": "Rising Snow", "spot": Vector2(-44, -44), "spare": Vector2(-12, 88), "ring": 5.6, "seat": 0.70,
		"line": "It snowed, and it snowed up.",
		"back": "They say somebody sings where the Coral Steps begin, east of home."},
	{"id": "choir", "name": "The Little Choir", "spot": Vector2(146, 18), "spare": Vector2(144, -34), "ring": 6.2, "seat": 2.9,
		"line": "They know one song. It's enough.",
		"back": "They say a tree lights itself in the south west, past the kelp, 27 m down."},
	{"id": "tree", "name": "Snail Tree", "spot": Vector2(-221, 212), "spare": Vector2(-217, 236), "ring": 6.4, "seat": -0.6,
		"line": "The slow ones get there too.",
		"back": "They say it's always a holiday in the south east, 46 m down."},
	{"id": "burst", "name": "Slow Fireworks", "spot": Vector2(230, 309), "spare": Vector2(190, 360), "ring": 6.6, "seat": -2.4,
		"line": "Fireworks, for those who can wait.",
		"back": "They say there's a school north of the old ferry, 80 m down. Bring a lamp you can blink."},
	{"id": "school", "name": "Night School", "spot": Vector2(-227, -371), "spare": Vector2(-101, -399), "ring": 6.4, "seat": 0.9,
		"line": "I blinked, and they blinked back.",
		"back": "They say there's a sky at the bottom of the Well."},
	{"id": "sky", "name": "The Low Sky", "spot": Vector2(-18, -376), "spare": Vector2(35, -421), "ring": 6.4, "seat": -0.9,
		"line": "Look up, even at the bottom.",
		"back": "They say it snows upwards, west of the home pier."},
]
const ROUND := 66.0                  # about how long one goes, in seconds
const HIGH := Vector2(0.56, 0.80)    # the part of a round everybody came for
const EASY := 0.6                    # see this much of it and it counts
const WATCH := 30.0                  # from this close
const FREE := 1.3                    # nothing is built this close to the pebbles
const TALL := 14.0                   # nor over them, up to here


static func size() -> int:
	return LIST.size()


static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1


# ------------------------------------------------------------------ the clock

static func night_long() -> float:
	return Clock.DAY * (1.0 - Clock.NIGHT_AT)


## How often it starts in one night. Whoever comes half way through still sees it whole.
static func rounds() -> int:
	return maxi(1, roundi(night_long() / ROUND))


static func round_long() -> float:
	return night_long() / rounds()


## Seconds into the night, below 0 by day.
static func into_night(at := Clock.now) -> float:
	return (fposmod(at / Clock.DAY, 1.0) - Clock.NIGHT_AT) * Clock.DAY


## How far this round has got, 0 to 1. By day they all sleep, and it's -1.
static func phase(at := Clock.now) -> float:
	var gone := into_night(at)
	return -1.0 if gone < 0.0 else fposmod(gone, round_long()) / round_long()


## Which round of the night it is.
static func number(at := Clock.now) -> int:
	return clampi(int(maxf(0.0, into_night(at)) / round_long()), 0, rounds() - 1)


## Tonight's high point of that round, in world time. For pictures and tests.
static func high_at(day: int, which := 0, part := 0.68) -> float:
	return (float(day - 1) + Clock.NIGHT_AT) * Clock.DAY + (which + part) * round_long()


# ------------------------------------------------------------------ where

## For the reef and the scattered stones: nothing grows or lies right in the pebbles.
static func close(at: Vector3, reach: float) -> bool:
	for place: Dictionary in LIST:
		var far: float = place.ring + 0.6 + reach
		if Vector2(at.x, at.z).distance_squared_to(place.spot) < far * far or Vector2(at.x, at.z).distance_squared_to(place.spare) < far * far:
			return true
	return false
