class_name Rods
## Rod lengths are in metres. Cast, reel, hold, give and bite are relative to Old faithful.

const FIRST := "faithful"
const TRAITS := {"cast": "Cast", "reel": "Reel", "hold": "Hold", "give": "Flex", "bite": "Bite"}
const SECOND_FLOAT := Vector3(1.35, 0, 0)
const SMALL_FISH := 0.9
const BIG_FISH := 8.0
const LEAF_AT := 8
const FLOWER_AT := 25

static var LIST := {
	FIRST: {
		"name": "Old faithful", "about": "A steady red and white rod for any day.",
		"look": {"shape": "faithful", "length": 1.8, "shaft": Color("f3ead8"), "trim": Color("e2604f"), "grip": Color("5b4636")},
		"cast": 1.0, "reel": 1.0, "hold": 1.0, "give": 1.0, "bite": 1.0,
	},
	"bamboo": {
		"name": "Bent bamboo", "about": "A slow reel on a long, soft rod.",
		"price": 220,
		"look": {"shape": "bamboo", "length": 2.16, "shaft": Color("d8b457"), "trim": Color("819d4b"), "grip": Color("5f7655")},
		"cast": 1.22, "reel": 0.82, "hold": 0.95, "give": 1.24, "bite": 0.95,
	},
	"bloomwood": {
		"name": "Bloomwood", "about": "Soft driftwood that grows as you fish.",
		"cost": {"wood": 12, "rope": 4, "daisy": 2}, "special": "grow",
		"look": {"shape": "wood", "length": 1.68, "shaft": Color("ad805b"), "trim": Color("7f9b58"), "grip": Color("604238")},
		"cast": 0.88, "reel": 0.9, "hold": 1.1, "give": 1.29, "bite": 0.94,
	},
	"pocket": {
		"name": "Pocket rod", "about": "Reels little fish in fast.",
		"trophy": "first_ten", "special": "small",
		"look": {"shape": "pocket", "length": 1.17, "shaft": Color("ffbf59"), "trim": Color("61b6af"), "grip": Color("386b71")},
		"cast": 0.68, "reel": 0.94, "hold": 0.7, "give": 1.16, "bite": 1.08,
	},
	"coral": {
		"name": "Coral fan", "about": "Fish bite quickly on this short rod.",
		"catch": "beadle",
		"look": {"shape": "coral", "length": 1.6, "shaft": Color("e67576"), "trim": Color("f9bcaf"), "grip": Color("70445b")},
		"cast": 0.83, "reel": 0.92, "hold": 0.95, "give": 1.12, "bite": 1.27,
	},
	"lantern": {
		"name": "Lamplight", "about": "A lit tip calls fish at night.",
		"cost": {"copper": 6, "glass": 5, "glow_bait": 8}, "special": "night",
		"look": {"shape": "lantern", "length": 1.87, "shaft": Color("476b81"), "trim": Color("d28f51"), "grip": Color("443b4b")},
		"cast": 1.03, "reel": 0.91, "hold": 1.08, "give": 1.05, "bite": 0.82,
	},
	"double": {
		"name": "Side by side", "about": "Two floats draw fish from a wider patch.",
		"price": 620, "special": "double",
		"look": {"shape": "double", "length": 1.82, "shaft": Color("467d82"), "trim": Color("f6c26e"), "grip": Color("365461")},
		"cast": 0.9, "reel": 0.94, "hold": 1.12, "give": 0.92, "bite": 1.02,
	},
	"glass": {
		"name": "Prism glass", "about": "Takes on fish colours and draws fish that split.",
		"catch": "prismit", "special": "prism",
		"look": {"shape": "glass", "length": 2.0, "shaft": Color("86e3dc"), "trim": Color("ba9be2"), "grip": Color("506084")},
		"cast": 1.15, "reel": 1.07, "hold": 0.75, "give": 0.79, "bite": 0.96,
	},
	"copper": {
		"name": "Copper swift", "about": "Long casts, fast reels and little give.",
		"price": 1200,
		"look": {"shape": "copper", "length": 2.22, "shaft": Color("bd683b"), "trim": Color("eab270"), "grip": Color("523e35")},
		"cast": 1.29, "reel": 1.28, "hold": 0.88, "give": 0.71, "bite": 0.84,
	},
	"bone": {
		"name": "Whale song", "about": "Carved bone that hums near big fish.",
		"trophy": "big_one", "special": "hum",
		"look": {"shape": "bone", "length": 1.96, "shaft": Color("f3e7cf"), "trim": Color("76a2a3"), "grip": Color("5b5452")},
		"cast": 0.98, "reel": 0.81, "hold": 1.3, "give": 0.9, "bite": 0.89,
	},
}
