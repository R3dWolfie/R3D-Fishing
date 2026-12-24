class_name CrumpetData
extends RefCounted
## Crumpet in words and numbers: what it likes to eat, its apples, the fish in its shade, and
## what each player keeps about it.

const FIELDS := ["crumpet"]            # {"met": been aboard, "fed": vegetables given}
const KNOWS := 3                       # so many vegetables and it knows everybody here
const LIFTS := 8                       # and so many until somebody may sit on its head
const APPLE := "honey_apple"
const NAMES := ["Scone", "Muffin", "Bun"]     # the small turtles on its back

## From gardens on land and under the sea.
const VEGETABLES := ["carrot", "pea", "potato", "tomato", "pumpkin", "sweetcorn", "radish", "kale", "sea_grapes", "noodle_kelp", "kelp", "glowcap"]
## The colour of the crumbs.
const CRUMBS := {"carrot": Color("ef8a3c"), "pea": Color("7fbf4f"), "potato": Color("d9b777"), "tomato": Color("e2503f"), "pumpkin": Color("ef8f35"),
	"sweetcorn": Color("f4cb4b"), "radish": Color("e0567a"), "kale": Color("5f9a4a"), "sea_grapes": Color("6cc08a"), "noodle_kelp": Color("8a9a3e"), "kelp": Color("6f8a3a"), "glowcap": Color("7fd6e8")}

const ITEMS := {
	"honey_apple": {"name": "Honey apple", "food": 18, "drink": 12, "about": "Sweet as honey. They only grow on Crumpet's back"},
}

const FISH := [
	{
		"id": "dozeling", "name": "Dozeling", "depth": Vector2(3, 10), "count": 0, "shade": true, "lives": 5, "body": -1,
		"school": false, "glow": false, "stamina": 0.92, "habits": ["rest", "rest", "sulk", "circle", "jump"],
		"weight": Vector2(1.0, 4.2), "value": Vector2(48, 88), "speed": 1.4, "strength": 0.7,
		"length": 0.95, "top": Color("8fa6d6"), "belly": Color("f6ecd6"), "fin": Color("b9a4e0"), "sway": 0.05,
	},
	{
		"id": "parasole", "name": "Parasole", "depth": Vector2(5, 16), "count": 0, "shade": true, "lives": 4, "body": -1,
		"school": false, "glow": false, "act": "scare", "stamina": 1.06, "habits": ["circle", "left", "right", "shake", "run", "jump"],
		"weight": Vector2(2.0, 8.0), "value": Vector2(80, 140), "speed": 2.0, "strength": 1.05, "shine": Color("ffd9a0"),
		"length": 1.2, "top": Color("e98b6d"), "belly": Color("fff0cf"), "fin": Color("5fae9b"), "sway": 0.05,
	},
]


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)


## After all the others, so older numbers stay.
static func install_fish() -> void:
	if not FishDB.ids().has(FISH[0].id):
		for f: Dictionary in FISH:
			FishDB.LIST.append(f.duplicate(true))
			Cookbook._register_cut(Items.LIST, "catch:" + str(f.id), f.name)       # the kitchen takes them too


static func likes(item: String) -> bool:
	return item in VEGETABLES


static func fresh() -> Dictionary:
	return {"met": false, "fed": 0}


static func tidy(value: Variant) -> Dictionary:
	var out := fresh()
	if value is Dictionary:
		out.met = value.get("met") is bool and value.met
		out.fed = clampi(int(value.fed), 0, 1000000) if value.get("fed") is int or value.get("fed") is float and is_finite(value.fed) else 0
	return out


## What to say about how well it knows this world, after `fed` vegetables.
static func thanks(fed: int) -> String:
	if fed == KNOWS:
		return "Crumpet knows you all now. The map shows where it goes"
	if fed == LIFTS:
		return "Crumpet puts its head down for you. Climb on and steer"
	if fed < KNOWS:
		return "Crumpet likes that. %d of %d until it knows you" % [fed, KNOWS]
	if fed < LIFTS:
		return "Crumpet likes that. %d of %d until you may sit on its head" % [fed, LIFTS]
	return "Crumpet likes that"
