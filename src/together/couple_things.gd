class_name CoupleThings
## Everything two people can build, make and give each other, in one list: the bed for two, the
## picnic, the jar of days, keepsakes, note paper, lanterns and flowers in a bunch.

const HEARTS := "heart_jar"
const BOUQUET := "bouquet"         # "bouquet", or "bouquet_daisy" when most of it is daisies
const JUG := "jug_of"              # the same, standing in a jug
const NOTE := "note_paper"
const LANTERNS := "lantern_pair"
const BUNCH := 5                   # flowers in one
const MIXED := ["poppy", "daisy", "bluebell", "tulip", "sunflower"]

const ITEMS := {
	"woven_bracelet": {"name": "Woven bracelet", "hold": true, "about": "For somebody you belong with. Hold it, look at them and ask"},
	"heart_locket": {"name": "Heart locket", "hold": true, "about": "For somebody you belong with. Hold it, look at them and ask"},
	NOTE: {"name": "Note paper", "hold": true, "about": "Write something and leave it on a bed, a door or a chest"},
	LANTERNS: {"name": "Two paper lanterns", "hold": true, "about": "At night by the water, light them and let them go together"},
}
const RECIPES := [
	{"at": "hand", "gives": "woven_bracelet", "cost": {"fibre": 4}},
	{"at": "workbench", "gives": "heart_locket", "cost": {"copper": 1, "fibre": 1}},
	{"at": "hand", "gives": NOTE, "count": 3, "cost": {"fibre": 1}},
	{"at": "hand", "gives": LANTERNS, "cost": {"fibre": 3, "wood": 1}},
]
const CLOTHES := {
	"pair_bracelet": {"name": "Woven bracelet", "slot": "hands", "keepsake": true, "dye": 9},
	"pair_locket": {"name": "Heart locket", "slot": "neck", "keepsake": true, "dye": 9},
}
## What you wear of what somebody gave you.
const WORN := {"woven_bracelet": "pair_bracelet", "heart_locket": "pair_locket"}


static func pieces() -> Dictionary:
	var out := {HEARTS: {"name": "Jar of days", "tab": "Home", "slot": "free", "cost": {"glass": 2, "plank": 1}, "size": Vector3(0.46, 0.62, 0.46), "small": true, "dry": true,
		"about": "For two who are together: a paper heart for every day since"}}
	out.merge(Bedding.PIECES)
	out.merge(Picnic.PIECES)
	for kind: String in kinds():
		out[JUG + kind] = {"name": "%s in a jug" % name_of(kind), "slot": "free", "cost": {BOUQUET + kind: 1}, "size": Vector3(0.52, 0.86, 0.52), "small": true}
	return out


static func install(list: Dictionary) -> void:
	list.merge(ITEMS)
	for kind: String in kinds():
		list[BOUQUET + kind] = {"name": name_of(kind), "place": JUG + kind, "about": "To give to somebody, or to stand in a jug at home"}


## "" is the mixed one, then one for each flower.
static func kinds() -> Array:
	return [""] + Items.FLOWERS.map(func(f: String) -> String: return "_" + f)


static func name_of(kind: String) -> String:
	var flower := kind.trim_prefix("_").replace("_", " ")
	return "Bouquet" if kind.is_empty() else "%s bouquet" % (flower[0].to_upper() + flower.substr(1))


static func flowers_of(id: String) -> Array:
	var kind := id.trim_prefix(BOUQUET).trim_prefix(JUG).trim_prefix("_")
	return [kind, kind, kind, "daisy" if kind != "daisy" else "bluebell", kind] if Items.FLOWERS.has(kind) else MIXED


static func build(k: MeshKit, kind: String) -> bool:
	if kind == Bedding.TWO:
		Bedding.build(k)
		return true
	return CoupleLooks.build(k, kind)


static func dress(p: Base.Piece, world: World) -> void:
	if p.kind == Bedding.TWO:
		Bedding.dress(p)
	elif p.kind == HEARTS:
		CoupleLooks.furnish_jar(p)
		world.together.pairs.fill(p)


# ------------------------------------------------------------------ flowers in a bunch

static func flowers_in_pack() -> int:
	var n := 0
	for f: String in Items.FLOWERS:
		n += Save.count(f)
	return n


## Five flowers, first what's in the paw, then whatever there is most of.
static func tie(first: String) -> String:
	if flowers_in_pack() < BUNCH:
		return ""
	var left := BUNCH
	var cost := {}
	var order := Items.FLOWERS.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return Save.count(a) > Save.count(b) if a != first and b != first else a == first)
	for f: String in order:
		var n := mini(left, Save.count(f))
		if n > 0:
			cost[f] = n
			left -= n
	var out := BOUQUET
	for f: String in cost:
		if cost[f] >= 3:
			out = "%s_%s" % [BOUQUET, f]
	var after := {out: 1}
	if not Save.take(cost):
		return ""
	if not Save.room_for(after):
		Save.give(cost)
		return ""
	Save.give(after)
	return out
