class_name NeighbourPeople
## Stable IDs are shared by the world save, the friendship book and the plans.

const PEOPLE := {
	"briar": {
		"name": "Briar", "animal": "rabbit", "job": "gardener", "fur": 23, "voice": 0,
		"likes": ["daisy", "carrot", "compost"], "dislike": "weed", "keepsake_clothes": "straw_hat", "other_clothes": "overalls",
		"dye": 30, "plan": "Seed drawers", "parcel": "daisy"
	},
	"fig": {
		"name": "Fig", "animal": "cat", "job": "baker", "fur": 21, "voice": 2,
		"likes": ["honey", "pumpkin", "coconut"], "dislike": "grump_chili", "keepsake_clothes": "big_bow", "other_clothes": "cafe_apron",
		"dye": 36, "plan": "Pie stand", "parcel": "pumpkin_pie", "adores": "honey_cake"
	},
	"reed": {
		"name": "Reed", "animal": "otter", "job": "net mender", "fur": 12, "voice": 1,
		"likes": ["fibre", "rope", "salted_fish"], "dislike": "weed", "keepsake_clothes": "bucket_hat", "other_clothes": "fish_sweater",
		"dye": 14, "plan": "Net float rack", "parcel": "rope"
	},
	"vesper": {
		"name": "Vesper", "animal": "wolf", "job": "star watcher", "fur": 33, "voice": 4,
		"likes": ["glowcap", "bluebell", "candle"], "dislike": "grump_chili", "keepsake_clothes": "witch_hat", "other_clothes": "cape",
		"dye": 26, "plan": "Pocket observatory", "parcel": "glowcap"
	},
	"stamp": {
		"name": "Stamp", "animal": "dog", "job": "postal gull's friend", "fur": 5, "voice": 0,
		"likes": ["salted_fish", "sunflower", "rope"], "dislike": "weed", "keepsake_clothes": "cap", "other_clothes": "backpack",
		"dye": 13, "plan": "Gull perch", "parcel": "sunflower"
	},
	"dune": {
		"name": "Dune", "animal": "rhino", "job": "sand castle builder", "fur": 33, "voice": 3,
		"likes": ["coconut", "sea_salt", "tugboat"], "dislike": "glowcap", "keepsake_clothes": "frog_hat", "other_clothes": "cargo_pants",
		"dye": 14, "plan": "Sand palace", "parcel": "tugboat"
	},
	"dew": {
		"name": "Dew", "animal": "sheep", "job": "snail keeper", "fur": 7, "voice": 2,
		"likes": ["pea", "poppy", "pot"], "dislike": "sea_salt", "keepsake_clothes": "beret", "other_clothes": "short_sweater",
		"dye": 4, "plan": "Snail shelter", "parcel": "poppy"
	},
	"kip": {
		"name": "Kip", "animal": "fox", "job": "bell tuner", "fur": 20, "voice": 1,
		"likes": ["bluebell", "copper", "honey"], "dislike": "grump_chili", "keepsake_clothes": "headphones", "other_clothes": "flannel",
		"dye": 17, "plan": "Three shell bells", "parcel": "bluebell"
	},
	"sol": {
		"name": "Sol", "animal": "lion", "job": "tea blender", "fur": 35, "voice": 3,
		"likes": ["lavender", "honey", "coconut"], "dislike": "salted_fish", "keepsake_clothes": "flower_crown", "other_clothes": "long_skirt",
		"dye": 37, "plan": "Tea service", "parcel": "lavender"
	},
	"brisk": {
		"name": "Brisk", "animal": "cheetah", "job": "weather reader", "fur": 19, "voice": 1,
		"likes": ["sunflower", "glowcap", "glass"], "dislike": "grump_chili", "keepsake_clothes": "goggles", "other_clothes": "raincoat",
		"dye": 10, "plan": "Rain gauge", "parcel": "sunflower"
	},
	"mica": {
		"name": "Mica", "animal": "dragon", "job": "kiln keeper", "fur": 15, "voice": 4,
		"likes": ["charcoal", "glowcap", "pot"], "dislike": "sea_salt", "keepsake_clothes": "lantern_hat", "other_clothes": "work_gloves",
		"dye": 11, "plan": "Ember pot", "parcel": "pot"
	},
	"tansy": {
		"name": "Tansy", "animal": "coyote", "job": "quilt maker", "fur": 22, "voice": 2,
		"likes": ["fibre", "tulip", "beeswax"], "dislike": "grump_chili", "keepsake_clothes": "round_glasses", "other_clothes": "big_hoodie",
		"dye": 16, "plan": "Folded quilts", "parcel": "neighbour_knit"
	},
	"brine": {
		"name": "Brine", "animal": "otter", "job": "tide pool guide", "fur": 8, "voice": 3,
		"likes": ["crab", "mussel", "shrimp"], "dislike": "pumpkin_pie", "keepsake_clothes": "diving_helmet", "other_clothes": "swim_trunks",
		"dye": 32, "plan": "Tide pool bowl", "parcel": "mussel"
	},
	"nell": {
		"name": "Nell", "animal": "rabbit", "job": "sign painter", "fur": 28, "voice": 0,
		"likes": ["tulip", "poppy", "bluebell"], "dislike": "weed", "keepsake_clothes": "monocle", "other_clothes": "striped_shirt",
		"dye": 1, "plan": "Paint sample board", "parcel": "tulip"
	},
	"pike": {
		"name": "Pike", "animal": "dog", "job": "pier angler", "fur": 21, "voice": 4,
		"likes": ["eel_noodles", "grilled_fish", "tugboat"], "dislike": "coconut", "keepsake_clothes": "pirate_hat", "other_clothes": "sailor_top",
		"dye": 30, "plan": "Rod rest", "parcel": "grilled_fish"
	},
	"wisp": {
		"name": "Wisp", "animal": "cat", "job": "lamp lighter", "fur": 6, "voice": 3,
		"likes": ["beeswax", "candle", "glowcap"], "dislike": "grump_chili", "keepsake_clothes": "star_glasses", "other_clothes": "pleated_skirt",
		"dye": 25, "plan": "Night light", "parcel": "candle"
	},
}

const MAT := "welcome_mat"
const PORTRAIT := "neighbour_picture_"
const PLAN := "neighbour_plan_"
const ITEMS := {"neighbour_knit": {"name": "Knitted fish", "hold": true}}
const WISHES := [
	"Could I have a seat that faces the sea? The one I've got faces a wall.",
	"Could we have flowers near my door? Two pots would do.",
	"Could we have an aquarium near my room? I'll feed them. I've got crumbs.",
	"Could you put a light near my mat? I went in at the wrong door last night.",
]

static func outfit(who: String) -> Dictionary:
	var row: Dictionary = PEOPLE[who]
	var look := Wardrobe.of_animal(row.animal)
	look.body = "rounder" if row.animal in ["rhino", "sheep", "cat", "otter"] else "chubby"
	look.fur = row.fur
	look.voice = row.voice
	var wear: Dictionary = look.wear
	for article: String in [clothing(who), row.other_clothes]:
		wear[Wardrobe.CLOTHES[article].slot] = [article, row.dye]
	if not wear.has("neck") and who in ["reed", "dew", "pike", "wisp", "fig", "kip"]:
		wear.neck = ["bandana" if who in ["reed", "pike"] else "bow_tie", (int(row.dye) + 7) % Wardrobe.COLORS.size()]
	if not wear.has("feet"):
		wear.feet = ["rain_boots" if who in ["briar", "brisk", "brine"] else "boots", 12 if int(row.fur) != 12 else 22]
	return look


static func add_pieces(list: Dictionary) -> void:
	list[MAT] = {"name": "Welcome mat", "tab": "Home", "slot": "free", "flat": true, "dry": true,
		"cost": {"fibre": 3}, "size": Vector3(1.23, 0.065, 0.77), "about": "Set it at the door of a room with a bed, a light and a seat"}
	for who: String in PEOPLE:
		var row: Dictionary = PEOPLE[who]
		list[PORTRAIT + who] = {"name": "%s's picture" % row.name, "tab": "Home", "slot": "free", "wall_prop": true,
			"cost": {"plank": 1, "fibre": 1}, "size": Vector3(0.82, 1.67, 0.18), "about": "A picture from %s" % row.name}
		list[PLAN + who] = {"name": row.plan, "tab": "Home", "slot": "free", "small": true,
			"cost": {"plank": 2, "fibre": 1}, "size": Vector3(0.64, 0.76, 0.52), "about": "A plan from %s" % row.name}


static func reward_piece(kind: String) -> bool:
	return kind.begins_with(PORTRAIT) or kind.begins_with(PLAN)


static func own_piece(kind: String) -> bool:
	return kind == MAT or reward_piece(kind)


static func clothing(who: String) -> String:
	return "neighbour_wear_" + who


static func add_clothes(list: Dictionary) -> void:
	for who: String in PEOPLE:
		var row: Dictionary = PEOPLE[who]
		var cut: Dictionary = list[row.keepsake_clothes]
		list[clothing(who)] = {"name": "%s's %s" % [row.name, String(cut.name).to_lower()],
			"slot": cut.slot, "dye": row.dye, "cut": row.keepsake_clothes, "neighbour": who}


static func trim(article: String, tint: Color, fig: Figure, kits: Dictionary) -> void:
	if not article.begins_with("neighbour_wear_"):
		return
	var who := article.trim_prefix("neighbour_wear_")
	var accent := Color("f3d489").lerp(tint.lightened(0.52), 0.33)
	if who in ["brisk", "nell", "wisp"]:
		var badge := fig.on_head(-0.52, 0.21, 0.077)
		badge.origin = _on_what_they_wear(kits.face, badge.origin)
		var lens: Soft = kits.face
		for i in 3:
			lens.ball(badge * Vector3(0.028 * i, 0.009 * i, -0.006),
				Vector3(0.012, 0.017, 0.011), accent, badge.basis, 6)
		return
	var t := fig.on_head(-0.60, 0.67, 0.14)
	t.origin = _on_what_they_wear(kits.face, t.origin)
	var head: Soft = kits.face
	var size := Vector3(0.065, 0.04, 0.026)
	head.ball(t.origin, size, tint.darkened(0.22), t.basis, 7)
	for i in 3:
		head.ball(t * Vector3(0.03 * (i - 1), sin(i * 1.6) * 0.019, -0.022),
			Vector3(0.016, 0.018, 0.013), accent, t.basis, 6)


## Straight in from outside until something is there: the hat, the band, or the fur. At one distance
## for every hat the pin hung in the air beside a cap.
static func _on_what_they_wear(k: Soft, at: Vector3) -> Vector3:
	var out := (at - Figure.HEAD).normalized()
	var from := Figure.HEAD + out * 1.2
	var near := INF
	for i in range(0, k.verts.size() - 2, 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, -out, k.verts[i], k.verts[i + 1], k.verts[i + 2])
		if hit != null:
			near = minf(near, from.distance_to(hit))
	return from - out * (near - 0.008) if is_finite(near) else at
