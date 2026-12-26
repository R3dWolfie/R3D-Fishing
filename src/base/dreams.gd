class_name Dreams
extends RefCounted
## What somebody dreams in a cosy room: always about something that stands in it. It's only words,
## what the night is good for stays in Cosy.

const OF := {
	"light": ["You dreamed of a lighthouse", "You dreamed it was noon all night", "You dreamed your lamp walked you home"],
	"seat": ["You dreamed of a very long sofa", "You dreamed your chair could walk", "You dreamed you sat down. That was all of it"],
	"table": ["You dreamed of pancakes", "You dreamed of a table with forty chairs", "You dreamed somebody else did the dishes"],
	"fire": ["You dreamed of soup", "You dreamed of toast", "You dreamed it snowed and you didn't have to go out"],
	"soft": ["You dreamed of a field of moss", "You dreamed of new socks", "You dreamed the floor was a pillow"],
	"walls": ["You dreamed somebody in the picture waved", "You dreamed of your own house, but bigger", "You dreamed of a wall with nine doors"],
	"green": ["You dreamed of a garden", "You dreamed of a potato as big as a boat", "You dreamed the flowers talked about you"],
	"keepsake": ["You dreamed of a fish. It asked how you are", "You dreamed of the one that got away", "You dreamed of a shelf that goes on and on"],
}
const UNDER_WATER := ["You dreamed of a fish in pyjamas", "You dreamed you had gills", "You dreamed of a dry pair of trousers"]
const ABOARD := ["You dreamed of land", "You dreamed the boat had legs", "You dreamed somebody else was steering"]

static var _last := ""


## One of them, and never last night's again.
static func pick(answer: Dictionary) -> String:
	var all: Array = []
	for comfort: String in answer.have:
		all.append_array(OF.get(comfort, []))
	if answer.get("pod", false):
		all.append_array(UNDER_WATER)
	if answer.get("aboard", false):
		all.append_array(ABOARD)
	all.erase(_last)
	if all.is_empty():
		return ""
	_last = all.pick_random()
	return _last
