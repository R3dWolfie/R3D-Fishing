class_name CafeWords
## What people say in a restaurant. Short enough for one breath, about things, and never cross.

const SAT := ["I'm starving. I had one egg.", "Is this seat wet? No. Good.", "Where do I put my umbrella?", "A chair. I've been rowing.", "Can I keep my boots on?"]
const AGAIN := ["Same as last time. What was it?", "Me again. Is there any left?", "I was here on Tuesday. Or Monday."]
const SEATS := {
	"window": ["I can see my boat. It's the brown one.", "By the window. Can I open it?"],
	"fire": ["By the fire, please. My feet are wet.", "It's warm here. Where's the coat hook?"],
	"quiet": ["In the corner. Nobody bumps me here.", "It's quiet here. What's that noise?"],
	"company": ["Is anybody sitting here? I am now.", "Move up a bit. Thanks."],
}
const ORDERS := ["%s, please.", "Can I have %s?", "%s for me.", "I'd like %s. And a spoon."]
const CLOSED := ["Closed? I rowed for an hour.", "No food? I've got a sandwich at home.", "I'll come back when it's open."]
const ANOTHER_DAY := ["I can't wait. I left a pot on.", "It's late. I'll come another day."]
const VERDICTS := {
	1: ["It was warm.", "I ate it. I was hungry."],
	2: ["That was all right. Was it fish?", "It needed salt. I put salt on it."],
	3: ["That was good. It's on my sleeve.", "Good. More sauce next time, please."],
	4: ["That was very good. What's in it?", "I ate the green bit too."],
	5: ["Can I have the recipe? And the pan?", "I'm full and I want another one.", "I licked the plate. Nobody saw."],
}
const BEST := ["My favourite. How did you know?", "This is the one I came for."]
const WHILE_WAITING := ["Is that one mine? It looks like mine.", "I'm so hungry I've read the salt.", "Can I see the kitchen from here?"]
const WHILE_EATING := ["Mm. Hot. Mm.", "Can't talk. Mouth full."]
## Two people at one table, or at the next: one says the first line, the other answers.
const CHATTER := [
	["Did you row far?", "Since lunch. I'm having lunch again."],
	["Is the red boat yours?", "Mine's blue. That's rust."],
	["What did you have last time?", "Soup. Some went on the coat."],
	["I can never choose.", "Have mine. I'll have yours."],
	["Do you come here often?", "Tuesdays. And when I'm out of bread."],
	["What's that pan doing?", "Frying. I hope that's mine."],
	["Can you see the cook?", "Only the hat."],
	["The tide's turning.", "I tied my boat up. I think."],
	["Is there salt?", "I'm not finished with it."],
	["I counted six herons.", "Five. One's a post."],
	["I like the lanterns.", "I had one. It fell in."],
	["Do you know the cook?", "We've met. I was in the way."],
	["My paws are cold.", "Put them on the teapot."],
	["What's good here?", "The big one. I forgot its name."],
]
const ON_THE_WAY := ["I could smell it from the boat.", "Is this the place with the soup?", "I saw the sign. Are you open?"]
const TASTE := {"fish": "fish", "shell": "shellfish", "soup": "soup", "sweet": "sweet things", "baked": "baking",
	"garden": "greens", "glow": "glowy food", "fried": "crisp edges", "cold": "cold plates"}
const TABLE := {"window": "I like to sit by a window.", "fire": "I like a table by the fire.", "quiet": "I like a quiet corner.", "company": "I like a full table."}
const GIFTS := ["sea_salt", "honey", "lemon", "egg", "daisy", "sunflower", "bluebell", "rope", "glowcap", "beeswax", "candle", "potato", "cherry", "apple"]


static func pick(lines: Array, n: int) -> String:
	return lines[posmod(n * 7 + 3, lines.size())]


static func order(dish: String, n: int) -> String:
	var line := pick(ORDERS, n)
	if dish.length() > 22:
		line = "%s, please."                      # a long name of your own takes the whole breath
	var words := dish if line.begins_with("%s") else dish[0].to_lower() + dish.substr(1)
	return line % words


static func verdict(who: String, dish: String, hearts: int, n: int) -> String:
	if OwnDish.is_key(dish):
		return OwnDish.remark(dish, n)
	if dish == CafePeople.taste(who).best and hearts >= 4:
		return pick(BEST, n)
	return pick(VERDICTS[clampi(hearts, 1, 5)], n)


## What they say when somebody stops by the table. Mostly it tells you what they like.
static func chat(who: String, v: Dictionary, rec: Dictionary) -> String:
	var n := int(v.id) + int(Clock.now / 5.0)
	match String(v.phase):
		"walking", "reading", "seating":
			return pick(ON_THE_WAY, n)
		"eating":
			return pick(WHILE_EATING, n)
		"riding":
			return pick(CafeSeafolk.RIDING, n) if v.has("on") else "I can't find a way out. I'll wait here."
		"enjoying", "going":
			return "Thank you for having me."
	if n % 4 == 0:
		return pick(WHILE_WAITING, n)
	var lines := tastes(who)
	var best: String = CafePeople.taste(who).best
	if n % 4 == 1 and not rec.menu.any(func(line: Dictionary) -> bool: return line.dish == best):
		return lines[2]
	return lines[n / 4 % 2]


## What they like, in three short lines: the food, the table, and the dish they like best.
static func tastes(who: String) -> Array:
	var row := CafePeople.taste(who)
	return ["I like %s and %s." % [TASTE[row.tags[0]], TASTE[row.tags[1]]], TABLE[row.table], "I like %s best." % CafeMenu.title(row.best).to_lower()]


static func gift(who: String, rng: RandomNumberGenerator) -> String:
	if NeighbourPeople.PEOPLE.has(who) and rng.randf() < 0.5:
		var own: String = NeighbourPeople.PEOPLE[who].parcel
		if Items.LIST.has(own):
			return own
	var able := GIFTS.filter(func(id: String) -> bool: return Items.LIST.has(id))
	return able[rng.randi() % able.size()]


# ------------------------------------------------------------------ people who work with you

const JOB_NAMES := {"serve": "Serves", "cook": "Cooks", "clear": "Clears tables", "greet": "Greets guests", "fish": "Fishes", Barista.JOB: "Makes coffee"}
const YES := {
	"serve": "A tray. I'll carry the plates.",
	"cook": "A pan. Do I get to keep it?",
	"clear": "I'll do the plates. Where's the cloth?",
	"greet": "A bell. How loud do you want it?",
	"fish": StockData.YES,
	Barista.JOB: Barista.YES,
}
const TALENT := {
	"serve": "I did this on a ferry. In the rain.",
	"cook": "Good. I've got my own apron.",
	"clear": "I like washing up. I really do.",
	"greet": "I know everybody here already.",
	"fish": StockData.TALENT,
	Barista.JOB: Barista.TALENT,
}
const DONE := ["That's me done. My feet hurt.", "Same again tomorrow?", "I'm off. Somebody left a hat."]
const UNPAID := "The till was a bit short. Your helpers don't mind waiting"
const THANKS := ["Is that for me? Thanks.", "Thank you. I need new boots.", "Oh, good. I'll buy a hat."]
const LET_GO := "All right. Here's your %s."
const NO_WOOD := "The stove's out. I need wood."
const NO_FOOD := "We're out of %s."
const HELLO := ["Hello. Sit where you like.", "Come in. Mind the step.", "Hello. The coats go there."]
