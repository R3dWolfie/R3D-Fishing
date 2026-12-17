class_name Seasons
## Four seasons of seven days, counted the same way as the islanders' wishes.
## Everything here comes from the shared clock, so every player sees the same.

enum { SPRING, SUMMER, AUTUMN, WINTER }

const NAMES := ["spring", "summer", "autumn", "winter"]
const LENGTH := 7
const FESTIVAL_DAY := 4
const FESTIVALS := ["Blossom day", "Long light", "Lantern night", "Star fishing"]
const ABOUT := [
	"petals in the air and a flower show at the board",
	"lanterns on the sea at dusk and a swim race at the pier",
	"paper lanterns in the trees and soup at the pier fire",
	"star fish in the bay tonight and gifts from the islanders",
]
## These come to the hook a little more often in their season.
const FISH := [
	["sprat", "lampion", "nightbloom"],
	["butterbelly", "twain", "prismit"],
	["grumpfish", "beadle", "noodle_eel"],
	["blind_loach", "moonjaw", "lantern_gob"],
]
const FISH_PULL := 6.0                 # metres of head start when a fish picks a hook
## Outside in winter these take longer. A roof or a skylight keeps them warm.
const TENDER := ["tomato", "pumpkin", "sunflower", "pea", "peachbloom", "honey_spire"]
const SPRING_FLOWERS := ["daisy", "poppy", "tulip", "bluebell", "lavender", "plum_bell"]
const WINTER_PACE := 0.75
const WINTER_HARDY_PACE := 0.9
const SPRING_PACE := 1.1
## The first day of a season fades in from the last one.
const FADE_DAYS := 1.0


static func of(day: int) -> int:
	return posmod(floori(float(day - 1) / LENGTH), 4)


static func now() -> int:
	return of(Clock.day())


static func name_of(day: int) -> String:
	return NAMES[of(day)]


## 1 to 7.
static func day_in(day: int) -> int:
	return posmod(day - 1, LENGTH) + 1


## Which festival falls on this day, or -1.
static func festival(day: int) -> int:
	return of(day) if day_in(day) == FESTIVAL_DAY else -1


## The festival runs from sunrise to the next sunrise.
static func festival_now() -> int:
	return festival(Clock.day()) if Net.active else -1


static func days_to_festival(day: int) -> int:
	return posmod(FESTIVAL_DAY - day_in(day), LENGTH)


## How much of each season is showing, for the shaders: spring, summer, autumn, winter.
static func blend(at: float, day_length := Clock.DAY) -> Vector4:
	if not is_finite(at) or day_length <= 0.0:
		return Vector4(1, 0, 0, 0)
	var days := maxf(at, 0.0) / day_length
	var season := posmod(floori(days / LENGTH), 4)
	var into := fposmod(days, LENGTH)
	var fresh := smoothstep(0.0, FADE_DAYS, into)
	var w := [0.0, 0.0, 0.0, 0.0]
	w[season] = fresh
	w[posmod(season - 1, 4)] += 1.0 - fresh
	# The very first morning of a new world is spring all through.
	if days < LENGTH:
		w = [1.0, 0.0, 0.0, 0.0]
	return Vector4(w[0], w[1], w[2], w[3])


## The line under the day in the corner.
static func corner_text(day: int) -> String:
	var season: String = NAMES[of(day)].capitalize()
	var fest := festival(day)
	if fest >= 0:
		return "%s, %s" % [season, FESTIVALS[fest]]
	var wait := days_to_festival(day)
	if wait == 1:
		return "%s, %s tomorrow" % [season, FESTIVALS[of(day + 1)]]
	if wait > 1 and wait <= 3:
		return "%s, %s in %d days" % [season, FESTIVALS[of(day + wait)], wait]
	return "%s, day %d of %d" % [season, day_in(day), LENGTH]


## How much sooner a fish of this kind takes a hook today, in metres.
static func fish_pull(id: String, day := Clock.day()) -> float:
	return FISH_PULL if FISH[of(day)].has(id) else 0.0


## How fast a crop grows today. `outside` means no roof or skylight over it.
static func crop_pace(crop: String, outside: bool, at := Clock.now) -> float:
	var season := of(int(at / Clock.DAY) + 1)
	if season == WINTER and outside:
		return WINTER_PACE if TENDER.has(crop) else WINTER_HARDY_PACE
	if season == SPRING and SPRING_FLOWERS.has(crop):
		return SPRING_PACE
	return 1.0


## Is anything overhead, even glass? Beds under a skylight stay warm.
static func roofed(base: Base, at: Vector3) -> bool:
	var c := Pieces.cell_of(at + Vector3(0, 0.2, 0))
	for l in range(1, 6):
		if base.kind_in(Vector4i(c.x, c.y + l, c.z, 1)) == "skylight":
			return true
	return false


## Sun height and colour of the light for each season.
static func sun_arc(weights: Vector4) -> float:
	return weights.dot(Vector4(64.0, 72.0, 56.0, 44.0))


static func light_tint(weights: Vector4) -> Color:
	var c := Color(0, 0, 0)
	for i in 4:
		c += [Color("fff8ec"), Color("fff2d6"), Color("ffe6c8"), Color("e8f0ff")][i] * weights[i]
	return c


## Shallow and deep sea colour for each season.
static func sea(weights: Vector4) -> Array[Color]:
	var shallow := [Color(0.38, 0.8, 0.76), Color(0.34, 0.82, 0.8), Color(0.36, 0.72, 0.66), Color(0.36, 0.68, 0.75)]
	var deep := [Color(0.04, 0.22, 0.38), Color(0.03, 0.22, 0.42), Color(0.05, 0.2, 0.32), Color(0.07, 0.19, 0.33)]
	var a := Color(0, 0, 0)
	var b := Color(0, 0, 0)
	for i in 4:
		a += shallow[i] * weights[i]
		b += deep[i] * weights[i]
	a.a = 1.0
	b.a = 1.0
	return [a, b]


## Autumn wind is a little stronger. Spread over the season so nothing jumps.
static func wind_boost(at: float, day_length: float) -> float:
	return 1.0 + 0.14 * blend(at, day_length).z


## Showers fall as snow in winter.
static func snowing(at := Clock.now) -> bool:
	return Clock.DAY > 0.0 and of(floori(at / Clock.DAY) + 1) == WINTER


## Fog rolls in over the sea on some mornings. 0 to 1, the same for everyone.
static func fog_bank(at: float, rule: float) -> float:
	if rule < 0.5 or not is_finite(at) or Clock.DAY <= 0.0 or at < 0.0:
		return 0.0
	var day := floori(at / Clock.DAY)
	if day < 1:
		return 0.0
	var chance: float = [0.32, 0.18, 0.42, 0.3][of(day + 1)] * (1.4 if rule > 1.5 else 1.0)
	if Weather._roll(day, 41) >= chance:
		return 0.0
	var part := fposmod(at / Clock.DAY, 1.0)
	var thick := lerpf(0.65, 1.0, Weather._roll(day, 42))
	var lifts := lerpf(0.16, 0.26, Weather._roll(day, 43))
	return thick * smoothstep(-0.02, 0.03, part) * (1.0 - smoothstep(lifts - 0.07, lifts, part))


## Northern lights on some clear autumn and winter nights.
static func aurora(at: float) -> float:
	if not is_finite(at) or Clock.DAY <= 0.0 or at < 0.0:
		return 0.0
	var day := floori(at / Clock.DAY)
	var season := of(day + 1)
	if season < AUTUMN:
		return 0.0
	if Weather._roll(day, 51) >= (0.35 if season == AUTUMN else 0.6):
		return 0.0
	var dark := 1.0 - smoothstep(-0.25, -0.05, Clock.sun(at))
	return dark * (1.0 - smoothstep(0.02, 0.2, Weather.intensity(at)))


## Snow lying on the ground: a little on the hills all winter, more after a fall.
static func snow_cover(at: float) -> float:
	var w := blend(at).w
	if w <= 0.0:
		return 0.0
	var fallen := 0.0
	for back in 16:
		var then := at - back * 24.0
		fallen = maxf(fallen, Weather.intensity(then) * (1.0 - back / 16.0))
	return clampf(0.32 * w + fallen * w, 0.0, 1.0)


## Fireflies: many on summer evenings, a few in spring and autumn, none in winter.
static func fireflies(weights: Vector4, count: int) -> int:
	return roundi(count * weights.dot(Vector4(0.5, 1.0, 0.35, 0.0)))


static func firefly_time(weights: Vector4) -> bool:
	return Clock.sun() < lerpf(0.02, 0.2, weights.y)


## Cold mornings and nights make breath puffs.
static func breath(weights: Vector4) -> float:
	var cold := weights.w + weights.z * 0.4 + weights.x * 0.15
	var chill := 1.0 - smoothstep(0.1, 0.45, Clock.sun())
	return cold * chill
