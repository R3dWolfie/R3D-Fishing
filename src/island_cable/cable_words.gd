class_name CableWords
## What the cable house and the posts say, and what islanders say about their lamps.

## The first one when the cable goes in, the others in passing afterwards.
const LINES := [
	["It's on. Is that my yard? I thought there was less wool in it.",
		"The radio has one song. I know where the tuba comes in now.",
		"I pay for sparks by the night. Can I have half a night for half?"],
	["Now I can see the soup. It's orange. I thought it was green.",
		"The sign says SOUP. Somebody rowed over and asked for bread.",
		"I leave the big lamp on over the pot. The gull likes it too."],
	["Another lamp. Where do I put the match in?",
		"I spent ten minutes blowing at that one. You have to turn it off somewhere.",
		"The round one goes round. I watched it and my sardines burnt."],
	["How bright. I can see who rows by now. It was Finch again.",
		"The moths came. I've told them about the wool.",
		"I read until late. The book is about a lamp. It isn't very good."],
	["Wait, I'll measure it. That's eleven lamps, or twelve.",
		"I fish under the lamp now. I caught the rope twice.",
		"The cable is as thick as my thumb. I checked it against both."],
]


static func isle_name(isle: int) -> String:
	return IsleStories.PEOPLE[isle].isle


## How things stand, in one line, on the prompt of the house.
static func reading(cable: IslandCable, p: Base.Piece) -> String:
	var why := why_not(cable, p)
	var last: Dictionary = p.data.get("last", {})
	var paid := "" if last.is_empty() else (". Yesterday brought $%d" % last.sum if int(last.sum) > 0 else ". Nothing yesterday")
	if not why.is_empty():
		return why + (paid if why.length() + paid.length() < 76 else "")
	var n := CableData.served(p, cable.world.isles.sites).size()
	if cable.sends < 0.05:
		return "The islands have enough for the night" + paid
	return "Sends %.1f sparks a second to %d island%s" % [cable.sends, n, "" if n == 1 else "s"] + paid


## Why nothing goes out, or "". The same on every computer.
static func why_not(cable: IslandCable, p: Base.Piece) -> String:
	if cable.world.isles.sites.is_empty():
		return "There are no islands in this world"
	if CableData.served(p, cable.world.isles.sites).is_empty():
		return "No island has a cable yet"
	if CableData.rests(p):
		return "The tin is full. Empty it and the islands get sparks again"
	var power := cable.world.base.power
	var grid: Power.Grid = power._grid_of.get(p.id) if Power.available() else null
	if grid == null or not PowerWords.supplied(grid):
		return "No sparks here yet. Put something that makes them close by"
	if PowerWords._switched_off(power, grid):
		return "The switch has this grid off"
	if cable.sends < 0.05 and not cable.full():
		return "You have no sparks left over right now"
	return ""


static func post(cable: IslandCable, isle: int) -> String:
	var p := cable.house()
	if not CableData.lines(p).has(isle):
		return "A socket for a cable from your cable house"
	var have := roundi(float(cable.jars.get(isle, 0.0)) * CableData.WANTS[isle])
	if CableData.lines(p)[isle].on:
		return "%s, lit. %d of %d sparks left" % [isle_name(isle), have, roundi(CableData.WANTS[isle])]
	return "%s has %d of %d sparks for the night" % [isle_name(isle), have, roundi(CableData.WANTS[isle])]
