class_name CafeTales
## Every line of the regulars and of the parties, spoken or written, in this one file.
##
## How people here talk: each line is about a thing. They want something while they say it, they
## are wrong now and then, and each has a way of talking. Nothing wise, nothing poetic, no neat
## little turn at the end. Two lines at most, and no exclamation marks.

## `sits`: their own chair was free. `other`: somebody's on it. `loved`: they got the food they
## come for. `fine` and `poor`: something else. `likes`: what to cook, when you ask. `bits`: what
## they tell after the 2nd, 4th, 6th and 9th good evening, two lines each.
const REGULARS := {
	"minnow": {                          # quick, counts everything, gets it wrong
		"sits": "I'm first. Am I first?",
		"other": "That's my chair. I'll have this one.",
		"loved": "Two of these, please. One now, one after.",
		"fine": "Good. I finished first, I think.",
		"poor": "I've had bigger ones. I ate it.",
		"likes": "Skewers, please. The ones with the tail on.",
		"bits": [
			["These are my sitting books. One's about drains.", "Can you hold this one while I get up?"],
			["I got here at four. Was anybody before me?", "The gull doesn't count."],
			["I'm saving up for a tall chair. I've got $9.", "How much is this one?"],
			["I came third in the egg race. My egg was fine.", "They gave me the wrong ribbon. You have it."],
		]},
	"oskar": {                           # short sentences, no "I" when it can be left out
		"sits": "Same chair. One leg's short.",
		"other": "Somebody's on my chair. That one, then.",
		"loved": "That's the one. Salt's right.",
		"fine": "Good, that. Bit more salt.",
		"poor": "It was hot. Is there bread?",
		"likes": "Chowder, if there's any. The thick one.",
		"bits": [
			["That's my float. Leave it in the glass.", "Don't wash it. The paint comes off."],
			["Had a cod on it once. Two metres. Or three.", "Is there more bread?"],
			["Boat leaks in front. I sit at the back.", "Got any tar? Cork would do."],
			["Bought a new float on Tuesday. A blue one.", "You can have the old one. It's in the box."],
		]},
	"gus": {                             # hears badly, asks what that noise was
		"sits": "Eh? Yes, I'm sitting down.",
		"other": "Is that chair taken? Eh? This one, then.",
		"loved": "What's in this? Pepper? Leave the pot here.",
		"fine": "Very nice. What was it?",
		"poor": "Was that the soup? Or the water?",
		"likes": "Fish pie, with the crust. Did I say crust?",
		"bits": [
			["I bring my own spoon. Yours fall out of my paw.", "Could you fill the bowl up to here?"],
			["I tuned the big horn today. It's a B. Or a D.", "Is that rain, or the pan?"],
			["A goat answers the horn on the west rocks now.", "I need a longer pipe. Do you know anybody?"],
			["This horn's too small for a boat. It's for a table.", "You blow in the thin end, I think."],
		]},
	"rolo": {                            # polite, writes everything down, falls asleep
		"sits": "My table. May I have the small plate?",
		"other": "My seat's taken. Does this one creak?",
		"loved": "Nine out of ten. The plate was cold.",
		"fine": "Seven out of ten. May I keep the spoon?",
		"poor": "Five out of ten. The bowl was good.",
		"likes": "Is there custard? I had one on Monday to compare.",
		"bits": [
			["I write puddings down. This is number 412.", "How do you spell custard?"],
			["I gave you an eight. The bowl was too flat.", "Have you got a deeper one?"],
			["Was I asleep? Did I finish the pudding?", "Please write down that I finished it."],
			["I had a pudding made in china. It keeps.", "The cherry was missing, so I glued one on."],
		]},
	"juno": {                            # exact, measures things, corrects herself
		"sits": "This table's level. I checked it with an egg.",
		"other": "Somebody's at my table. Is that one level?",
		"loved": "Don't clear it yet. I'll draw the bowl.",
		"fine": "Good. There's a bit of it on the map now.",
		"poor": "I measured it. It's nine centimetres.",
		"likes": "The glowing one, please. My lamp's empty.",
		"bits": [
			["I'm drawing the bay and I've run out of blue.", "Have you got a blue pencil? Or a mussel?"],
			["Your pier's on it now. It has eleven posts.", "Could you count them? I did it from a boat."],
			["There's a hole out there, forty metres deep.", "My good ruler's in it. It's yellow."],
			["The map's done. One island is soup. I left it in.", "It's for your wall. Hang it with north up."],
		]},
	"barnaby": {                         # slow, thinks in doors, stairs and weights
		"sits": "Good chair. Is it oak? It's heavy.",
		"other": "I'll sit here, then. Does it hold a rhino?",
		"loved": "Could you put the rest of it in a jar?",
		"fine": "That was nice and heavy.",
		"poor": "I could carry a few more of those.",
		"likes": "Crab cakes. Six, if the plate holds six.",
		"bits": [
			["These are my keys. I practise on tables.", "Could you move the salt? It's on the low C."],
			["There's a grand piano in my boat right now.", "Can it stay at your pier till Thursday?"],
			["A cat lives in one piano. I can't sell it.", "Could I have the fish skins for her?"],
			["Five keys fell off. I put hooks on them.", "It's for coats. The black ones take hats."],
		]},
}

## What they leave in a box after the 9th good evening: its name, and what's written about it.
const TOKENS := {
	"minnow": ["Egg race ribbon", "It says First. Minnow came third"],
	"oskar": ["Oskar's old float", "Red and white, with a tooth mark in it"],
	"gus": ["Table foghorn", "Too small for a boat. It works"],
	"rolo": ["China pudding", "The cherry is glued on"],
	"juno": ["Juno's map of the bay", "The brown island is soup"],
	"barnaby": ["Piano key rack", "Five keys and five hooks, for coats and hats"],
}
const HANGS_UP := "Hang it on a wall or stand it on a table"
const HOOKS_UP := "Hang it on a wall"
const STANDS := "Stand it on a table"
const TOOT := "E  Blow it"
const POKE := "E  Poke it"
const PLAY := "E  Play it"
const PLACE := "%s's place. Comes for %s"         # the mat under a regular's plate
const LEFT := "%s left you a present"

# ------------------------------------------------------------------ parties

## Who asks, for what, and what they say: at the sign, when you say yes, and with their cup up.
## `for` is what it's called on the sign and on the picture.
const PARTIES := {
	"gus": {"kind": "birthday", "for": "Aunt Ottilie's birthday", "folk": ["ottilie"],
		"ask": ["My aunt turns eighty. She wants to eat out.", "Have you got a chair with arms?"],
		"yes": "Good. I'll tell her. I'll tell her twice.",
		"toast": ["This is for my aunt. Somebody tap her.", "She's eighty-two today. Cups up."]},
	"minnow": {"kind": "birthday", "for": "Minnow's birthday", "folk": [],
		"ask": ["It's my birthday soon. I want a real party.", "With a cake. I've got the candle already."],
		"yes": "Good. I'll come early and count the chairs.",
		"toast": ["It's my birthday, so I stand on the chair.", "Cups up. Who's got mine?"]},
	"rolo": {"kind": "wedding", "for": "Leo and Nan's wedding", "folk": ["leo", "nan"],
		"ask": ["My brother's marrying the cheese lady.", "I do the speech. I'll need a lamp for it."],
		"yes": "Thank you. I'll need a glass of water too.",
		"toast": ["Page one. My brother and I shared a bath.", "Cups up. I'll do page two after the cake."]},
	"oskar": {"kind": "crew", "for": "The herring boat's supper", "folk": ["stig", "tove", "rut", "olle"],
		"ask": ["The herring boat's back. Got a table?", "Not herring, please. They've got herring."],
		"yes": "Good. I'll tell them to wash.",
		"toast": ["They're back. One boot's missing.", "Cups up."]},
	"juno": {"kind": "crew", "for": "The survey boat's supper", "folk": ["tove", "stig", "olle", "rut"],
		"ask": ["The survey boat's back. They measured the reef.", "They need a big table. The map's two metres."],
		"yes": "Thanks. I'll bring the string and the pins.",
		"toast": ["The reef's 340 metres. We had 320 before.", "Cups up. Not over the map, please."]},
	"barnaby": {"kind": "crew", "for": "The piano crew's supper", "folk": ["olle", "rut", "stig", "tove"],
		"ask": ["The piano crew's back. It was 19 pianos.", "They'd like to sit down. Can it be here?"],
		"yes": "Good. They can move the tables if you like.",
		"toast": ["Nineteen pianos. One's still in the harbour.", "Cups up. Mind the lamp."]},
	# Any neighbour who doesn't live here asks for one of these.
	"a neighbour, wedding": {"kind": "wedding", "for": "Ada and Bo's wedding", "folk": ["ada", "bo"],
		"ask": ["My cousin's marrying a man with a ferry.", "They want cake. He asked about it twice."],
		"yes": "Good. I'll iron the tablecloth. Have you got an iron?",
		"toast": ["They met on his ferry. She had a goat with her.", "Cups up. Where's the ring? There."]},
	"a neighbour, birthday": {"kind": "birthday", "for": "%s's birthday", "folk": [],
		"ask": ["I'm forty soon, and I've only got a kettle.", "Could you do the food? I'll wash up."],
		"yes": "Good. I'll bring the kettle anyway.",
		"toast": ["I got a wheelbarrow. It's green. It's outside.", "Cups up."]},
	"a neighbour, crew": {"kind": "crew", "for": "The bean boat's supper", "folk": ["rut", "olle", "tove", "stig"],
		"ask": ["My sister's boat is back. They had beans since May.", "Could they eat here? The boots stay outside."],
		"yes": "Good. No beans, if you can.",
		"toast": ["I looked in the bags. The beans are gone.", "Cups up."]},
}

## People who only come to parties.
const FOLK_NAMES := {"ottilie": "Aunt Ottilie", "leo": "Leo", "nan": "Nan", "ada": "Ada", "bo": "Bo", "stig": "Stig", "tove": "Tove", "rut": "Rut", "olle": "Olle"}

const NO := ["All right. I'll ask another week.", "That's fine. I'll ask the bakery too.", "No? Then I'll keep the candles."]
const NOBODY := "Nobody here. I'll come back tomorrow."
const ARRIVE := ["Where do the coats go?", "Which end is mine? I'm left-handed.", "I brought a chair. Do you need a chair?"]
const TALK := [
	["Is this my cup or yours?", "Yours. Mine has a chip."],
	["Did you bring the present?", "It's in the boat. It's a ladder."],
	["How many chairs are there?", "Eleven. One's wet."],
	["Can you reach the salt?", "With the long spoon, maybe."],
	["What's the green bit?", "Cabbage. I had two."],
	["Is there more butter?", "It's under your elbow."],
]
const BREAD := ["I'll have bread. The bread's good.", "I had a sandwich on the boat. It was egg."]
const TREAT := ["I'd like the piece with the most on it.", "Is that ours? Can I have the end?"]
const NO_TREAT := "No cake? I've got biscuits in my coat."
## Something goes wrong by itself, one of these three. Whoever it happens to, then the next one.
const DROPPED := ["My piece fell off. Where did it go?", "Something's on my hat. Is it cake?"]
const STRING := ["The string's down. It's round my ears.", "Hold still. No, the other way."]
const PAPER := ["Eggs, lamp oil, two brooms. Wrong list.", "Who's got the paper with the speech on it?"]
const RECORD := "There's a record player. Put the boat one on."
const BOX := "Somebody wind the music box, please."
const HUM := "No record player? I'll sing the low part."
const PHOTO := ["Everybody look here. I count to three.", "I had my mouth full. Is that all right?"]
const BYE := ["We'll take the rest home in the hat.", "Whose coat is this? It isn't mine.", "That was a good plate. I had two."]
const BYE_LESS := ["We ate the bread, so that was fine.", "I'd have had one more. Next time."]

# What the screen says.
const ASKS := "%s asks for %s %s, %d guests\nThey'd like %s"
const ASKS_KEYS := "E  Yes    X  Another time"
const A_TREAT := "a cake or a dish of your own"
const A_CAKE := "a cake"
const MORE := "more"
const BOOKED := "%s is %s. The sign says what's missing"
const SIGN := "The party %s still needs %s"
const SIGN_READY := "All the food for the party %s is here"
const SHORT := "Still missing: %s"
const READY := "The food for it is all here"
const TODAY := "%s is this evening"
const BEGINS := "%s. They'd like %s"
const TREAT_NOW := "They'd like the cake now. Put it on the pass"
const DISH_NOW := "They'd like the cake now, or your own dish. Put it on the pass"
const STILL_ON := "They're still at the table"
const MOVED := "Nobody was here for %s. They come tomorrow evening"
const BROKEN_OFF := "%s stops here for today. They come again tomorrow evening"
const OVER := "They leave $%d on top, and a picture. Hang it up in any frame"
const OVER_FAR := "They leave $%d on top"


## A title in the middle of a sentence.
static func inside(title: String) -> String:
	return "the " + title.trim_prefix("The ") if title.begins_with("The ") else title


static func days(n: int) -> String:
	return "today" if n <= 0 else ("tomorrow" if n == 1 else "in %d days" % n)


## Lines that anybody at a party may say.
static func anyone() -> Array:
	var out: Array = NO + [NOBODY] + ARRIVE + BREAD + TREAT + [NO_TREAT] + DROPPED + STRING + PAPER + [RECORD, BOX, HUM] + PHOTO + BYE + BYE_LESS
	for two: Array in TALK:
		out.append_array(two)
	return out


static func spoken() -> Array:
	var out := anyone()
	for row: Dictionary in REGULARS.values():
		out.append_array([row.sits, row.other, row.loved, row.fine, row.poor, row.likes])
		for bit: Array in row.bits:
			out.append_array(bit)
	for row: Dictionary in PARTIES.values():
		out.append_array(row.ask + [row.yes] + row.toast)
	return out
