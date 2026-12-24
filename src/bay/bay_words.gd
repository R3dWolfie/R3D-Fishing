class_name BayWords
## What the people on the pier say when you talk to them, and what they say to each other. Lines are
## about things. People want something, and they're wrong now and then.

## One short line at the side of the screen when the bay has moved on, by step. %s is a name.
const NEWS := [
	"",
	"Somebody left their boat here",
	"%s put lanterns on the first posts",
	"The market boat has its own place at the pier now",
	"The whole pier has lanterns now",
	"There's hot tea by the pier in the evening",
	"%s put up all the lights that were left",
]

const ROWER := ["That's my boat. Can it stay there?", "I'm going to the shop. What day is it?"]
const LAMPS := ["Can you hold the box? Mind the glass.", "I need six more nails. Got any?"]

## The one with a rod at the end of the pier.
const ANGLER := [
	"There's a big one down there. It has my hat.",
	"I had a bite at nine. It was the post.",
	"Got a sandwich? Mine's on the hook.",
	"Two in the bucket. You can have the small one.",
	"Is that your float? Mine's worse.",
	"Mind the bucket. It leaks on that side.",
	"See the hill with the tree? It snores.",
]
## Whoever sits on the edge in the evening. Each of the travellers has their own.
const SITS := {
	"pip": ["A letter for Mister Post. Is that you?", "Does this pier have a number?"],
	"barnaby": ["The piano's in the boat. It's a dry piano.", "This plank creaks in F. Can I have it?"],
	"juno": ["Your pier's 33 metres. I had 31 on the map.", "Can you hold the end of this string?"],
	"tilly": ["Eleven clouds today. One was smoke.", "I counted that cloud twice."],
	"oskar": ["Nice pier. Bit short.", "Somebody's in my place. I'll wait."],
	"minnow": ["I've sat here longest. Ask anybody.", "My foot nearly touches the water. Look."],
	"fern": ["There's a weed here. I watered it.", "Who does your flowers? They're thirsty."],
	"gus": ["Was that a horn? It was a bit flat.", "Eh? No, I'm not selling anything."],
	"ida": ["I rowed here in nine minutes. Or eleven.", "Whose yellow boat is that? I'd beat it."],
	"rolo": ["Have you seen a bun? I had a bun.", "The planks are still warm. Eight out of ten."],
	"birdie": ["I can't stay. My bag's on the boat.", "Which way is north? I'm late for it."],
	"cosmo": ["The moon's late. I brought two chairs.", "Is that a star, or is it Gus?"],
}
const ANYBODY := ["Is this plank taken?", "I took my boots off. One's gone.", "I've got tea. I haven't got a cup."]
## Two next to each other, now and then: one says the first line, the other answers.
const PAIRS := [
	["Is that your boot in the water?", "No. Mine's the other one."],
	["Did you bring the biscuits?", "I brought the tin."],
	["Who lit the lanterns?", "I was going to ask you."],
	["Something touched my foot.", "That was me. Sorry."],
	["How many boats is that?", "Four. That one's a gull."],
	["I'm a bit cold.", "Have half the blanket. The dry half."],
	["What's for supper over there?", "Soup, by the smell. Or socks."],
	["Move up. I'm on a nail.", "I moved already. That was my nail."],
	["Is that island closer than yesterday?", "It's a turtle. It had my carrot."],
	["Mine only hopped twice.", "Flat stone. Throw it low."],
	["What's the paper for?", "A kite. Have you got any string?"],
]
const TEA := ["One each. There are eleven cups.", "It's lemon. The honey's at the bottom.", "Blow on it first. I didn't.", "That cup's a vase. It works."]
const TEA_AGAIN := "You've had yours. The rest is for the others."

# What the screen says.
const TALK := "E  Talk to %s"
const TAKE_TEA := "E  Take a cup of tea"
const FULL := "Your pack is full"
const GOT_TEA := "A cup of honey lemon tea"
const BERTH := "The market boat ties up here in the morning"


static func of(who: String, slot: String, turn: int) -> String:
	var list: Array = ANGLER if slot == "angler" else (TEA if slot == "tea" else SITS.get(who, ANYBODY))
	return list[posmod(turn, list.size())]


## Every line there is, for the test that they fit in one breath.
static func spoken() -> Array:
	var out: Array = ROWER + LAMPS + ANGLER + ANYBODY + TEA + [TEA_AGAIN]
	for two: Array in SITS.values() + PAIRS:
		out.append_array(two)
	return out
