class_name CafeSeafolk
## Who rows over when the restaurant is at sea. Every place has its own: neighbours in the bay,
## travellers out in the open, and off an island the one who lives there. And everywhere there's
## somebody who is only ever met there. They turn up once, like a wish, and now and then again.

const BAY := "bay"
const SEA := "sea"
const NEAR_ISLE := 92.0            # metres from the middle of an island
const NEAR_HOME := 105.0

## Where they belong is an islander's id, "bay" or "sea". The rest is as for travellers.
const PEOPLE := {
	"bubba": {"at": BAY, "name": "Bubba", "animal": "otter", "fur": 24, "mark": 7, "voice": -3, "body": "ball", "pattern": "belly", "wear": {"hat": ["frog_hat", 3], "neck": ["bow_tie", 1]},
		"tags": ["shell", "soup"], "best": "crab_coconut", "table": "company", "about": "Lives on a buoy in the bay"},
	"skerry": {"at": SEA, "name": "Skerry", "animal": "sheep", "fur": 25, "mark": 24, "voice": 2, "body": "ball", "pattern": "stars", "wear": {"hat": ["manta_hood", 25], "back": ["fish_bag", 32]},
		"tags": ["fish", "cold"], "best": "ice_plate", "table": "window", "about": "Fishes out on the open sea"},
	"tufty": {"at": "purl", "name": "Tufty", "animal": "rabbit", "fur": 5, "mark": 35, "voice": 3, "body": "rounder", "pattern": "cheeks", "wear": {"hat": ["big_bow", 38], "top": ["short_sweater", 10]},
		"tags": ["garden", "sweet"], "best": "honey_carrots", "table": "company", "about": "Buys jumpers from Purl"},
	"finch": {"at": "marm", "name": "Finch", "animal": "dog", "fur": 21, "mark": 5, "voice": -1, "body": "ball", "pattern": "blaze", "wear": {"hat": ["beret", 14], "neck": ["scarf", 1]},
		"tags": ["baked", "soup"], "best": "bake:fish_pie", "table": "fire", "about": "Marm's brother"},
	"glim": {"at": "wicket", "name": "Glim", "animal": "dragon", "fur": 32, "mark": 23, "voice": 1, "body": "ball", "pattern": "spots", "wear": {"face": ["goggles", 10], "neck": ["shell_necklace", 24]},
		"tags": ["glow", "fried"], "best": "glow_tide", "table": "quiet", "about": "Lives in the lagoon. Glows in the dark"},
	"mossel": {"at": "moth", "name": "Mossel", "animal": "cat", "fur": 37, "mark": 16, "voice": -2, "body": "rounder", "pattern": "tabby", "wear": {"hat": ["beanie", 26], "back": ["cape", 4]},
		"tags": ["glow", "baked"], "best": "baked_apples", "table": "quiet", "about": "Sleeps by day and goes out at night"},
	"pudge": {"at": "tuck", "name": "Pudge", "animal": "rhino", "fur": 3, "mark": 29, "voice": -3, "body": "ball", "pattern": "belly", "wear": {"hat": ["straw_hat", 21], "top": ["overalls", 12]},
		"tags": ["baked", "garden"], "best": "bake:apple_pie", "table": "company", "about": "Holds the ladder for Tuck"},
}

const SAILING := ["Are we sailing?", "Where are we going?", "I'll hold on to my plate.", "The deck is moving a bit."]
const ARRIVED := ["That was a nice ride. I'll row home now.", "I can row home from here. Thank you.", "Thank you for dinner and the ride."]
const RIDING := ["I'm looking at the water.", "I like it on your boat.", "I can see far from up here."]
const HELLO := {
	"bubba": "I saw your lamps. What do you have to eat?", "skerry": "I was out fishing. It smells good here.", "tufty": "Purl told me you cook out here.",
	"finch": "Marm told me about this place.", "glim": "I could smell the food from the lagoon.", "mossel": "I just woke up. I'm hungry.", "pudge": "I live next door to Tuck."}


static func has(who: String) -> bool:
	return PEOPLE.has(who)


## Where a ship lies: "bay", "sea", or an islander's id when it's off their island.
static func region(world: World, at: Vector3) -> String:
	var best := NEAR_ISLE
	var out := ""
	for site: IsleSite in world.isles.sites.values():
		var far := site.center.distance_to(Vector2(at.x, at.z))
		if far < best:
			best = far
			out = IsleStories.PEOPLE[site.index].id
	if out.is_empty():
		return BAY if Vector2(at.x, at.z + 20.0).length() < NEAR_HOME else SEA
	return out


static func isle_of(where: String) -> Dictionary:
	for row: Dictionary in IsleStories.PEOPLE:
		if row.id == where:
			return row
	return {}


## What a place is called in the middle of a sentence: "off Kettle Bank".
static func place_words(where: String) -> String:
	if where == BAY:
		return "in the bay"
	return "off %s" % isle_of(where).isle if where != SEA else "out here at sea"


## Somebody who's only met here.
static func native(where: String) -> String:
	for who: String in PEOPLE:
		if PEOPLE[who].at == where:
			return who
	return ""


## How likely this person is to row over here. Nobody rows from the other end of the map.
static func fondness(who: String, where: String, shells: int) -> float:
	if PEOPLE.has(who):
		return 0.0                                   # those come by themselves, see CafeAfloat
	if CafePeople.ISLANDERS.has(who):
		return 5.0 if who == where else (0.4 if where == SEA and shells >= 4 else 0.0)
	if CafePeople.TRAVELLERS.has(who):
		return {BAY: 0.35, SEA: 1.6}.get(where, 0.7)
	return {BAY: 1.8, SEA: 0.12}.get(where, 0.25)


## How many come in one boat: alone, or with friends out where the boats are bigger.
static func crew_size(where: String, shells: int, roll: float) -> int:
	if where == SEA:
		return 1 if roll < 0.45 else (2 if roll < 0.80 or shells < 2 else 3)
	if where == BAY:
		return 1 if roll < 0.80 else 2
	return 1 if roll < 0.60 else 2
