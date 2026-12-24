class_name GearSteps
## Each row is the starting value, followed by value, price and sometimes parts.

const GROUPS := ["Tackle", "Diving", "Life"]
const LIST := {
	"line": ["Tackle", "Line length", "%d m of depth", [[15], [35, 80], [65, 320], [83, 900], [95, 1800]]],
	"strength": ["Tackle", "Line strength", "%d%% line hold", [[100], [116, 160], [135, 440, {"copper": 2}], [155, 1080, {"crystal": 2}], [178, 2550, {"crystal": 5}]]],
	"reel": ["Tackle", "Reel", "%d%% winding speed", [[100], [115, 220], [132, 620, {"gear": 1}], [150, 1450, {"gear": 3}], [170, 3300, {"circuit": 1}]]],
	"hook": ["Tackle", "Hook", "%d%% bite window", [[100], [120, 120], [145, 380, {"copper": 2}], [175, 960, {"crystal": 2}]]],
	"sinker": ["Tackle", "Sinker", "%d m/s down", [[7], [10, 100], [14, 300, {"copper": 1}], [19, 820, {"copper": 4}]]],
	"drag": ["Tackle", "Drag", "%d%% shock softened", [[0], [16, 200], [29, 570, {"gear": 1}], [42, 1370, {"circuit": 1}]]],
	"net": ["Tackle", "Landing net", "%0.1f m scoop", [[3.2], [3.8, 140], [4.5, 450, {"fibre": 8}], [5.2, 1150, {"copper": 3}]]],
	"box": ["Tackle", "Tackle box", "%d fish", [[24], [36, 145], [54, 390, {"plank": 5}], [76, 1020, {"copper": 3}], [105, 2350, {"gear": 4}]]],
	"tank": ["Diving", "Air tank", "%d s of air", [[40], [80, 100], [140, 380], [175, 840, {"copper": 3}], [215, 1520, {"gear": 2}], [260, 2700, {"crystal": 3}], [315, 4600, {"circuit": 2}]]],
	"fins": ["Diving", "Flippers", "%d%% swim speed", [[100], [120, 60], [136, 460, {"fibre": 5}], [154, 1180, {"copper": 4}]]],
	"suit": ["Diving", "Dive suit", "%d%% cold blocked", [[0], [40, 185, {"fibre": 4}], [72, 560, {"rope": 3}], [100, 1450, {"crystal": 3}]]],
	"lamp": ["Diving", "Hand lamp", "%d m lit, wider beam", [[34], [42, 175, {"glass": 2}], [52, 530, {"crystal": 1}], [65, 1420, {"circuit": 1}]]],
	"dive_bag": ["Diving", "Foraging net", "%d glow bait per dive", [[4], [7, 95, {"fibre": 3}], [10, 290, {"rope": 3}], [15, 730, {"copper": 2}]]],
	"pack": ["Life", "Pack", "%d pack slots", [[18], [22, 40], [26, 360, {"fibre": 6}], [32, 940, {"rope": 5}], [40, 2280, {"crystal": 2}]]],
	"can": ["Life", "Watering can", "%d pours", [[8], [12, 85], [17, 245, {"copper": 2}], [24, 695, {"gear": 1}]]],
	"axe": ["Life", "Axe", "%d cuts per swing", [[1], [2, 50, {"copper": 3}], [3, 680, {"crystal": 3}]]],
	"pick": ["Life", "Pickaxe", "%d strikes per swing", [[1], [2, 50, {"copper": 4}], [3, 760, {"crystal": 4}]]],
	"boots": ["Life", "Boots", "%d%% walking speed", [[100], [106, 100], [112, 335, {"rope": 2}], [119, 880, {"fibre": 8}]]],
}
const OLD_TOOLS := {"fins": ["flippers", 1], "pack": ["big_pack", 2], "axe": ["copper_axe", 1], "pick": ["copper_pick", 1]}
const TOOL_NAMES := {"axe": ["axe", "copper_axe", "crystal_axe"], "pick": ["pick", "copper_pick", "crystal_pick"]}

const FIELDS := ["gear_deal"]
## Until 0.14.0 a line had nine steps and some first steps cost more. Old line step -> the one
## that reaches as far now, and what comes back, the parts counted in money.
const OLD_LINE := [[0, 0], [1, 0], [2, 0], [3, 0], [3, 890], [4, 850], [4, 3580], [4, 7600], [4, 13530]]
const OLD_FIRST := {"fins": 70, "pack": 100, "axe": 85, "pick": 95}
## Ideas that sold the same as a first step: what they cost, and the steps.
const OLD_IDEAS := {"flippers": [60, ["fins"]], "copper_tools": [50, ["axe", "pick"]]}


## Once for each pack: the shorter line ladder, and back what was paid more. `deal` remembers
## it: {now, back: what the next world still has to tell, ideas: the ones settled}.
static func settle(save: Node, data: Dictionary) -> void:
	var deal: Dictionary = data.gear_deal if data.get("gear_deal") is Dictionary else {}
	var told: Variant = deal.get("back", 0)
	save.gear_deal = {"now": 1, "back": int(told) if told is int or told is float else 0, "ideas": []}
	if deal.get("ideas") is Array:
		save.gear_deal.ideas = deal.ideas.filter(func(id: Variant) -> bool: return OLD_IDEAS.has(id))
	if not deal.is_empty():
		return
	var row: Array = OLD_LINE[clampi(int(clampf(float(save.line_level), 0, 99)), 0, OLD_LINE.size() - 1)]
	var back: int = row[1]
	save.line_level = row[0]
	for id: String in OLD_FIRST:
		var level: Variant = save.gear.get(id, 0)
		if (level is int or level is float) and level >= 1:
			back += OLD_FIRST[id]
	save.money += back
	save.gear_deal.back += back


## A world whose friends bought one of the old ideas: whoever never made the tool gets that back.
static func settle_ideas(save: Node, known: Array) -> void:
	for id: String in OLD_IDEAS:
		if id not in known or id in save.gear_deal.ideas:
			continue
		save.gear_deal.ideas.append(id)
		if OLD_IDEAS[id][1].any(func(gear: String) -> bool: return save.gear_level(gear) == 0):
			save.money += OLD_IDEAS[id][0]
			save.gear_deal.back += OLD_IDEAS[id][0]
		save.touch()


static func steps(id: String) -> Array:
	return LIST[id][3]


static func limit(id: String, level: int) -> int:
	return clampi(level, 0, steps(id).size() - 1)


static func value(id: String, level: int) -> float:
	return steps(id)[limit(id, level)][0]


static func parts(step: Array) -> Dictionary:
	return step[2] if step.size() > 2 else {}


static func tidy(data: Dictionary) -> Dictionary:
	var out := {}
	for id: String in LIST:
		var level: Variant = data.get(id)
		if (level is float or level is int) and is_finite(float(level)):
			out[id] = limit(id, int(clampf(level, 0, steps(id).size() - 1)))
	return out
