class_name Honey
## Honey tastes of the flowers around its hive. Any kind pays where a recipe asks for "honey".
##
## The one rule: a cost or an ingredient named PLAIN is met by any id in kinds(). Costs are
## settled to real ids before they leave the pack (Save.take, Base.split_cost), so refunds give
## back the same jars, and the host folds them back to PLAIN when it checks a payment
## (Power.paid_for). Cookbook.pick and neighbours' likes compare through plain().

const PLAIN := "honey"
## The flower that has to make most of a hive's patch, and the jar it fills.
const FROM := {"lavender": "lavender_honey", "sunflower": "sunflower_honey", "bluebell": "bluebell_honey",
	"honey_spire": "spire_honey", "glowcap": "glowcap_honey"}
const ITEMS := {
	"lavender_honey": {"name": "Lavender honey", "food": 13, "about": "Pale and flowery, from a hive among lavender. Works wherever honey does"},
	"sunflower_honey": {"name": "Sunflower honey", "food": 13, "about": "Deep gold, from a hive among sunflowers. Works wherever honey does"},
	"bluebell_honey": {"name": "Bluebell honey", "food": 13, "about": "Light and cool, from a hive among bluebells. Works wherever honey does"},
	"spire_honey": {"name": "Honey spire honey", "food": 13, "about": "Rich and warm, from a hive among honey spires. Works wherever honey does"},
	"glowcap_honey": {"name": "Glowcap honey", "food": 14, "about": "It glows a little in the jar. Works wherever honey does"},
}
## What a jar is worth to anyone buying, ordinary honey first.
const WORTH := {"honey": 6, "lavender_honey": 8, "sunflower_honey": 8, "bluebell_honey": 8, "spire_honey": 9, "glowcap_honey": 10}
const TINT := {"honey": Color("f0a52e"), "lavender_honey": Color("c4a6e0"), "sunflower_honey": Color("e58d12"),
	"bluebell_honey": Color("a9c2e6"), "spire_honey": Color("d27a36"), "glowcap_honey": Color("9d72e0")}
const LID := {"honey": Color("e2604f"), "lavender_honey": Color("8f6cc4"), "sunflower_honey": Color("f2c14e"),
	"bluebell_honey": Color("5f8fe0"), "spire_honey": Color("c9485b"), "glowcap_honey": Color("4a3b6b")}


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)
	for id: String in WORTH:
		if list.has(id):
			list[id] = list[id].duplicate()
			list[id]["worth"] = WORTH[id]
	if list.has(PLAIN):
		list[PLAIN].name = "Wildflower honey"


## Ordinary honey first, then the flower kinds.
static func kinds() -> Array:
	return [PLAIN] + FROM.values()


static func is_honey(id: String) -> bool:
	return id == PLAIN or ITEMS.has(id)


## The ingredient a jar stands for in recipes and likes.
static func plain(id: String) -> String:
	return PLAIN if ITEMS.has(id) else id


static func likes(list: Array, id: String) -> bool:
	return id in list or (is_honey(id) and PLAIN in list)


## How many of `id` a cost can draw on, with any honey counting as honey.
static func count(id: String, have: Callable) -> int:
	if id != PLAIN:
		return have.call(id)
	var n := 0
	for kind: String in kinds():
		n += int(have.call(kind))
	return n


## The same cost with "honey" spelled out as the jars that pay it: the pack first (ordinary,
## then the kinds in order), then `stock` (chests nearby). What can't be found stays "honey".
static func settle(cost: Dictionary, have: Callable, stock := {}) -> Dictionary:
	if not cost.has(PLAIN):
		return cost
	var out := cost.duplicate()
	var need := int(out[PLAIN])
	out.erase(PLAIN)
	var used := {}
	for source: int in 2:
		for kind: String in kinds():
			if need <= 0:
				break
			var there := int(have.call(kind)) if source == 0 else int(stock.get(kind, 0))
			if source == 0 and cost.has(kind):
				there -= int(cost[kind])
			var n := mini(there, need)
			if n > 0:
				used[kind] = int(used.get(kind, 0)) + n
				need -= n
	if need > 0:
		used[PLAIN] = int(used.get(PLAIN, 0)) + need
	for kind: String in used:
		out[kind] = int(out.get(kind, 0)) + used[kind]
	return out


## A payment as the host compares it with a recipe: honey kinds count as honey.
static func folded(paid: Dictionary) -> Dictionary:
	var any := false
	for id: Variant in paid:
		if id is String and ITEMS.has(id):
			any = true
			break
	if not any:
		return paid
	var out := {}
	for id: Variant in paid:
		var key: Variant = plain(id) if id is String else id
		var n: Variant = paid[id]
		if n is not int:
			return paid
		out[key] = int(out.get(key, 0)) + n
	return out


## The kind a patch gives: one flower must make more than half of it.
static func taste(kinds_found: Dictionary) -> String:
	var total := 0
	for id: String in kinds_found:
		total += int(kinds_found[id])
	for id: String in kinds_found:
		if FROM.has(id) and int(kinds_found[id]) * 2 > total:
			return FROM[id]
	return PLAIN


static func flower_of(kind: String) -> String:
	return FROM.find_key(kind) if kind != PLAIN else ""


## Honey and wax from combs: `grades` darken it, `tastes` (same order, may be short) flavour it.
static func from_combs(grades: Array, tastes: Array) -> Dictionary:
	if grades.is_empty():
		return {}
	var rich := {}
	var jars := {}
	for i in grades.size():
		var kind: String = tastes[i] if i < tastes.size() and tastes[i] is String and is_honey(tastes[i]) else PLAIN
		jars[kind] = int(jars.get(kind, 0)) + 1
		rich[kind] = int(rich.get(kind, 0)) + int(grades[i])
	var out := {}
	for kind: String in jars:
		out[kind] = jars[kind] + rich[kind] / 2
	out["beeswax"] = grades.size()
	return out


static func name_of(kind: String) -> String:
	return "Wildflower honey" if kind == PLAIN else String(ITEMS.get(kind, {}).get("name", "Honey"))


## A round jar with a cloth lid, in its own colour. Glowcap honey glows a little.
static func jar(k: MeshKit, id: String) -> bool:
	if not TINT.has(id):
		return false
	var tint: Color = TINT[id]
	var body := MeshKit.glow(tint, 0.3) if id == "glowcap_honey" else tint
	k.blob(Vector3(0, -0.12, 0), Vector3(0.33, 0.3, 0.33), body, 7, 14)
	k.blob(Vector3(0, 0.1, 0), Vector3(0.3, 0.12, 0.3), body.lightened(0.14), 5, 14)
	k.rod(Vector3(0, 0.17, 0), Vector3(0, 0.24, 0), 0.23, 0.23, 14, Color("f3ead8"))
	k.blob(Vector3(0, 0.27, 0), Vector3(0.3, 0.1, 0.3), LID[id], 5, 14)
	k.blob(Vector3(0, 0.33, 0), Vector3(0.07, 0.05, 0.07), LID[id].lightened(0.2), 4, 8)
	k.blob(Vector3(0, -0.08, 0.31), Vector3(0.15, 0.13, 0.04), Color("fff3d2"), 5, 10)
	var flower := flower_of(id)
	if Items.LIST.get(flower, {}).has("flower"):
		var petal: Color = Items.LIST[flower].flower
		for i in 5:
			var a := i * TAU / 5.0
			k.blob(Vector3(cos(a) * 0.045, -0.08 + sin(a) * 0.045, 0.345), Vector3(0.035, 0.035, 0.012), petal, 3, 6)
		k.blob(Vector3(0, -0.08, 0.355), Vector3(0.025, 0.025, 0.01), Color("f2c14e"), 3, 6)
	elif id == "glowcap_honey":
		k.blob(Vector3(0, -0.06, 0.345), Vector3(0.07, 0.04, 0.012), MeshKit.glow(Color("b994e9"), 0.6), 3, 8)
		k.rod(Vector3(0, -0.14, 0.345), Vector3(0, -0.07, 0.345), 0.018, 0.018, 5, Color("efe3d0"))
	else:
		k.blob(Vector3(0, -0.08, 0.345), Vector3(0.05, 0.04, 0.012), Color("f2c14e"), 3, 8)
	return true
