class_name SeasonWords
## What the islanders and neighbours say on festival days, and a little about the season.

## One line for each islander (Purl, Marm, Wicket, Moth, Tuck) at each festival.
const ISLANDERS := [
	[
		"I wove daisies into the mill sails. It turns a little slower and smells a lot better.",
		"The spring water tastes of blossom today. I'm not complaining, I'm only noticing.",
		"Petals keep landing in my nets. I'm leaving them in. The fish seem pleased.",
		"Moth lent me a flower crown. I've stopped checking whether it suits me.",
		"I've entered a sunflower in the show. Mostly so it has something to look forward to.",
	],
	[
		"Light a paper boat at the end of the pier when the sun goes down. Mine always turns back to wave.",
		"Long light means supper outside. The kettle has been told and is taking it well.",
		"There's a swim race by the pier today. I'll be watching from the dry side.",
		"The evening stays golden for ages today. I keep finding reasons to stand in it.",
		"I swam the buoy line this morning. Then I had a little sit down for most of the afternoon.",
	],
	[
		"Somebody hung lanterns in the trees by the pier. The gulls are being very respectful about it.",
		"There's soup by the pier fire tonight. Take a bowl. Take your time with it.",
		"The pumpkins are carved with friendly faces. I asked for that specially.",
		"Lantern night is my favourite. Everything looks like it's thinking warm thoughts.",
		"I carved a pumpkin that looks a bit like me. The likeness is mostly in the smile.",
	],
	[
		"Look under the tree by the pier. We all put something there for you.",
		"Star fishing tonight. The little blue ones only come up when it's properly dark.",
		"I wrapped your gift in sailcloth. It was the only paper that would stay put.",
		"The tree by the pier has a star on it. I'm told it's the closest one we've got.",
		"Cast near the pier after dark tonight. The star minnows like a quiet line.",
	],
]

## Neighbours say one of these on festival days, whoever they are.
const NEIGHBOURS := [
	["Blossom everywhere today. I keep finding petals in my pockets.", "This crown was a gift. I'm wearing it carefully.", "Show a flower at the board if you have one. I'm told every kind counts."],
	["I'm saving my lantern for when the sun touches the water.", "The race buoys are out by the pier. I'll cheer from right here.", "Long light. I could stay up for most of it."],
	["The lanterns in the trees make the whole bay feel like a kitchen.", "I had my soup by the fire. It warmed me all the way to the ears.", "Pumpkins on every doorstep. I said hello to most of them."],
	["There's a tree by the pier with presents under it. I peeked, a very little.", "Tonight the bay is full of tiny stars with fins.", "Wrap up warm if you go fishing tonight. The water's thinking about ice."],
]

## Now and then, about the weather of the season.
const SEASON := [
	["Everything is trying to be green at once.", "Spring mornings smell of wet grass and somebody's toast."],
	["Long days. I don't know what to do with all this afternoon.", "The sea is warm enough to forgive you for jumping in."],
	["The leaves are turning. They do it so politely.", "Autumn wind has opinions. It shares them with the washing."],
	["My breath makes little clouds in the morning. I pretend they're thoughts.", "Snow on the hill today. It'll be gone by tea, I expect."],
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
