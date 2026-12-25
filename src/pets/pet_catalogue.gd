class_name PetCatalogue

const FIELDS := ["pet_care", "pet_payment"]
const TREAT := "treat"
const HATS := [
	"pet_party", "pet_top", "pet_crown", "pet_propeller", "pet_frog", "pet_pirate",
	"pet_teapot", "pet_flowers", "pet_chef", "pet_wizard", "pet_starfish", "pet_bow",
	"pet_snorkel", "pet_sleep",
]
const NAMES := [
	"Party hat", "Top hat", "Tiny crown", "Propeller cap", "Frog hood", "Pirate hat",
	"Teapot", "Flower crown", "Chef's hat", "Wizard hat", "Starfish hat", "Bow",
	"Snorkel", "Sleeping cap",
]
const MATERIALS := [
	"daisy", "rope", "copper", "scrap", "pea", "rope", "stone", "daisy", "fibre",
	"lavender", "charm_shell", "poppy", "glass", "bluebell",
]


static func register(items: Dictionary) -> void:
	items["kelp"] = {"name": "Kelp", "hold": true, "about": "Burns in a stove. Cook it with fish to make a pet treat"}
	items[TREAT] = {"name": "Pet treat", "hold": true, "about": "Take it in hand to feed a pet"}
	for i in HATS.size():
		items[HATS[i]] = {"name": "Pet's %s" % NAMES[i].to_lower(), "hold": true, "about": "Take it in hand to put it on your pet"}


static func recipes() -> Array:
	var out := [
		{"at": "campfire", "gives": TREAT, "cost": {"fish:any": 1, "pea": 1}, "count": 2, "seconds": 6.0, "legacy": false},
		{"at": "campfire", "gives": TREAT, "cost": {"fish:any": 1, "kelp": 1}, "queue_id": "campfire:treat:kelp", "count": 2, "seconds": 6.0, "legacy": false},
	]
	for i in HATS.size():
		var cost := {"fibre": 2}
		var extra: String = MATERIALS[i]
		cost[extra] = int(cost.get(extra, 0)) + 1
		out.append({"at": "sewing", "gives": HATS[i], "cost": cost, "seconds": 8.0, "legacy": false})
	return out


static func clean_care(value: Variant) -> Dictionary:
	var data: Dictionary = value if value is Dictionary else {}
	var hat: Variant = data.get("hat")
	var points: Variant = data.get("bond")
	var revision: Variant = data.get("wear_rev")
	return {
		"hat": hat if hat is String and hat in HATS else "",
		"bond": clampi(int(points), 0, 100) if (points is int or points is float) and is_finite(points) else 0,
		"wear_rev": int(clampf(float(revision), 0, 2_000_000_000)) if (revision is int or revision is float) and is_finite(revision) else 0,
	}

static func small_fish(species: int, weight: float) -> bool:
	if species < 0 or species >= FishDB.LIST.size() or not is_finite(weight):
		return false
	var fish := FishDB.get_species(species)
	return weight >= float(fish.weight.x) - 0.00001 and weight <= minf(1.05, fish.weight.y) \
		and float(fish.length) * FishDB.scale_of(species, weight) < 1.04


static func parcel(usual: String, friend: int, previous: int) -> String:
	var day := Clock.day()
	if previous > 0 and (day + friend) % 5 == 0:
		return HATS[posmod(day + friend, HATS.size())]
	return usual
