class_name PrintWords
## What people say at the counter of the print shop. Short, about the thing, and never cross.

const ASK := ["%s, please. %s.", "Can you make %s? %s.", "I'd like %s. %s.", "%s for me. %s."]
## What it's for. Two or three for each, so nobody sounds like the one before.
const LONG := 64                    # letters in one breath
const WHY := {
	"tugboat": ["My last one sank.", "It's for the bath.", "I need something to pull the soap."],
	"duck": ["I've got four. They're all different.", "It goes on the window sill.", "My real duck is lonely."],
	"star": ["One fell off my hat.", "It's for the front door.", "I sat on the old one."],
	"cup": ["My pencils roll.", "Mine has soup in it.", "I've got eleven pencils."],
	"octopus": ["I'll count the arms.", "It can hold my glasses.", "Mine has to have eight."],
	"mushroom": ["I read at night.", "I tried a real one. It went soft.", "It's dark under my stairs."],
	"snail": ["It can keep the door open.", "I know one like that.", "It's for the lettuce bed."],
	"whale": ["I've measured the shelf.", "It won't fit in the bath. I checked.", "It has to look left."],
	"castle": ["The sand one got wet.", "A crab is moving in.", "With a door, or I can't get in."],
	"dragon": ["It's for the letter box.", "Not too cross, please.", "Next door has a dog."],
}
const BACK := ["Me again. Is it done?", "I was near by. Is mine ready?", "I've come about the slip.", "Hello. I'm the one with the slip."]
const LATER := ["I left a kettle on. I'll come back.", "I'll look at the boats and come back.", "My feet are cold. I'll come by again.", "No hurry. I'll come by later."]
const EVENING := ["It's getting dark. I'll come tomorrow.", "I'll row home now. Keep the slip."]
const THERE := ["Is that mine? That's mine.", "Oh, there it is.", "That one's mine. Second from the edge."]
const LOOKING := ["I'm only looking. How much is that one?", "Is that one for sale?", "I came for bread. What's that?", "Can I pick one up?"]
const BUYS := ["I'll take this one.", "This one. It fits in my pocket.", "I'll have it. Don't wrap it."]
const NOTHING := ["Empty shelf. I'm early, then.", "All gone. I'll look again tomorrow."]
const GONE := ["Where's the counter? It was here.", "No shop? I had a list."]
const HAPPY := {
	1: ["It leans a bit. So do I.", "There's a string on it. I'll bite it off.", "One side is flat. It won't roll."],
	2: ["It's still warm.", "I can feel the lines.", "It smells a bit like popcorn."],
	3: ["Look how smooth it is.", "I can't find the seam.", "That's better than my drawing."],
}
const NOT_COLOR := ["That one's %s. I said %s.", "It's nice, but it's %s. I said %s."]
const NOT_THAT := ["That's %s. I said %s.", "I asked for %s."]
const FETCH := ["I've come for the box.", "Is that the big box? I brought a rope.", "I'm here for all of them."]
const FETCHED := ["It's heavier than I thought.", "I'll count them in the boat.", "They rattle. Good."]
const HELLO := ["I can wait. I've got a sandwich.", "Does it always wobble like that?", "Is that smoke? No, it's my tea.", "I like the sound it makes."]

## Letters: who for, how many. from: the printer it takes. colors []: any.
const BIG := [
	{"from": 2, "model": "duck", "n": 6, "colors": [], "line": "Six ducks, any colours. The pond has none"},
	{"from": 2, "model": "snail", "n": 4, "colors": [], "line": "Four snails, any colours. It's for a slow race"},
	{"from": 2, "model": "cup", "n": 5, "colors": ["plain"], "line": "Five pencil cups in cream. We drew on the old ones"},
	{"from": 2, "model": "star", "n": 8, "colors": ["sunflower"], "line": "Eight yellow stars. The ceiling is ready"},
	{"from": 2, "model": "mushroom", "n": 3, "colors": ["poppy"], "line": "Three red mushroom lamps. The hall is long"},
	{"from": 2, "model": "tugboat", "n": 6, "colors": [], "line": "Six tugboats, any colours. One each, or there's shouting"},
	{"from": 3, "model": "castle", "n": 1, "colors": ["tulip", "daisy"], "line": "A castle in pink and white. It goes on a cake"},
	{"from": 3, "model": "whale", "n": 2, "colors": ["bluebell", "daisy"], "line": "Two whales, blue and white. They have to match"},
	{"from": 3, "model": "dragon", "n": 2, "colors": [], "line": "Two dragons, any colours. One for each gate post"},
	{"from": 3, "model": "octopus", "n": 5, "colors": [], "line": "Five octopuses, any colours. We knit for them"},
]


static func ask(slip: Dictionary) -> String:
	var n := int(slip.id)
	var line := PrintShopData.pick(ASK, n)
	var what := PrintShopData.one(slip.model)
	if line.begins_with("%s"):
		what = PrintShopData.upper(what)
	var out := line % [what, PrintShopData.upper(PrintShopData.color_words(slip.colors, slip.model))]
	var why: String = PrintShopData.pick(WHY.get(slip.model, BrassWords.WHY.get(slip.model)), n + n / 3)
	return out + " " + why if out.length() + why.length() < LONG else out


## Why a print isn't the one they asked for.
static func not_that(item: String, slip: Dictionary, n: int) -> String:
	var it := PrintData.read(item)
	if it.model == slip.model:
		return PrintShopData.pick(NOT_COLOR, n) % [PrintShopData.color_words(it.colors, it.model), PrintShopData.color_words(slip.colors, slip.model)]
	var line: String = NOT_THAT[posmod(n, 2)]
	return line % ([PrintShopData.one(it.model), PrintShopData.one(slip.model)] if posmod(n, 2) == 0 else PrintShopData.one(slip.model))


static func happy(item: String, n: int) -> String:
	var it := PrintData.read(item)
	var how := HAPPY if PrintData.MODELS.has(it.model) else (BrassWords.HAPPY_BRASS if BrassData.metal(it.model) else BrassWords.HAPPY)
	return PrintShopData.pick(how[int(it.stars)], n)


## Every letter there is. The ones for wood and brass come after the others, saves count them.
static func letters() -> Array:
	return BIG + BrassWords.BIG


## Everything anybody may say here, for the test that reads it all.
static func all_lines() -> Array:
	var out: Array = BACK + LATER + EVENING + THERE + LOOKING + BUYS + NOTHING + GONE + FETCH + FETCHED + HELLO + BrassWords.all_lines()
	for list: Array in HAPPY.values() + WHY.values():
		out.append_array(list)
	for model: String in PrintData.MODELS.keys() + BrassData.THINGS.keys():
		for n in 12:
			out.append(ask({"id": n, "model": model, "colors": ["bluebell", "lavender"]}))
			out.append(not_that(PrintData.id("star", 2, ["plain"]), {"model": model, "colors": ["bluebell", "lavender"]}, n))
	for row: Dictionary in BIG:
		out.append(row.line)
	return out
