class_name OwnRaw
extends RefCounted
## Everything goods ask about plants that people invented (src/own_plants), in this one place. The class is
## looked up by its name, so jars and orders work the same in a copy of the game that hasn't got it.

static var _plants: Variant = null
static var _looked := false


static func _class() -> Variant:
	if not _looked:
		_looked = true
		for row: Dictionary in ProjectSettings.get_global_class_list():
			if row["class"] == &"OwnPlants":
				_plants = load(row.path)
	return _plants


## The fruit of somebody's own plant?
static func fruit(id: String) -> bool:
	return _class() != null and bool(_plants.call("is_own", id))


## Its seeds?
static func seeds(id: String) -> bool:
	return _class() != null and not fruit(id) and bool(_plants.call("is_item", id))


static func learn(id: String) -> bool:
	return _class() != null and bool(_plants.call("learn", id))


static func title(id: String) -> String:
	return str(_plants.call("title", _plants.call("plant_of", id)))


static func color(id: String) -> Color:
	return _plants.call("color", _plants.call("plant_of", id))


## The colour of its stripes and dots, for the bits in the jar.
static func second(id: String) -> Color:
	return _plants.call("second", _plants.call("plant_of", id))


static func glows(id: String) -> bool:
	return bool(_plants.call("glows", _plants.call("plant_of", id)))


## Somebody bought these: it gets known, and a bag of its seeds comes up in an islander's garden.
static func sold(base: Base, raw: String, n: int) -> void:
	if (fruit(raw) or seeds(raw)) and base.get("own_plants") != null:
		base.get("own_plants").call("sold", raw, n)
