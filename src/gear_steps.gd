class_name GearSteps
## Each row is the starting value, followed by value, price and sometimes parts.

const GROUPS := ["Tackle", "Diving", "Life"]
const LIST := {
	"line": ["Tackle", "Line length", "%d m of depth", [[15], [35, 80], [65, 320], [74, 680, {"copper": 2}], [83, 1100], [92, 1750, {"gear": 2}], [101, 2700, {"crystal": 2}], [110, 4000, {"gear": 4}], [120, 5900, {"circuit": 2}]]],
	"strength": ["Tackle", "Line strength", "%d%% line hold", [[100], [116, 160], [135, 440, {"copper": 2}], [155, 1080, {"crystal": 2}], [178, 2550, {"crystal": 5}]]],
	"reel": ["Tackle", "Reel", "%d%% winding speed", [[100], [115, 220], [132, 620, {"gear": 1}], [150, 1450, {"gear": 3}], [170, 3300, {"circuit": 1}]]],
	"hook": ["Tackle", "Hook", "%d%% bite window", [[100], [120, 120], [145, 380, {"copper": 2}], [175, 960, {"crystal": 2}]]],
	"sinker": ["Tackle", "Sinker", "%d m/s down", [[7], [10, 100], [14, 300, {"copper": 1}], [19, 820, {"copper": 4}]]],
	"drag": ["Tackle", "Drag", "%d%% shock softened", [[0], [16, 200], [29, 570, {"gear": 1}], [42, 1370, {"circuit": 1}]]],
	"net": ["Tackle", "Landing net", "%0.1f m scoop", [[3.2], [3.8, 140], [4.5, 450, {"fibre": 8}], [5.2, 1150, {"copper": 3}]]],
	"box": ["Tackle", "Tackle box", "%d fish", [[24], [36, 145], [54, 390, {"plank": 5}], [76, 1020, {"copper": 3}], [105, 2350, {"gear": 4}]]],
	"tank": ["Diving", "Air tank", "%d s of air", [[40], [80, 100], [140, 380], [175, 840, {"copper": 3}], [215, 1520, {"gear": 2}], [260, 2700, {"crystal": 3}], [315, 4600, {"circuit": 2}]]],
	"fins": ["Diving", "Flippers", "%d%% swim speed", [[100], [120, 130], [136, 460, {"fibre": 5}], [154, 1180, {"copper": 4}]]],
	"suit": ["Diving", "Dive suit", "%d%% cold blocked", [[0], [40, 185, {"fibre": 4}], [72, 560, {"rope": 3}], [100, 1450, {"crystal": 3}]]],
	"lamp": ["Diving", "Hand lamp", "%d m lit, wider beam", [[34], [42, 175, {"glass": 2}], [52, 530, {"crystal": 1}], [65, 1420, {"circuit": 1}]]],
	"dive_bag": ["Diving", "Foraging net", "%d glow bait per dive", [[4], [7, 95, {"fibre": 3}], [10, 290, {"rope": 3}], [15, 730, {"copper": 2}]]],
	"pack": ["Life", "Pack", "%d pack slots", [[18], [22, 140], [26, 360, {"fibre": 6}], [32, 940, {"rope": 5}], [40, 2280, {"crystal": 2}]]],
	"can": ["Life", "Watering can", "%d pours", [[8], [12, 85], [17, 245, {"copper": 2}], [24, 695, {"gear": 1}]]],
	"axe": ["Life", "Axe", "%d cuts per swing", [[1], [2, 135, {"copper": 3}], [3, 680, {"crystal": 3}]]],
	"pick": ["Life", "Pickaxe", "%d strikes per swing", [[1], [2, 145, {"copper": 4}], [3, 760, {"crystal": 4}]]],
	"boots": ["Life", "Boots", "%d%% walking speed", [[100], [106, 100], [112, 335, {"rope": 2}], [119, 880, {"fibre": 8}]]],
}
const OLD_TOOLS := {"fins": ["flippers", 1], "pack": ["big_pack", 2], "axe": ["copper_axe", 1], "pick": ["copper_pick", 1]}
const TOOL_NAMES := {"axe": ["axe", "copper_axe", "crystal_axe"], "pick": ["pick", "copper_pick", "crystal_pick"]}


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
