class_name Seasons
## Four seasons of seven days, counted the same way as the islanders' wishes.
## Everything here comes from the shared clock, so every player sees the same.

enum { SPRING, SUMMER, AUTUMN, WINTER }

const NAMES := ["spring", "summer", "autumn", "winter"]
const LENGTH := 7
const FESTIVAL_DAY := 4
## What there is to do on it, for the corner of the screen.
const TODAY := ["Flower show at the pier's board", "Swimming race at the pier, lanterns tonight", "Soup by the fire at the pier", "Gifts at the pier, star fish tonight"]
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
const TENDER := ["tomato", "pumpkin", "sunflower", "pea", "peachbloom", "honey_spire", "cocoa", "coffee"]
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
		return "%s\n%s" % [FESTIVALS[fest], TODAY[fest]]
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
	if FieldCrops.LOVES.has(crop):
		return FieldCrops.pace(crop, season, outside)       # each loves its own season
	if season == WINTER and outside:
		return WINTER_PACE if TENDER.has(crop) else WINTER_HARDY_PACE
	if season == SPRING and SPRING_FLOWERS.has(crop):
		return SPRING_PACE
	return 1.0


## Is anything overhead, even glass? Beds under a skylight stay warm, and so does
## everything inside a greenhouse.
static func roofed(base: Base, at: Vector3) -> bool:
	if Greenhouse.covers(base, at + Vector3(0, 0.2, 0)):
		return true
	var c := Pieces.cell_of(at + Vector3(0, 0.2, 0))
	if base.is_room(c):
		return true                    # the seasons stay outside a pod too
	for l in range(1, 6):
		if base.kind_in(Vector4i(c.x, c.y + l, c.z, 1)) == "skylight":
			return true
	return false


## Sun height and colour of the light for each season: soft pastel spring,
## golden summer high up, low amber autumn, low cool winter.
static func sun_arc(weights: Vector4) -> float:
	return weights.dot(Vector4(60.0, 76.0, 52.0, 40.0))


static func light_tint(weights: Vector4) -> Color:
	return _mix([Color("fff0f0"), Color("ffe6b0"), Color("ffd2a0"), Color("e2ecff")], weights)


## Shallow and deep sea colour for each season. Summer is the most turquoise.
static func sea(weights: Vector4) -> Array[Color]:
	var shallow := [Color(0.46, 0.84, 0.78), Color(0.16, 0.86, 0.84), Color(0.33, 0.68, 0.6), Color(0.44, 0.64, 0.72)]
	var deep := [Color(0.06, 0.25, 0.38), Color(0.02, 0.24, 0.46), Color(0.05, 0.19, 0.3), Color(0.08, 0.17, 0.3)]
	return [_mix(shallow, weights), _mix(deep, weights)]


## The sky by day: top, horizon, the haze in the distance and the shade. Alpha
## is how much of it shows.
static func sky(weights: Vector4) -> Array[Color]:
	var top := [Color("86c3ea", 0.55), Color("3f9be0", 0.55), Color("6ea4c8", 0.45), Color("a6c8e2", 0.6)]
	var low := [Color("ffdde6", 0.6), Color("ffe2a6", 0.5), Color("ffcf9c", 0.55), Color("e6eef8", 0.65)]
	var haze := [Color("f1dfe9", 0.45), Color("d6f0f4", 0.2), Color("efd6bc", 0.45), Color("e4ecf4", 0.5)]
	var shade := [Color("e6cfe6", 0.35), Color("f6e2bc", 0.3), Color("ecceb0", 0.25), Color("c4d4ee", 0.3)]
	return [_mix(top, weights), _mix(low, weights), _mix(haze, weights), _mix(shade, weights)]


## Spring mornings are a little hazy; summer air is the clearest. -0.3 to 1.
static func haze(weights: Vector4, at := Clock.now) -> float:
	var part := fposmod(at / Clock.DAY, 1.0) if Clock.DAY > 0.0 else 0.3
	var morning := 1.0 - smoothstep(0.1, 0.24, part)
	return weights.x * (0.3 + 0.7 * morning) - weights.y * 0.3 + weights.z * 0.3 * morning + weights.w * 0.2


## Long light summer evenings: how much further below the horizon the sun can go
## before the sky turns dark.
static func evening(weights: Vector4) -> float:
	return 0.16 * weights.y


static func _mix(colors: Array, weights: Vector4) -> Color:
	var c := Color(0, 0, 0, 0)
	for i in 4:
		c += colors[i] * weights[i]
	return c


## Leaves and grass in linear colour, the same sums as season_leaf() in
## shaders/season.gdshaderinc, for the tests.
static func leaf(c: Color, weights: Vector4, spot := 0.8, turns := 1.0, tip := 0.0) -> Color:
	var green := smoothstep(0.008, 0.05, c.g - maxf(c.r, c.b))
	if green <= 0.0:
		return c
	var v := Vector3(c.r, c.g, c.b)
	var luma := Vector3(0.2126, 0.7152, 0.0722)
	var lum := v.dot(luma)
	var spring := v * Vector3(1.22, 1.18, 0.72) + Vector3(0.04, 0.05, 0.016)
	var summer := v * Vector3(0.5, 0.74, 0.6)
	var summer_lum := summer.dot(luma)
	summer = (Vector3.ONE * summer_lum + (summer - Vector3.ONE * summer_lum) * 1.1).max(Vector3.ZERO)
	var autumn := Vector3(0.56, 0.1, 0.03).lerp(Vector3(0.72, 0.38, 0.04), spot) * clampf(lum / 0.26, 0.55, 1.15)
	autumn = (v * Vector3(1.08, 0.92, 0.62)).lerp(autumn, turns)
	var winter := v.lerp(Vector3.ONE * lum * Vector3(1.06, 1.1, 1.02) + Vector3(0.03, 0.03, 0.032), 0.55 * turns + 0.15)
	winter = winter.lerp(Vector3(0.86, 0.9, 0.96), tip * 0.75)
	var now := spring * weights.x + summer * weights.y + autumn * weights.z + winter * weights.w
	var out := v.lerp(now, green)
	return Color(out.x, out.y, out.z)


## Spring brings more light showers: extra chance on top of the usual one.
static func spring_showers(day: int) -> float:
	return 0.16 if of(day + 1) == SPRING else 0.0


## Summer evenings stay clear: no shower starts after this share of the day.
static func last_shower(day: int) -> float:
	return 0.5 if of(day + 1) == SUMMER else 1.0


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


## Snow lying on the ground: down to the foot of the hills all winter, on the beach too after a fall.
const LIES := 0.78
const STAYS := 768.0                   # seconds until what fell on top is gone again

static func snow_cover(at: float) -> float:
	var w := blend(at).w
	if w <= 0.0:
		return 0.0
	var fallen := 0.0
	for back in 16:
		var then := at - back * STAYS / 16.0
		fallen = maxf(fallen, Weather.intensity(then) * (1.0 - back / 16.0))
	return clampf(LIES * w + fallen * 0.6 * w, 0.0, 1.0)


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
