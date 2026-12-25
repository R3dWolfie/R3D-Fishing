class_name Wardrobe
## Who you can be and what you can wear. Only the list: how it looks is in critter.gd,
## the page is in ui/character_page.gd, and what you own is in your save.
##
## A look is {"animal": "cat", "fur": 0, ..., "ears": "own", ..., "voice": 0,
## "wear": {"hat": ["beanie", 3]}}: colours are places in COLORS, shapes are names from
## SHAPES, and every piece of clothing has a colour of its own.

## Furs, cloth, hair and eyes all pick from these. Only add at the end: saves keep the place.
const COLORS := [
	Color("c98a55"), Color("e2604f"), Color("5a9bd4"), Color("7fb34f"), Color("a77bd1"), Color("f0d9b0"),
	Color("2e2a3a"), Color("f6f1ea"), Color("8d8a94"), Color("f4a6c0"), Color("f2c14e"), Color("ef8a3c"),
	Color("6b4630"), Color("3a5f8f"), Color("3fae9f"), Color("b9e3d0"), Color("c9b8f0"), Color("8f2f45"),
	Color("ffd9b8"), Color("f7b27a"), Color("e98b5a"), Color("a5673f"), Color("d9b98c"), Color("fff3d6"),
	Color("a9d8f5"), Color("7e8fd6"), Color("4a3b6b"), Color("ff7fa8"), Color("ffd3e0"), Color("cbe58a"),
	Color("2f6b4f"), Color("24305e"), Color("5fd0e0"), Color("b7b3bd"), Color("55525f"), Color("ffd98c"),
	Color("ee9e82"), Color("a6659c"), Color("e1a950"),
]
const COLOR_NAMES := ["Brown", "Red", "Blue", "Leaf", "Purple", "Cream", "Charcoal", "White", "Grey", "Pink", "Yellow", "Orange",
	"Dark brown", "Denim", "Teal", "Mint", "Lavender", "Wine", "Peach", "Apricot", "Ginger", "Chestnut", "Sand", "Vanilla",
	"Sky", "Periwinkle", "Plum", "Hot pink", "Baby pink", "Lime", "Forest", "Navy", "Aqua", "Light grey", "Slate", "Honey", "Peachbloom", "Plum bell", "Honey spire"]

## What can be painted, and what it's called.
const PAINTS := {"fur": "Fur", "mark": "Markings", "inner": "Ears and paws", "nose": "Nose", "eyes": "Eyes", "hair_color": "Hair", "horn_color": "Horns"}

## What each animal starts with. Its own ears, tail and so on are in critter.gd.
const ANIMALS := {
	"otter": {"name": "Otter", "fur": 0, "mark": 23, "inner": 18, "nose": 6, "hair_color": 12, "horn_color": 23},
	"cat": {"name": "Cat", "fur": 19, "mark": 23, "inner": 9, "nose": 27, "hair_color": 20, "horn_color": 23},
	"dog": {"name": "Dog", "fur": 5, "mark": 21, "inner": 9, "nose": 6, "hair_color": 21, "horn_color": 23},
	"fox": {"name": "Fox", "fur": 20, "mark": 23, "inner": 23, "nose": 6, "hair_color": 12, "horn_color": 23},
	"wolf": {"name": "Wolf", "fur": 33, "mark": 7, "inner": 28, "nose": 6, "hair_color": 34, "horn_color": 23},
	"coyote": {"name": "Coyote", "fur": 22, "mark": 23, "inner": 18, "nose": 6, "hair_color": 21, "horn_color": 23},
	"sheep": {"name": "Sheep", "fur": 7, "mark": 18, "inner": 9, "nose": 9, "hair_color": 7, "horn_color": 22},
	"rabbit": {"name": "Rabbit", "fur": 23, "mark": 7, "inner": 9, "nose": 9, "hair_color": 18, "horn_color": 23},
	"lion": {"name": "Lion", "fur": 35, "mark": 23, "inner": 18, "nose": 21, "hair_color": 20, "horn_color": 23},
	"cheetah": {"name": "Cheetah", "fur": 35, "mark": 12, "inner": 18, "nose": 6, "hair_color": 12, "horn_color": 23},
	"rhino": {"name": "Rhino", "fur": 33, "mark": 7, "inner": 9, "nose": 8, "hair_color": 34, "horn_color": 23},
	"dragon": {"name": "Dragon", "fur": 15, "mark": 23, "inner": 19, "nose": 14, "hair_color": 14, "horn_color": 19},
	"human": {"name": "Human", "fur": 18, "mark": 18, "inner": 9, "nose": 19, "hair_color": 12, "horn_color": 23},
}

## Everything about you that isn't a colour. The first one is what you start with.
const SHAPES := {
	"body": {"chubby": "Chubby", "slim": "Slim", "normal": "Medium", "rounder": "Rounder", "ball": "Ball"},
	"pattern": {"own": "Its own", "plain": "Plain", "belly": "Belly", "cheeks": "Snowy face", "socks": "Socks", "mask": "Mask", "points": "Dark tips", "patches": "Patches", "tabby": "Tabby", "tiger": "Tiger", "spots": "Spots", "blaze": "Blaze", "hood": "Hood", "heart": "Heart", "stars": "Stars"},
	"ears": {"own": "Its own", "cat": "Cat", "fox": "Big fox", "wolf": "Pointed", "round": "Round", "mouse": "Mouse", "rabbit": "Rabbit", "lop": "Lop", "half": "One folded", "floppy": "Floppy", "fold": "Folded", "side": "Sideways", "small": "Tiny", "fins": "Fins", "human": "Human", "elf": "Elf", "none": "None"},
	"tail": {"own": "Its own", "otter": "Otter", "cat": "Cat", "puppy": "Curly", "fox": "Fox", "wolf": "Bushy", "squirrel": "Squirrel", "bunny": "Pompom", "lion": "Lion", "ringed": "Ringed", "dragon": "Dragon", "none": "None"},
	"eye_style": {"button": "Button", "sparkly": "Sparkly", "big": "Big", "dots": "Dots", "lashes": "Lashes", "sleepy": "Sleepy", "happy": "Happy", "wink": "Wink", "slit": "Cat eyes", "grumpy": "Grumpy", "worried": "Worried", "stars": "Starry", "hearts": "Hearts", "googly": "Googly"},
	"mouth": {"cat": "Cat", "smile": "Smile", "open": "Happy", "tongue": "Tongue out", "fang": "Fang", "teeth": "Buck teeth", "oh": "Oh", "flat": "Hmm", "grin": "Grin"},
	"cheeks": {"blush": "Blush", "none": "Nothing", "freckles": "Freckles", "whiskers": "Whiskers", "both": "Blush and whiskers", "hearts": "Hearts", "stars": "Stars", "plaster": "Plaster", "paint": "Face paint"},
	"hair": {"own": "Its own", "none": "None", "tuft": "Tuft", "fringe": "Fringe", "bob": "Bob", "long": "Long", "ponytail": "Ponytail", "twin": "Twin tails", "braid": "Braid", "buns": "Buns", "curls": "Curls", "spiky": "Spiky", "mohawk": "Mohawk", "mane": "Mane"},
	"horns": {"own": "Its own", "none": "None", "small": "Small", "dragon": "Dragon", "ram": "Ram", "unicorn": "Unicorn", "antlers": "Antlers", "nose": "Nose horn", "antennae": "Antennae", "halo": "Halo"},
}

const SLOTS := {"hat": "Hats", "face": "Glasses", "neck": "Necks", "top": "Tops", "bottom": "Bottoms", "hands": "Hands", "feet": "Feet", "back": "Backs"}

## `price` is bought with money, `trophy` comes with that achievement, neither is free.
## `dye` is the colour it starts in.
static var CLOTHES := {
	"cap": {"name": "Cap", "slot": "hat", "price": 40, "dye": 1}, "straw_hat": {"name": "Straw hat", "slot": "hat", "price": 50, "dye": 10, "trophy": "giant_grower"},
	"beanie": {"name": "Beanie", "slot": "hat", "price": 60, "dye": 13}, "beret": {"name": "Beret", "slot": "hat", "price": 70, "dye": 17},
	"big_bow": {"name": "Big bow", "slot": "hat", "price": 70, "dye": 9}, "flower_crown": {"name": "Flower crown", "slot": "hat", "price": 80, "dye": 9, "trophy": "flower_cross"},
	"frog_hat": {"name": "Frog hat", "slot": "hat", "price": 90, "dye": 3}, "headphones": {"name": "Headphones", "slot": "hat", "price": 120, "dye": 9},
	"bucket_hat": {"name": "Fishing hat", "slot": "hat", "trophy": "first_ten", "dye": 3}, "party_hat": {"name": "Party hat", "slot": "hat", "trophy": "ten_days", "dye": 2},
	"witch_hat": {"name": "Witch hat", "slot": "hat", "trophy": "nightblooms", "dye": 6}, "pirate_hat": {"name": "Pirate hat", "slot": "hat", "trophy": "grumpy", "dye": 6},
	"lantern_hat": {"name": "Lantern hat", "slot": "hat", "trophy": "gobs", "dye": 4}, "diving_helmet": {"name": "Diving helmet", "slot": "hat", "trophy": "deep", "dye": 11},
	"manta_hood": {"name": "Manta hood", "slot": "hat", "trophy": "friend", "dye": 13}, "crown": {"name": "Crown", "slot": "hat", "trophy": "rich", "dye": 10},

	"round_glasses": {"name": "Round glasses", "slot": "face", "price": 50, "dye": 6}, "sunglasses": {"name": "Sunglasses", "slot": "face", "price": 60, "dye": 6},
	"heart_glasses": {"name": "Heart glasses", "slot": "face", "price": 80, "dye": 9}, "eye_patch": {"name": "Eye patch", "slot": "face", "price": 40, "dye": 6},
	"blush": {"name": "Blush", "slot": "face", "price": 30, "dye": 9}, "goggles": {"name": "Goggles", "slot": "face", "price": 60, "dye": 2},
	"monocle": {"name": "Monocle", "slot": "face", "trophy": "seller", "dye": 10}, "star_glasses": {"name": "Star glasses", "slot": "face", "trophy": "echo", "dye": 10},

	"scarf": {"name": "Scarf", "slot": "neck", "dye": 10}, "bandana": {"name": "Bandana", "slot": "neck", "price": 30, "dye": 1},
	"bow_tie": {"name": "Bow tie", "slot": "neck", "price": 40, "dye": 1}, "bell_ribbon": {"name": "Ribbon with a bell", "slot": "neck", "price": 60, "dye": 9},
	"heart_choker": {"name": "Heart choker", "slot": "neck", "price": 60, "dye": 6}, "shell_necklace": {"name": "Shell necklace", "slot": "neck", "trophy": "castles", "dye": 5},

	"tshirt": {"name": "T-shirt", "slot": "top", "dye": 2}, "striped_shirt": {"name": "Striped shirt", "slot": "top", "price": 40, "dye": 13},
	"flannel": {"name": "Flannel shirt", "slot": "top", "price": 70, "dye": 1}, "hoodie": {"name": "Hoodie", "slot": "top", "price": 90, "dye": 4},
	"big_hoodie": {"name": "Oversized hoodie", "slot": "top", "price": 120, "dye": 9}, "short_sweater": {"name": "Short sweater", "slot": "top", "price": 100, "dye": 16},
	"sailor_top": {"name": "Sailor top", "slot": "top", "price": 110, "dye": 13}, "raincoat": {"name": "Raincoat", "slot": "top", "price": 100, "dye": 10},
	"overalls": {"name": "Overalls", "slot": "top", "price": 100, "dye": 13}, "cafe_apron": {"name": "Cafe apron", "slot": "top", "price": 140, "dye": 6},
	"fish_sweater": {"name": "Fish sweater", "slot": "top", "trophy": "hundred", "dye": 14}, "suit": {"name": "Suit", "slot": "top", "trophy": "all_kinds", "dye": 6},

	"shorts": {"name": "Shorts", "slot": "bottom", "dye": 12}, "swim_trunks": {"name": "Swim trunks", "slot": "bottom", "price": 30, "dye": 1},
	"jeans": {"name": "Jeans", "slot": "bottom", "price": 50, "dye": 13}, "cargo_pants": {"name": "Cargo pants", "slot": "bottom", "price": 60, "dye": 3},
	"pleated_skirt": {"name": "Pleated skirt", "slot": "bottom", "price": 80, "dye": 6}, "plaid_skirt": {"name": "Plaid skirt", "slot": "bottom", "price": 90, "dye": 17},
	"long_skirt": {"name": "Long skirt", "slot": "bottom", "price": 80, "dye": 14}, "tutu": {"name": "Tutu", "slot": "bottom", "price": 100, "dye": 9},

	"arm_warmers": {"name": "Arm warmers", "slot": "hands", "price": 50, "dye": 6}, "mittens": {"name": "Mittens", "slot": "hands", "price": 30, "dye": 1},
	"paw_gloves": {"name": "Paw gloves", "slot": "hands", "price": 70, "dye": 9}, "wrist_bow": {"name": "Wrist bows", "slot": "hands", "price": 40, "dye": 27},
	"work_gloves": {"name": "Work gloves", "slot": "hands", "price": 30, "dye": 10}, "bracelets": {"name": "Friendship bracelets", "slot": "hands", "trophy": "friend", "dye": 24},

	"sneakers": {"name": "Sneakers", "slot": "feet", "price": 50, "dye": 7}, "boots": {"name": "Boots", "slot": "feet", "price": 40, "dye": 12},
	"rain_boots": {"name": "Rain boots", "slot": "feet", "price": 50, "dye": 10}, "slippers": {"name": "Bunny slippers", "slot": "feet", "price": 40, "dye": 9},
	"knee_socks": {"name": "Knee socks", "slot": "feet", "price": 50, "dye": 7}, "long_socks": {"name": "Long striped socks", "slot": "feet", "price": 70, "dye": 9},
	"leg_warmers": {"name": "Leg warmers", "slot": "feet", "price": 60, "dye": 4},

	"backpack": {"name": "Backpack", "slot": "back", "price": 60, "dye": 12}, "cape": {"name": "Cape", "slot": "back", "price": 100, "dye": 17},
	"fish_bag": {"name": "Fish on your back", "slot": "back", "trophy": "big_one", "dye": 2}, "leaf_wings": {"name": "Leaf wings", "slot": "back", "trophy": "gardener", "dye": 3},
	"moth_wings": {"name": "Moth wings", "slot": "back", "trophy": "twains", "dye": 5}, "light_wings": {"name": "Wings of light", "slot": "back", "trophy": "lens", "dye": 2},
}

## What you do for the special ones. `count` says what is counted, see Save.tally:
## "caught" any fish, "caught:ID" one kind, "kinds" different kinds, "sold" money earned,
## "money" held at once, "depth" deepest dive in metres, "days" slept or lived through,
## "planted", "castle" shapes of sand, "friend" a manta or turtle that came along,
## "kilos" heaviest fish, "lens" pieces of the lens.
static var TROPHIES := {
	"first_ten": {"name": "Ten fish", "about": "Catch 10 fish", "count": "caught", "goal": 10},
	"hundred": {"name": "A hundred fish", "about": "Catch 100 fish", "count": "caught", "goal": 100},
	"grumpy": {"name": "Ten Grumpfish", "about": "Catch 10 Grumpfish", "count": "caught:grumpfish", "goal": 10},
	"nightblooms": {"name": "Five Nightblooms", "about": "Catch 5 Nightblooms", "count": "caught:nightbloom", "goal": 5},
	"twains": {"name": "Twelve Twains", "about": "Catch 12 Twains", "count": "caught:twain", "goal": 12},
	"gobs": {"name": "Five Lantern Gobs", "about": "Catch 5 Lantern Gobs", "count": "caught:lantern_gob", "goal": 5},
	"echo": {"name": "First Echo", "about": "Catch an Echo", "count": "caught:echo", "goal": 1},
	"all_kinds": {"name": "Every kind of fish", "about": "Catch every kind of fish", "count": "kinds", "goal": 13},
	"big_one": {"name": "A fish of 40 kg", "about": "Catch a fish of 40 kg", "count": "kilos", "goal": 40},
	"seller": {"name": "$1000 of fish", "about": "Sell fish for $1000", "count": "sold", "goal": 1000},
	"rich": {"name": "$2000 at once", "about": "Have $2000 at once", "count": "money", "goal": 2000},
	"deep": {"name": "100 m down", "about": "Dive to 100 m", "count": "depth", "goal": 100},
	"ten_days": {"name": "Ten mornings", "about": "See ten mornings", "count": "days", "goal": 10},
	"giant_grower": {"name": "A giant pumpkin", "about": "Chop a giant pumpkin", "count": "giant_pumpkin", "goal": 1},
	"flower_cross": {"name": "A new flower", "about": "Pick a flower your garden crossed", "count": "garden_cross", "goal": 1},
	"gardener": {"name": "Fifteen planted", "about": "Plant 15 trees or crops", "count": "planted", "goal": 15},
	"castles": {"name": "A big sand castle", "about": "Build with 150 pieces of sand", "count": "castle", "goal": 150},
	"friend": {"name": "A friend in the sea", "about": "Make friends with a manta or turtle", "count": "friend", "goal": 1},
	"lens": {"name": "All four lens pieces", "about": "Find all four lens pieces", "count": "lens", "goal": 4},
}


static func _static_init() -> void:
	CLOTHES.merge(FindData.CLOTHES)
	TROPHIES.merge(FindData.TROPHIES)
	NeighbourPeople.add_clothes(CLOTHES)
	BeeWear.dress_up(CLOTHES, TROPHIES)
	CLOTHES.merge(CoupleThings.CLOTHES)
	CLOTHES.merge(Legends.CLOTHES)
	TROPHIES.merge(Legends.TROPHIES)


static func color(i: int) -> Color:
	return COLORS[posmod(i, COLORS.size())]


static func plain() -> Dictionary:
	var look := of_animal("otter")
	look.wear = {"neck": ["scarf", 10]}
	return look


## An animal as it comes, without clothes.
static func of_animal(id: String) -> Dictionary:
	var look := {"animal": id, "eyes": 6, "voice": 0, "song": {}, "wear": {}}
	for key: String in PAINTS:
		if key != "eyes":
			look[key] = ANIMALS[id][key]
	for key: String in SHAPES:
		look[key] = SHAPES[key].keys()[0]
	if id in ["cat", "otter", "cheetah", "rabbit"]:
		look.cheeks = "both"
	if id == "human":
		look.mouth = "smile"
	return look


static func rewards(trophy: String) -> PackedStringArray:
	var ids := PackedStringArray()
	for id: String in CLOTHES:
		if CLOTHES[id].get("trophy", "") == trophy:
			ids.append(id)
	return ids


static func _color_index(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value))


## Makes a proper look out of whatever came over the network or out of a file.
static func tidy(raw: Variant) -> Dictionary:
	var out := plain()
	if raw is not Dictionary:
		return out
	if raw.get("animal") is String and ANIMALS.has(raw.animal):
		out = of_animal(raw.animal)
		out.wear = plain().wear
	for key: String in PAINTS:
		if _color_index(raw.get(key)):
			out[key] = int(clampf(raw[key], 0, COLORS.size() - 1))
	for key: String in SHAPES:
		if raw.get(key) is String and SHAPES[key].has(raw[key]):
			out[key] = raw[key]
	if _color_index(raw.get("voice")):
		out.voice = int(clampf(raw.voice, -3, 3))      # lower or higher than others of its kind
	out.song = Sing.tidy(raw.get("song"))              # empty: talks like its animal
	if raw.get("wear") is Dictionary:
		out.wear = {}
		for slot: String in SLOTS:
			var worn: Variant = raw.wear.get(slot)
			if worn is Array and worn.size() == 2 and worn[0] is String and CLOTHES.has(worn[0]) and CLOTHES[worn[0]].slot == slot and _color_index(worn[1]):
				out.wear[slot] = [worn[0], int(clampf(worn[1], 0, COLORS.size() - 1))]
	return out
