class_name AnimalHome
## The small records kept with each home, and the catalogue entries for them.

const FIELDS := ["animal_baskets"]
const HOMES := ["duck_house", "bee_hive", "otter_den", "bee_house"]
const HIVES := ["bee_hive", "bee_house"]
const LIGHTS := ["wax_lily", "wax_lantern"]
const BASKET := "animal_basket"
const FOOD := ["pea", "weed", "carrot", "fibre"]
const DUCKS := 6
const FLOWER_REACH := 14.0
const EGG_PRICE := 12
const REED := "duck_reeds"
const REEDS := {"name": "Egg tucked in the reeds", "tool": "", "hp": 1, "gives": {"egg": 1, "fibre": 1}, "again": 650.0, "reach": 3.0, "tall": 0.31, "range": 75.0}
const ITEMS := {
	"animal_basket": {"name": "Animal basket", "hold": true, "about": "Carry it to a matching animal home"},
	"smoke_pot": {"name": "Smoke pot", "hold": true, "about": "Hold it and click a hive to settle the bees"},
}
const PIECES := {
	"duck_house": {"name": "Duck house", "tab": "Garden", "slot": "free", "size": Vector3(2.08, 1.65, 2.54), "cost": {"plank": 8, "fibre": 4, "rope": 1}, "dry": true, "about": "Set eggs in the straw nest. Room for six ducks"},
	"otter_den": {"name": "Otter den", "tab": "Garden", "slot": "free", "size": Vector3(2.78, 1.35, 2.75), "cost": {"stone": 12, "plank": 4, "fibre": 4}, "dry": true, "about": "Leave a fish on two different days"},
	"bee_hive": {"name": "Bee hive", "tab": "Garden", "slot": "free", "size": Vector3(1.46, 1.93, 1.25), "cost": {"plank": 5, "fibre": 10, "rope": 2}, "dry": true, "about": "Grow several kinds of flowers nearby for darker honey"},
	"bee_house": BeeHouse.PIECE,
	"wax_lily": {"name": "Floating lily candle", "tab": "Home", "slot": "free", "size": Vector3(0.68, 0.33, 0.68), "cost": {"beeswax": 1, "fibre": 1, "wood": 1}, "small": true, "about": "Floats on the surface of the sea"},
	"wax_lantern": {"name": "Wax lantern", "tab": "Home", "slot": "free", "size": Vector3(0.60, 0.78, 0.60), "cost": {"beeswax": 2, "copper": 1, "glass": 1, "fibre": 1}, "small": true, "dry": true, "about": "Three beeswax lights in an amber lantern"},
}
const IDEAS := {
	"ducks": {"name": "Ducks", "price": 90, "branch": "Garden", "card": Vector2i(0, 2), "pieces": ["duck_house"]},
	"bees": {"name": "Bees", "price": 140, "branch": "Garden", "card": Vector2i(1, 2), "pieces": ["bee_hive", "wax_lily", "wax_lantern", "bee_house"], "recipes": ["smoke_pot", "bee_suit_folded"]},
	"otter": {"name": "Pond otter", "price": 210, "needs": "ducks", "branch": "Garden", "card": Vector2i(2, 2), "pieces": ["otter_den"]},
}
const RECIPES := [
	{"at": "workbench", "gives": "smoke_pot", "legacy": false, "cost": {"copper": 1, "fibre": 3, "wood": 1}},
	{"at": "campfire", "gives": "smoke_pot", "legacy": false, "cost": {"stone": 2, "fibre": 2}, "seconds": 8.0},
	{"at": "workbench", "gives": "candle", "legacy": false, "cost": {"beeswax": 1, "fibre": 1}},
]


static func day() -> float:
	return Clock.now / Clock.DAY


static func managed(kind: String) -> bool:
	return kind in HOMES or kind in LIGHTS


static func fresh(kind: String) -> Dictionary:
	match kind:
		"duck_house": return {"pets": [], "hatching": [], "eggs": 0, "dawn": floori(day())}
		"otter_den": return {"pets": [], "visits": 0, "last_fish": -2, "gift": "", "next_gift": 0.0}
		"bee_hive": return {"combs": [], "nectar": 0.0, "blend": 0.0, "last_nectar": day()}
		"bee_house": return {"combs": [], "tastes": [], "nectar": 0.0, "blend": 0.0, "last_nectar": day(), "boxes": 0, "paint": 0}
	return {"on": true}


static func pet(born: float, seed: int) -> Dictionary:
	return {"seed": seed, "name": "", "born": born, "fed": -2, "friend": ""}


static func duck_seed(p: Base.Piece) -> int:
	var used := 0
	for duck: Dictionary in p.data.pets:
		used |= 1 << posmod(int(duck.seed), DUCKS)
	for egg: Array in p.data.hatching:
		used |= 1 << posmod(int(egg[1]), DUCKS)
	var seed := randi_range(0, 0x7ffffff8)
	while used & (1 << posmod(seed, DUCKS)):
		seed += 1
	return seed


static func label(kind: String, animal: Dictionary) -> String:
	var given: String = animal.name
	if not given.is_empty():
		return given
	if kind == "otter_den":
		return "Otter"
	return "Duckling" if young(animal) else "Duck"


static func young(animal: Dictionary) -> bool:
	return day() < float(animal.born) + 2.0


static func fed(animal: Dictionary) -> bool:
	return int(animal.fed) >= floori(day()) - 1


static func roll(seed: int, n: int) -> float:
	return float(posmod(hash(Vector2i(seed, n)), 65521)) / 65521.0


static func can_fly(at: float) -> bool:
	return fposmod(at / Clock.DAY, 1.0) < Clock.NIGHT_AT and Weather.intensity(at) <= 0.12


static func honey(combs: Array) -> Dictionary:
	if combs.is_empty():
		return {}
	var richness := 0
	for grade: int in combs:
		richness += grade
	return {"honey": combs.size() + richness / 2, "beeswax": combs.size()}


static func produce(p: Base.Piece, packing := false) -> Dictionary:
	match p.kind:
		"duck_house":
			var eggs: int = p.data.eggs
			if packing:
				eggs += p.data.hatching.size()
			return {"egg": eggs} if eggs > 0 else {}
		"otter_den":
			var gift: String = p.data.gift
			return {gift: 1} if gift else {}
		"bee_hive", "bee_house": return Honey.from_combs(p.data.combs, p.data.get("tastes", []))
	return {}


static func basket_cards(from: Dictionary) -> int:
	var count := 0
	for cards: Dictionary in from.values():
		count += cards.size()
	return count


static func clean_baskets(source: Variant) -> Dictionary:
	var clean := {}
	if source is Dictionary:
		for world_id: Variant in source:
			if world_id is String and world_id.length() == 24 and world_id.is_valid_hex_number() and source[world_id] is Dictionary:
				var cards := {}
				for ticket: Variant in source[world_id]:
					if ticket is String and ticket.length() == 24 and ticket.is_valid_hex_number() and source[world_id][ticket] in HOMES:
						cards[ticket] = source[world_id][ticket]
				if not cards.is_empty():
					clean[world_id] = cards
	return clean


static func surface_reason(base: Base, at: Vector3, ignore := 0) -> String:
	if absf(at.y) > 0.04 or base._still_water(at) < -0.2 or base._surface_under(at) > -0.30:
		return "Set it on open water"
	if not is_nan(base.world.caves.air_line(at)) or base.kind_in(Base.key(Pieces.cell_of(at), 0)) != "":
		return "Set it on open water"
	for p: Base.Piece in base.pieces.values():
		if p.id != ignore and p.kind == "wax_lily" and p.pos.distance_squared_to(at) < 0.55 * 0.55:
			return "Another candle is there"
	return ""
