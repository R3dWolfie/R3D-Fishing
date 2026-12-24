class_name CafeWords
## What people say in a restaurant. Short enough for one breath, warm, and never cross.

const SAT := ["This'll do nicely.", "Smells like the right place.", "No hurry on my account.", "Good chair. It's got opinions.", "Been hungry since breakfast."]
const AGAIN := ["My usual table.", "The boat knows the way by now.", "Back again. No regrets."]
const SEATS := {
	"window": ["By the window. View first.", "I can see my boat from here."],
	"fire": ["Next to the warm. Lovely.", "A table by the fire. Oh yes."],
	"quiet": ["A quiet corner. Just right.", "Calm here. I'll whisper."],
	"company": ["Room for elbows. Good.", "I like a table with company."],
}
const ORDERS := ["%s, please.", "I'd love %s.", "%s for me.", "One %s. Take your time."]
const CLOSED := ["Another time, then.", "I liked the walk, at least.", "I'll come back when it's open."]
const ANOTHER_DAY := ["Busy day. I'll try again soon.", "No harm done. Another day."]
const VERDICTS := {
	1: ["It was warm. So was I.", "I ate it all. That's praise."],
	2: ["Honest food. I like honest.", "That hit the right spot."],
	3: ["That was good. I'd row for it.", "I scraped the plate. Quietly."],
	4: ["Oh, that's lovely.", "My tail did that by itself.", "I'm telling people about that."],
	5: ["Best thing on the water.", "I need a moment. A happy one.", "I'd like to live in that sauce."],
}
const BEST := ["My favourite. You knew.", "That's the one I dream about."]
const WHILE_WAITING := ["No rush. Nice light in here.", "Something's sizzling. Mine?", "Is that the cook, singing?"]
const WHILE_EATING := ["Mm. Mhm. Mm.", "Can't talk. Busy being happy."]
## Two people at one table, or at the next: one says the first line, the other answers.
const CHATTER := [
	["Did you row far?", "Two songs and a bit."],
	["Is the little red boat yours?", "I'm more hers."],
	["What did you have last time?", "Seconds."],
	["I can never choose.", "Close your eyes and point."],
	["Do you come here often?", "I'd have to leave for that."],
	["Listen to that pan.", "My stomach answers it."],
	["The pearls work here, I hear.", "Everybody works here."],
	["The tide's turning.", "It can wait for me."],
	["Is there salt?", "You rowed over it."],
	["I counted six herons.", "Seven. One was being a post."],
	["I like the lanterns.", "I'd like to be one."],
	["Do you know the cook?", "Only by the food."],
	["My paws are cold.", "Hold a soup."],
	["What's the special?", "Whatever you smile at first."],
]
const ON_THE_WAY := ["I followed the smell.", "It looks like the place.", "I saw the sign from out there."]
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


## What they like, in three short lines: the food, the table, and the dish they dream of.
static func tastes(who: String) -> Array:
	var row := CafePeople.taste(who)
	return ["I like %s and %s." % [TASTE[row.tags[0]], TASTE[row.tags[1]]], TABLE[row.table], "I dream of %s." % CafeMenu.title(row.best).to_lower()]


static func gift(who: String, rng: RandomNumberGenerator) -> String:
	if NeighbourPeople.PEOPLE.has(who) and rng.randf() < 0.5:
		var own: String = NeighbourPeople.PEOPLE[who].parcel
		if Items.LIST.has(own):
			return own
	var able := GIFTS.filter(func(id: String) -> bool: return Items.LIST.has(id))
	return able[rng.randi() % able.size()]


# ------------------------------------------------------------------ people who work with you

const JOB_NAMES := {"serve": "Serves", "cook": "Cooks", "clear": "Clears tables", "greet": "Greets guests", "fish": "Fishes"}
const YES := {
	"serve": "A tray. I'll carry the plates.",
	"cook": "A pan of my own. All right.",
	"clear": "I'll keep the tables shiny.",
	"greet": "A bell. I'll be loud and kind.",
	"fish": StockData.YES,
}
const TALENT := {
	"serve": "I never spill. You'll see.",
	"cook": "Cooking. Now you're talking.",
	"clear": "I do love a clean table.",
	"greet": "Hello is my best word.",
	"fish": StockData.TALENT,
}
const DONE := ["Good day's work. Sleep well.", "Same again tomorrow.", "Good crowd. My ears are tired."]
const UNPAID := "The till was a bit short. Your helpers don't mind waiting"
const THANKS := ["That's kind of you.", "It's nicer with you here.", "Oh. Well. I'll polish something."]
const LET_GO := "It was good. Here, your %s."
const NO_WOOD := "The stove wants wood."
const NO_FOOD := "We're out of %s."
const HELLO := ["Welcome. Sit where you like.", "Come in, come in.", "There you are. It's warm in."]
