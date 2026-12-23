class_name CafeDays
## Evenings that are a little different: a feast on each festival, and for a place with four
## shells a full moon dinner on the last day of every week. More boats come, and guests pay a
## little more under the moon.

const EVENING := 0.40
const MOON_FROM := 4
const FEASTS := ["Blossom feast", "Long light feast", "Lantern feast", "Star feast"]


static func moon_day(day := 0) -> bool:
	return Seasons.day_in(day if day > 0 else Clock.day()) == Seasons.LENGTH


static func special(shells := 5) -> String:
	if Seasons.festival(Clock.day()) >= 0:
		return "feast"
	return "moon" if shells >= MOON_FROM and moon_day() and Clock.part() > EVENING else ""


static func title(shells := 5) -> String:
	match special(shells):
		"feast":
			return FEASTS[Seasons.now()]
		"moon":
			return "Full moon dinner"
	return ""
