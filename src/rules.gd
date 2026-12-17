class_name Rules
## What a world plays by. The host picks, everyone else is told when they join.

const DEFAULTS := {
	"scary": false,          # the creature bites and steals, instead of being a friend
	"hunger": 1.0,           # how fast you get hungry. 0 turns food off
	"thirst": 1.0,           # how fast you get thirsty. Thirst only slows you down a little. 0 turns it off
	"air": 1.0,              # how long air lasts
	"growth": 1.0,           # how fast crops, trees and machines go
	"day_minutes": 14.0,
	"rain": 1.0,
	"prices": 1.0,           # what fish sell for
	"free_building": false,  # building costs nothing and all ideas are open
	"free_ideas": false,     # all ideas are open
}
const LIMITS := {"hunger": [0.0, 10.0], "thirst": [0.0, 10.0], "air": [0.1, 20.0], "growth": [0.1, 50.0], "day_minutes": [1.0, 240.0], "prices": [0.0, 50.0], "rain": [0.0, 2.0]}

static var now: Dictionary = DEFAULTS.duplicate()


static func reset() -> void:
	now = DEFAULTS.duplicate()


## Takes rules from a file or a host. Anything unknown or odd is left at its default.
static func apply(given: Dictionary) -> void:
	reset()
	for key: String in DEFAULTS:
		if not given.has(key):
			continue
		if DEFAULTS[key] is bool:
			now[key] = given[key] if given[key] is bool else DEFAULTS[key]
		elif given[key] is float or given[key] is int:
			now[key] = clampf(float(given[key]), LIMITS[key][0], LIMITS[key][1])
			if key == "rain":
				now[key] = roundf(now[key])


static func on(key: String) -> bool:
	return now[key]


static func much(key: String) -> float:
	return now[key]
