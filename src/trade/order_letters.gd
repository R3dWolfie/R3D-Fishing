class_name OrderLetters
extends RefCounted
## Who orders what, and every line they write. One place for all of it.
##
## How they write: about things, wanting something, wrong now and then, each in their own way. Purl haggles,
## Marm feeds people, Wicket forgets, Moth keeps an eye on everybody, Tuck measures and gets it wrong.
## Nothing wise, no neat turn at the end, no exclamation marks.
##
##   who    islander's id, or a name of somebody from far away
##   good   what they want. "raw" for one certain kind, "same" when they all have to be alike
##   n      how many
##   from   how many orders a company has sent off before this one comes
##   days   a wish for a day. In time brings something on top, late only brings a joke
##   needs  what the company has to have built before
##   scene  what's on the drawing in the thank-you letter, with words under it: see order_picture.gd
const LIST := {
	"marm_jam": {"who": "marm", "good": "jam", "n": 6, "from": 0, "bonus": 10, "scene": "table",
		"ask": "I made jam and it hasn't set. It's in the teapot now.\nHave you got six jars of yours? Any kind.\nI'll say I made it.",
		"thanks": "They think it's mine. Purl had four of them.\nDon't tell her. I need a recipe by Friday."},
	"wicket_pickles": {"who": "wicket", "good": "pickles", "n": 6, "from": 1, "bonus": 12, "scene": "boat", "words": "A week's worth",
		"ask": "I'm out on the boat for a week and I need things that keep.\nSix jars of pickles, please.\nI'll bring the jars back. I know I said that about the bucket.",
		"thanks": "It was one day. I'd read the map upside down.\nI ate all six on the way home and now I can't look at the sea."},
	"tuck_shelf": {"who": "tuck", "good": "jam", "n": 8, "from": 2, "bonus": 14, "scene": "shelf",
		"ask": "I built a shelf. It's exactly eight jars long.\nI measured it with a carrot.\nEight jars of jam, please, so I can see.",
		"thanks": "It's nine jars long. I put a boot at the end.\nIt's a good boot. The shelf's level now, too."},
	"moth_candles": {"who": "moth", "good": "candle", "n": 6, "from": 3, "bonus": 14, "scene": "window", "words": "From my window",
		"ask": "There's been a light on at Wicket's until two, three nights now.\nI want to know what's going on in there.\nSix candles, please. I can't see what I'm writing down.",
		"thanks": "Wicket was looking for a pair of shoes and wearing them.\nSix candles in one window is a lot. I got waved at."},
	"purl_red": {"who": "purl", "good": "jam", "n": 10, "from": 4, "same": true, "bonus": 16, "scene": "table",
		"ask": "Ten jars, all the same kind. I'm selling them on.\nYou didn't read that.\nWhat's the price if I take the lids off myself?",
		"thanks": "Sold nine. I opened one to see how it's made.\nThen I needed a spoon to see it better."},
	"tuck_legs": {"who": "tuck", "good": "pickles", "n": 16, "from": 5, "same": true, "bonus": 26, "scene": "legs", "words": "One was hungry",
		"ask": "I made a table and ran out of wood for the legs.\nFour jars of pickles on top of each other are exactly right.\nSixteen, please, all the same kind, or it rocks.",
		"thanks": "It stood very well until lunch.\nThen somebody wanted a pickle. We eat on the slope now."},
	"pim_wedding": {"who": "Pim", "good": "jam", "n": 40, "from": 6, "needs": Goods.WAREHOUSE, "same": true, "days": 4, "bonus": 80, "scene": "wedding",
		"ask": "I'm marrying Odd on the long pier. Every guest gets a jar.\nThey have to be the same red. All forty.\nMy mother has a paint card and she's bringing it.",
		"thanks": "My mother held the card next to every jar. It took an hour.\nOdd sat on the cake. We put the jam on that.",
		"late": "We got married without jam and then again with it.\nOdd cried at both. The goat ate the first cake."},
	"wicket_candles": {"who": "wicket", "good": "candle", "n": 12, "from": 7, "bonus": 20, "scene": "boat", "words": "Number seven",
		"ask": "The lamp in my hat's gone out. I'll have to use candles.\nCan you do twelve? One for the hat.\nThe others are for when I forget and go swimming.",
		"thanks": "I went swimming with number one. And with number two.\nNumber seven lasted until lunch. I had toast off it."},
	"marm_brother": {"who": "marm", "good": "pickles", "n": 12, "from": 7, "same": true, "bonus": 20, "scene": "table", "guest": "brother", "words": "My brother, jar nine",
		"ask": "My brother's coming to stay. He has pickles with everything. He has them with cake.\nTwelve jars, all the same kind.\nIf one's different he asks about it all evening.",
		"thanks": "He asked where they're from, so I told him about you.\nHe's staying another week. That's your fault, a bit."},
	"nell_gran": {"who": "Nell", "good": "candle", "n": 100, "from": 8, "needs": Goods.GATE, "days": 6, "bonus": 160, "scene": "cake", "words": "Gran, a hundred",
		"ask": "Gran's going to be a hundred and she wants every single candle.\nThe baker says the cake has to be as long as the boat.\nA hundred, please. She's been practising with soup.",
		"thanks": "She blew out sixty and sat down. Then she did the other forty.\nThe cake was mostly wax. Gran had two slices.",
		"late": "They came after the party, so we had the party again.\nGran says that makes her a hundred and one."},
}

## Names people from far away sign with, and what they look like.
const FAR := {
	"Pim": {"animal": "rabbit", "fur": 23, "mark": 7, "body": "chubby", "wear": {"hat": ["flower_crown", 7], "bottom": ["long_skirt", 7], "neck": ["heart_choker", 9]}},
	"Nell": {"animal": "coyote", "fur": 22, "mark": 23, "body": "chubby", "wear": {"hat": ["big_bow", 9], "top": ["striped_shirt", 13]}},
	"Gran": {"animal": "coyote", "fur": 7, "mark": 23, "body": "rounder", "wear": {"face": ["round_glasses", 6], "neck": ["scarf", 17], "top": ["flannel", 26]}},
	"brother": {"animal": "dog", "fur": 0, "mark": 21, "body": "rounder", "wear": {"hat": ["cap", 13], "top": ["overalls", 26]}},
	"Odd": {"animal": "wolf", "fur": 33, "mark": 7, "body": "rounder", "wear": {"top": ["suit", 13], "neck": ["bow_tie", 1]}},
}


static func spec(kind: String) -> Dictionary:
	return LIST.get(kind, {})


static func name_of(kind: String) -> String:
	var who := str(spec(kind).get("who", ""))
	for person: Dictionary in IsleStories.PEOPLE:
		if person.id == who:
			return person.name
	return who


## "six jars of jam", "ten jars of jam, all the same kind".
static func wants(kind: String, raw := "") -> String:
	var it := spec(kind)
	if it.is_empty():
		return ""
	var fixed: String = it.get("raw", raw)
	if not fixed.is_empty():
		return Goods.some(it.n, it.good, fixed)
	return Goods.any(it.n, it.good) + (", all the same" if it.get("same", false) else "")
