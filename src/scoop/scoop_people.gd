class_name ScoopPeople
## Who comes out of the sea in a swim ring, and every line they say. They are always the same
## people with the same ring, so you get to know them by it. Lines are about a thing, somebody
## wants something, and nobody is cross.

## ring: which one of ScoopLooks.RINGS they float in. likes: what they'd rather have, if it's there.
const SWIMMERS := {
	"dot": {"name": "Dot", "animal": "otter", "fur": 21, "mark": 23, "voice": 3, "body": "ball", "ring": 0, "likes": "lemon", "wear": {"face": ["goggles", 32], "bottom": ["swim_trunks", 10]}},
	"hob": {"name": "Hob", "animal": "rhino", "fur": 25, "mark": 7, "voice": -3, "body": "ball", "ring": 1, "likes": "cherry", "wear": {"bottom": ["swim_trunks", 1]}},
	"lotte": {"name": "Lotte", "animal": "rabbit", "fur": 28, "mark": 23, "voice": 2, "body": "rounder", "ring": 2, "likes": "coconut", "wear": {"face": ["heart_glasses", 27], "bottom": ["swim_trunks", 32]}},
	"otis": {"name": "Otis", "animal": "dog", "fur": 22, "mark": 7, "voice": -1, "body": "rounder", "ring": 3, "likes": "honey", "wear": {"neck": ["bandana", 2], "bottom": ["swim_trunks", 13]}},
	"suki": {"name": "Suki", "animal": "cat", "fur": 34, "mark": 23, "voice": 1, "body": "rounder", "ring": 4, "likes": "kettle_mint", "wear": {"hat": ["big_bow", 1], "bottom": ["swim_trunks", 7]}},
	"bram": {"name": "Bram", "animal": "lion", "fur": 38, "mark": 23, "voice": -2, "body": "ball", "ring": 5, "likes": "chocolate", "wear": {"face": ["sunglasses", 6], "bottom": ["swim_trunks", 11]}},
	"wilma": {"name": "Wilma", "animal": "sheep", "fur": 7, "mark": 18, "voice": 1, "body": "ball", "ring": 1, "likes": "apple", "wear": {"hat": ["flower_crown", 9], "bottom": ["swim_trunks", 4]}},
	"ned": {"name": "Ned", "animal": "wolf", "fur": 33, "mark": 7, "voice": -1, "body": "chubby", "ring": 0, "likes": "tomato", "wear": {"face": ["goggles", 1], "bottom": ["swim_trunks", 2]}},
	"pom": {"name": "Pom", "animal": "fox", "fur": 20, "mark": 23, "voice": 3, "body": "rounder", "ring": 2, "likes": "carrot", "wear": {"neck": ["shell_necklace", 5], "bottom": ["swim_trunks", 14]}},
	"gil": {"name": "Gil", "animal": "dragon", "fur": 15, "mark": 23, "voice": 0, "body": "rounder", "ring": 4, "likes": "sea_grapes", "wear": {"bottom": ["swim_trunks", 17]}},
	"mabel": {"name": "Mabel", "animal": "cheetah", "fur": 35, "mark": 12, "voice": 2, "body": "chubby", "ring": 5, "likes": "cherry", "wear": {"face": ["star_glasses", 10], "bottom": ["swim_trunks", 9]}},
	"bix": {"name": "Bix", "animal": "coyote", "fur": 5, "mark": 23, "voice": 0, "body": "ball", "ring": 3, "likes": "lemon", "wear": {"hat": ["frog_hat", 3], "bottom": ["swim_trunks", 29]}},
	"tess": {"name": "Tess", "animal": "human", "fur": 18, "mark": 18, "voice": 1, "body": "rounder", "ring": 0, "likes": "honey", "wear": {"face": ["goggles", 9], "top": ["sailor_top", 13], "bottom": ["swim_trunks", 13]}},
	"fay": {"name": "Fay", "animal": "otter", "fur": 33, "mark": 7, "voice": 2, "body": "rounder", "ring": 2, "likes": "chocolate", "wear": {"neck": ["heart_choker", 1], "bottom": ["swim_trunks", 27]}},
	"maud": {"name": "Maud", "animal": "rhino", "fur": 7, "mark": 23, "voice": -1, "body": "rounder", "ring": 1, "likes": "coconut", "wear": {"hat": ["flower_crown", 2], "bottom": ["swim_trunks", 5]}},
	"nils": {"name": "Nils", "animal": "rabbit", "fur": 33, "mark": 7, "voice": 0, "body": "ball", "ring": 4, "likes": "carrot", "wear": {"neck": ["bandana", 9], "bottom": ["swim_trunks", 11]}},
	"pia": {"name": "Pia", "animal": "cheetah", "fur": 20, "mark": 12, "voice": 3, "body": "chubby", "ring": 3, "likes": "sea_grapes", "wear": {"face": ["star_glasses", 1], "bottom": ["swim_trunks", 3]}},
	"rolf": {"name": "Rolf", "animal": "sheep", "fur": 28, "mark": 18, "voice": -3, "body": "ball", "ring": 0, "likes": "apple", "wear": {"face": ["sunglasses", 32], "bottom": ["swim_trunks", 14]}},
	"una": {"name": "Una", "animal": "wolf", "fur": 21, "mark": 23, "voice": 2, "body": "rounder", "ring": 5, "likes": "kettle_mint", "wear": {"neck": ["shell_necklace", 7], "bottom": ["swim_trunks", 9]}},
	"zeb": {"name": "Zeb", "animal": "lion", "fur": 5, "mark": 7, "voice": -2, "body": "chubby", "ring": 2, "likes": "tomato", "wear": {"face": ["goggles", 13], "bottom": ["swim_trunks", 1]}},
	"hetty": {"name": "Hetty", "animal": "dragon", "fur": 25, "mark": 23, "voice": 1, "body": "ball", "ring": 1, "likes": "cherry", "wear": {"hat": ["big_bow", 13], "bottom": ["swim_trunks", 32]}},
	"tibo": {"name": "Tibo", "animal": "coyote", "fur": 38, "mark": 23, "voice": -1, "body": "rounder", "ring": 4, "likes": "lemon", "wear": {"face": ["heart_glasses", 5], "bottom": ["swim_trunks", 17]}},
}

const ORDER := ["%s, please.", "Can I have %s?", "%s for me.", "I'd like %s."]
const WAIT := ["Is it my turn? I can't see.", "I've got water in my ear. What?", "I've got sand in my ring.", "There's a crab in my ring. It's fine.", "Do you take wet money?", "Is that the cherry one? It's very red."]
const COLD := ["Cold. Ow. That's my tooth.", "Some of it's on my nose.", "It's running down my arm. I don't mind.", "I'll eat it before the gull sees.", "Cold paws, cold tummy. Good.", "I'm holding it over the ring, just in case."]
const JUICE := ["I drank it too fast. I need to sit.", "Is there a straw? I'll use a reed.", "That's better than sea. I had a lot of sea.", "Can I keep the glass? No? Fine."]
const WARM := ["That's warm all the way down.", "I can feel my toes again. Eight of them.", "My ice is melting. It was on my ear."]
const WINTER := ["%s, please. Hot.", "%s. My ring's frozen."]
const LIKED := ["That's my kind. Two licks and it's gone.", "This one. I came back for this one."]
const LATER := ["My paws are wrinkly. One more swim.", "I'll swim round the buoy and come back.", "My sister's calling. Later, then."]
const NOTHING := ["All gone? I'll swim another round.", "No more? I'll come back after my swim."]
const GONE := ["Where's the counter? It was here.", "It's gone. I'll have a swim, then."]
const NOT_THAT := ["That's nice, but I'd like %s.", "Not that one. %s, please."]
## When somebody hands one to a neighbour or an islander, just like that.
const GIVEN := ["For me? It's dripping already.", "Thanks. I'll hold it out of the wind.", "I'll have it now. It won't keep.", "Cold. Is there a napkin?", "Oh, good. I had soup, and that was hot."]
const TOLD := ["I had one. My tongue's still cold.", "One a day, or my tooth hurts."]


static func name_of(who: String) -> String:
	return SWIMMERS[who].name if SWIMMERS.has(who) else "Somebody"


static func look(who: String) -> Dictionary:
	var row: Dictionary = SWIMMERS.get(who, SWIMMERS.dot)
	var out := Wardrobe.of_animal(row.animal)
	for key: String in ["fur", "mark", "voice", "body"]:
		out[key] = row[key]
	out.wear = row.wear.duplicate(true)
	return Wardrobe.tidy(out)


static func pick(lines: Array, n: int) -> String:
	return lines[posmod(n * 7 + 3, lines.size())]


## "A cherry juice, please."
static func order(item: String, n: int) -> String:
	var line := pick(WINTER if ScoopData.kind_of(item) == "warm" else ORDER, n)
	var words := ScoopData.one(item)
	if words.length() > 20:
		line = "%s, please."                     # a long name takes the whole breath
	return line % (words[0].to_upper() + words.substr(1) if line.begins_with("%s") else words)


static func not_that(item: String, n: int) -> String:
	var line := pick(NOT_THAT, n)
	var words := ScoopData.one(item)
	if words.length() > 20:
		line = "I'd like %s."
	return line % (words[0].to_upper() + words.substr(1) if line.contains(". %s") else words)


static func thanks(who: String, item: String, n: int) -> String:
	if str(SWIMMERS.get(who, {}).get("likes", "")) in ScoopData.parts(item) and n % 2 == 0:
		return pick(LIKED, n)
	match ScoopData.kind_of(item):
		"juice": return pick(JUICE, n)
		"warm": return pick(WARM, n)
	return pick(COLD, n)


## Everything anybody may say here, for the test that reads it all out.
static func all_lines() -> Array:
	var out: Array = WAIT + COLD + JUICE + WARM + LIKED + LATER + NOTHING + GONE + GIVEN + TOLD
	for n in 4:
		out.append(order("cone_chocolate.kettle_mint", n))
		out.append(order("warm_sea_grapes", n))
		out.append(not_that("cone_chocolate.kettle_mint", n))
	return out
