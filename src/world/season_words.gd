class_name SeasonWords
## What the islanders and neighbours say on festival days, and a little about the season.

## One line for each islander (Purl, Marm, Wicket, Moth, Tuck) at each festival.
const ISLANDERS := [
	[
		"I put daisies on the mill sails. They're coming off. Mind your head.",
		"There's blossom in the spring, so there's blossom in the soup. It's blossom soup.",
		"Is it a party? There are petals in all my lamps and nobody told me.",
		"I was given a flower crown. There's an ant in it.",
		"There's a flower show at your pier. I've got a sunflower for it. It's three metres, so I'm bringing it lying down.",
	],
	[
		"Light a paper boat at the end of the pier when the sun goes down. Mine's made out of a bill.",
		"We're eating outside tonight. Bring a chair. Bring two, somebody always forgets.",
		"Why's it still light? I've been waiting to do the lamps since supper.",
		"There's a swim race at the pier today. I'm not going in. I'm writing down who wins.",
		"I swam round the buoys this morning. I counted nine. There might be three.",
	],
	[
		"Somebody hung lanterns in the trees by the pier. That's my twine. I want it back after.",
		"There's soup by the pier fire tonight. Take a bowl. That's a small bowl.",
		"Everybody's got a lamp out tonight. Which ones are mine?",
		"There's a pumpkin on a doorstep with my face on it. I'd like to know who did that.",
		"I carved a pumpkin. I measured the eyes first. They're both on the left.",
	],
	[
		"There are presents under the tree by the pier. Mine's the lumpy one.",
		"Fish near the pier tonight, when it's properly dark. The little blue ones come up. Wear a hat.",
		"I wrapped your present in sailcloth and lost it. Then I found it. It's under the tree by the pier.",
		"There's a star on the tree by the pier. It was straight at four o'clock.",
		"Cast near the pier after dark. The star minnows are this big. No, this big.",
	],
]

## Neighbours say one of these on festival days, whoever they are.
const NEIGHBOURS := [
	["I've got petals in my pockets and in my tea.", "My flower crown itches. Is that a nettle?", "Show a flower at the board if you've got one. I showed a dandelion."],
	["I've made a paper boat for tonight. It's my shopping list, so I've got no bread.", "The race buoys are out by the pier. Are you swimming? I'll hold your towel.", "It's nearly bedtime and I'm still hanging out washing."],
	["Who hung those lanterns up? I walked into one.", "I had soup by the fire. Then I had somebody else's.", "There's a pumpkin on my doorstep. I didn't put it there."],
	["There are presents under the tree by the pier. I shook one. It rattles.", "The bay's full of little blue fish tonight. They only come up in the dark.", "Wrap up if you're fishing tonight. I've got two coats on, and one's a blanket."],
]

## Now and then, about the weather of the season.
const SEASON := [
	["It's spring. I've sneezed all morning.", "The grass is growing again. I only cut it in autumn."],
	["It's too hot for boots. I can't take them off, there's a hole in my sock.", "The sea's warm. I was in it up to here."],
	["There are leaves in the gutter, in my bed and in the soup.", "The wind took a sheet off the line. It was the good one."],
	["My bucket's frozen. My spoon's in it.", "There's snow on the hill, and footprints. Was that you?"],
]


## Once a day on a festival, then a season line now and then. Empty for nothing.
static func islander(isle: int, seen: Dictionary) -> String:
	var fest := Seasons.festival_now()
	if fest >= 0 and seen.get("festival", 0) != Clock.day():
		seen["festival"] = Clock.day()
		return ISLANDERS[fest][posmod(isle, 5)]
	if seen.get("season", 0) != Clock.day() and posmod(Clock.day() + isle, 3) == 0:
		seen["season"] = Clock.day()
		var lines: Array = SEASON[Seasons.now()]
		return lines[posmod(Clock.day() + isle, lines.size())]
	return ""


static func neighbour(who: String, turn: int) -> String:
	var fest := Seasons.festival_now()
	if fest < 0:
		return ""
	var lines: Array = NEIGHBOURS[fest]
	return lines[posmod(hash(who) + turn, lines.size())]
