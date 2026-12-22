class_name FindData
## Stable item names let charts travel through any existing inventory.

const FIELDS := ["finds_pages", "finds_delivered", "finds_parcels", "finds_payment"]
const PAPER := "sea_chart_"
const FOUR := "quarter_chart_"
const GLASS := ["foam", "fern", "honey", "rose", "lilac", "blue"]
const GLASS_TONES := [Color("b2eadb"), Color("7fcb80"), Color("f7c56f"), Color("ef9b9d"), Color("bb9add"), Color("71bbdf")]
const ITEMS := {
	"crab_pot": {"name": "Crab pot", "hold": true, "about": "Bait it and lower it into the sea"},
	"drift_net": {"name": "Drift net", "hold": true, "about": "Stretch between two buoys in the sea"},
	"mermaid_purse": {"name": "Mermaid's purse", "about": "A little egg case washed in by the tide"},
	"driftwood": {"name": "Driftwood", "about": "Sanded smooth by the sea"},
	"sea_boot": {"name": "Old boot", "about": "It kept one foot dry"},
	"charm_compass": {"name": "Brass compass charm", "charm": "compass", "about": "The needle still points home"},
}
const IDEAS := {
	"crab_pots": {"name": "Crab pots", "about": "Bait a pot and lower it for crabs, shrimps and mussels", "price": 55, "branch": "Sea", "card": Vector2i(0, 1), "recipes": ["crab_pot"]},
	"drift_nets": {"name": "Drift nets", "about": "A net between two buoys that catches small fish for you", "price": 160, "branch": "Sea", "card": Vector2i(1, 1), "needs": "crab_pots", "recipes": ["drift_net"]},
}
const KITS := ["crab_pot", "drift_net"]
const RECIPES := [
	{"at": "workbench", "gives": "crab_pot", "cost": {"wood": 3, "fibre": 4, "rope": 2}},
	{"at": "workbench", "gives": "drift_net", "cost": {"fibre": 8, "rope": 3, "wood": 2}},
]
const PIECES := {
	"sea_glass_lamp": {"name": "Sea glass lamp", "tab": "Home", "slot": "free", "cost": {"driftwood": 2, "copper": 1, "sea_glass_foam": 1, "sea_glass_fern": 1, "sea_glass_honey": 1, "sea_glass_rose": 1, "sea_glass_lilac": 1, "sea_glass_blue": 1}, "size": Vector3(0.56, 0.86, 0.56), "small": true, "light": {"height": 0.58, "color": "ffd6a0", "reach": 7.0, "energy": 1.25}},
	"sea_glass_chime": {"name": "Sea glass chime", "tab": "Home", "slot": "free", "cost": {"driftwood": 1, "fibre": 2, "sea_glass_foam": 1, "sea_glass_fern": 1, "sea_glass_honey": 1, "sea_glass_rose": 1, "sea_glass_lilac": 1, "sea_glass_blue": 1}, "size": Vector3(0.66, 1.22, 0.66)},
	"tide_stool": {"name": "Tide stool", "tab": "Home", "slot": "free", "cost": {"driftwood": 3, "rope": 1}, "size": Vector3(0.75, 0.55, 0.75), "seat": 0.51},
	"shell_table": {"name": "Shell table", "tab": "Home", "slot": "free", "cost": {"driftwood": 4, "mermaid_purse": 1}, "size": Vector3(1.3, 0.82, 0.9)},
}
const PLANS := ["tide_stool", "shell_table"]
const CLOTHES := {
	"pilot_kerchief": {"name": "Pilot's kerchief", "slot": "neck", "trophy": "sea_pilot", "dye": 13},
	"tide_cap": {"name": "Tide cap", "slot": "hat", "trophy": "sea_tailor", "dye": 4},
}
const TROPHIES := {
	"sea_pilot": {"name": "A fair tide", "about": "Find a pilot's kerchief", "count": "sea_pilot", "goal": 1},
	"sea_tailor": {"name": "A cap for the crossing", "about": "Find a tide cap", "count": "sea_tailor", "goal": 1},
}
const PAGES := [
	["The spare spoon", "I packed one shirt, two charts and seven spoons. A sailor who forgets a shirt is chilly. A sailor who forgets a spoon has to eat porridge with a chart."],
	["The pier", "A gull inspected my cargo at Home Island. It passed the biscuits and condemned the bag. I am negotiating for the bag."],
	["A little wind", "At Threadwind I tied a ribbon to the mast to see the wind. The ribbon pointed home all morning. I can't blame it."],
	["Bank holiday", "On Kettle Bank the kettle took so long to sing that I whistled for it. Somebody in the next garden whistled back. We were both a little flat."],
	["The lantern", "I left the lamp on at Wickwater. From out in the lagoon it looked like somebody was waiting up for me. I rowed closer and waited up with it."],
	["A dry cap", "Velvet Brim shelters you from most weather. A mushroom tipped its collected rain into my cap. The weather here is very patient."],
	["The repair", "My coat caught on the jetty at Bobbin Hill. A kindly hand sewed up the tear. I can still get my finger through the hole, which I have decided is a pocket."],
	["A borrowed bell", "Under the island I heard my name in three voices. It was me, me a little later, and a drip. I told the drip it had a fine voice."],
	["Supper alone", "A crab joined me on the wreck. I set out the spare spoon. It chose my biscuit, then walked away sideways so we wouldn't have to make eye contact."],
	["The four pieces", "I tore my last chart in four so no one had to carry the whole secret. The lighthouse on the top edge tells you which way is up. The ink crosses in the middle."],
	["Somewhere dry", "I buried the big chest where sand stays warm after sundown. There is room in it for someone else's lucky thing. I left the best spoon in the corner."],
	["Home again", "If you are reading this, I hope you had company on the way. If you didn't, put a light in the window. It makes two journeys feel a little like one.  Iona"],
]


static func items() -> Dictionary:
	var out := ITEMS.duplicate(true)
	for i in FindSites.COUNT:
		out[chart(i)] = {"name": "Sea chart %02d" % (i + 1), "hold": true, "about": "Hold to read, then dig with the bucket"}
	for i in 4:
		out[FOUR + str(i)] = {"name": "Iona's chart %d of 4" % (i + 1), "hold": true, "about": "Four scraps make one chart"}
	for color: String in GLASS:
		out["sea_glass_" + color] = {"name": "%s sea glass" % color.capitalize(), "about": "One of six colours"}
	return out


static func chart(index: int) -> String:
	return PAPER + str(index)


static func map_index(item: String) -> int:
	if not item.begins_with(PAPER):
		return -1
	var digits := item.trim_prefix(PAPER)
	if not digits.is_valid_int() or digits.length() > 2:
		return -1
	var index := digits.to_int()
	return index if index >= 0 and index < FindSites.COUNT and digits == str(index) else -1


static func quarter(item: String) -> int:
	if not item.begins_with(FOUR) or item.length() != FOUR.length() + 1:
		return -1
	var digit := item.unicode_at(FOUR.length())
	return digit - 48 if digit >= 48 and digit <= 51 else -1


static func is_chart(item: String) -> bool:
	return map_index(item) >= 0 or quarter(item) >= 0


static func is_small_fish(species: int, weight: float) -> bool:
	if not is_finite(weight) or species < 0 or species >= FishDB.LIST.size():
		return false
	var fish: Dictionary = FishDB.LIST[species]
	return (
		fish.id in ["sprat", "lampion"]
		and weight >= fish.weight.x - 0.00001 and weight <= minf(0.5, fish.weight.y)
		and float(fish.length) * FishDB.scale_of(species, weight) < 0.95
	)


static func fill_letters(col: VBoxContainer) -> void:
	if Save.finds_pages.is_empty():
		return
	col.add_child(UiKit.label("Iona's voyage  %d / 12" % Save.finds_pages.size(), 27, UiKit.INK, false))
	for i in PAGES.size():
		if not Save.finds_pages.has(str(i)):
			continue
		var paper := PanelContainer.new()
		paper.add_theme_stylebox_override("panel", UiKit.box(Color("ecdfbc"), Color("ceb991"), 10))
		col.add_child(paper)
		var page: Array = PAGES[i]
		var words := UiKit.label("%d. %s\n%s" % [i + 1, page[0], page[1]], 21, UiKit.INK, false)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		paper.add_child(words)
