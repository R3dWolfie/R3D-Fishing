class_name BrassWords
## What people say about turned and carved things, and the letters for many of them. Short, and about the thing.

const WHY := {
	"top": ["The old one rolled under the stove.", "We race them on the table.", "It's for rainy days."],
	"pawn": ["The dog has the other one.", "We play with a button instead.", "I'm one short. I lose because of it."],
	"eggcup": ["My egg falls over.", "I hold mine with a sock.", "There's only one, and we're two."],
	"bowl": ["It's for the nuts.", "Mine has a hole. I eat fast.", "For the keys. I've got one key."],
	"holder": ["Mine is a bottle.", "The wax is on my good table.", "I read in the bath."],
	"bell": ["Nobody hears me knock.", "It's for the goat.", "Dinner is always cold."],
	"rocker": ["It's for my desk. I get bored.", "My sister has one. Hers squeaks.", "It nods when I talk."],
	"fishsign": ["People think we sell bread.", "It goes on the boat shed.", "The last one had a horse on it."],
	"box": ["It's for my teeth. The old ones.", "I've got nine buttons now.", "I keep a stone in it."],
	"number": ["I'm number 7. So is next door.", "The post goes to my aunt.", "The paint came off. Now I'm a 1."],
}
const HAPPY := {
	1: ["It wobbles. I'll put a coin under it.", "That's a bump. I like a bump.", "One side is fatter. So is my cat."],
	2: ["It smells of sawdust.", "It's lighter than it looks.", "You can see the grain."],
	3: ["Feel that. No, feel it.", "Not one splinter. I looked.", "It's so smooth I dropped it."],
}
const HAPPY_BRASS := {
	1: ["There's a dent. I'll turn it to the wall.", "It leans a bit. So do I.", "It hums when I hold it."],
	2: ["It's heavier than it looks.", "It's still warm.", "I'll never lose this. It's too yellow."],
	3: ["I can see my nose in it.", "It shines. I'll need a cloth.", "I thought it was gold. Don't tell anybody."],
}
## Like PrintWords.BIG. at: the machine it takes.
const BIG := [
	{"from": 0, "at": "lathe", "model": "eggcup", "n": 4, "colors": [], "line": "Four egg cups, any colours. It's Sunday"},
	{"from": 0, "at": "lathe", "model": "pawn", "n": 8, "colors": ["plain"], "line": "Eight chess pieces. The tide took ours"},
	{"from": 0, "at": "lathe", "model": "bell", "n": 3, "colors": ["plain"], "line": "Three bells. One for each goat"},
	{"from": 0, "at": "cnc", "model": "number", "n": 4, "colors": ["plain"], "line": "Four door numbers. We can't agree who's 7"},
	{"from": 0, "at": "cnc", "model": "rocker", "n": 3, "colors": ["sunflower"], "line": "Three rocking ducks in yellow. For a waiting room"},
]


## Everything anybody may say, for the test that reads it all.
static func all_lines() -> Array:
	var out: Array = []
	for list: Array in WHY.values() + HAPPY.values() + HAPPY_BRASS.values():
		out.append_array(list)
	for row: Dictionary in BIG:
		out.append(row.line)
	return out
