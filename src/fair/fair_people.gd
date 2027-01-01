class_name FairPeople
## What people say at the wheel and at the cabinets. They are the swimmers from the ice cream counter.

const WAIT := ["Is that one empty?", "I want the green one.", "My ring's on the peg. Number three.", "How high is it? Higher than a palm?", "I had soup. Is that bad?", "Do the acorns have a seat belt?"]
const IN := ["It wobbles. I like it.", "I'll hold the rim.", "Which side is the sea?", "My tail's in the way.", "Budge up a bit."]
const TOP := ["I can see my towel.", "There's a boat, and another boat.", "Is that your house? It's small.", "I can see the crab shop.", "Somebody down there is waving. Hello.", "We stopped. Good."]
const OFF := [
	["That was short.", "Was that all of it?", "I didn't see much."],
	["Round and down again.", "My ears are cold now."],
	["I saw the lighthouse twice.", "The ground feels odd.", "I waved at a gull."],
	["We stopped right at the top.", "Again tomorrow, please.", "I could see three islands."],
	["Two rounds, and the top. I'm all dizzy.", "Here, this is for the lever.", "I'm telling my sister about this."],
]
const LATER := ["I'll swim another round first.", "My fur's nearly dry. Later, then."]
const GONE := ["Where did it go?", "It was here a moment ago."]
const PLAY := ["What does the button do?", "Is it my turn?", "I've got wet coins.", "Who is at the top of the list?"]
const WON := ["Did you see that?", "I'm on the list.", "My paw slipped and it worked."]
const LOST := ["There was a jellyfish.", "The button's sticky.", "I'll be back with more coins.", "That crab cheats."]
const LINES := [WAIT, IN, TOP, LATER, GONE, PLAY, WON, LOST]


static func pick(lines: Array, n: int) -> String:
	return lines[posmod(n * 7 + 3, lines.size())]


## "Dot" or "Dot and Hob", for some people in the crowd.
static func names(list: Array) -> String:
	return " and ".join(list.map(func(v: Dictionary) -> String: return ScoopPeople.name_of(v.who)))


static func all_lines() -> Array:
	var out: Array = []
	for list: Array in LINES + OFF:
		out.append_array(list)
	return out
