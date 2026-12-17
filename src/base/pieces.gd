class_name Pieces
## Everything you can build, and what it looks like.
##
## The grid is the same everywhere: cells are 3 m square, storeys 2.5 m tall, and
## storey 0 is the height of the pier deck. Slots in a cell:
##   plane   the floor of the cell          (floor, hatch)
##   volume  the space above that floor     (stairs, roof, pod)
##   edge    one side of the cell           (walls, windows, doors, rails)
##   free    stands anywhere on a surface   (stations and furniture)

const CELL := 3.0
const LEVEL := 2.5
const DATUM := 1.3
const STAIR_RUN := 2.2            # leaves room to stand at the foot inside the cell
const ROOF_RISE := 1.05
const HOLE := 0.72               # half-width of the hole in a hatch
const DIRS: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]

## size is the footprint of free pieces: width, height, depth.
static var LIST := {
	"floor": {"name": "Floor", "tab": "Structure", "slot": "plane", "cost": {"plank": 3}},
	"wall": {"name": "Wall", "tab": "Structure", "slot": "edge", "cost": {"plank": 3}},
	"window": {"name": "Window", "tab": "Structure", "slot": "edge", "cost": {"plank": 2, "glass": 1}},
	"door": {"name": "Door", "tab": "Structure", "slot": "edge", "cost": {"plank": 4}},
	"rail": {"name": "Rail", "tab": "Structure", "slot": "edge", "cost": {"plank": 1}},
	"stairs": {"name": "Stairs", "tab": "Structure", "slot": "volume", "cost": {"plank": 4}},
	"roof": {"name": "Roof", "tab": "Structure", "slot": "volume", "cost": {"plank": 3}},
	"hatch": {"name": "Hatch", "tab": "Structure", "slot": "plane", "cost": {"plank": 3, "rope": 1}, "about": "A way down: to a room, the ground or the sea"},
	"pod": {"name": "Pod", "tab": "Structure", "slot": "volume", "cost": {"copper": 2, "glass": 3}, "about": "A dry room under water. Pods side by side open up to each other"},
	"boat_dock": {"name": "Boat dock", "tab": "Docks", "slot": "volume", "cost": {"plank": 10, "rope": 4}, "about": "Build and tie up the Acorn, a sailing boat. Goes on the water beside a floor or the pier"},
	"boathouse": {"name": "Submarine dock", "tab": "Docks", "slot": "volume", "cost": {"plank": 16, "rope": 6, "copper": 5, "gear": 2}, "about": "Build and lift the Walnut, a submarine. Goes on the water beside a floor or the pier"},
	"walnut_pool": {"name": "Submarine pool", "tab": "Docks", "slot": "plane", "cost": {"plank": 12, "copper": 8, "rope": 4, "gear": 2}, "about": "The Walnut comes up inside your base. Replaces the floor of a pod with water under it"},
	"dug": {"name": "Dug room", "tab": "Structure", "slot": "volume", "cost": {"plank": 3}, "about": "Cut into solid rock with a pickaxe. Opens by itself into caves, pods, other rooms and open air"},
	"workbench": {"name": "Workbench", "tab": "Work", "slot": "free", "cost": {"wood": 6}, "size": Vector3(1.8, 1.0, 0.8), "station": true, "dry": true, "about": "Planks and better tools"},
	"campfire": {"name": "Campfire", "tab": "Work", "slot": "free", "cost": {"wood": 3, "stone": 4}, "size": Vector3(1.0, 0.6, 1.0), "station": true, "dry": true, "about": "Cooks fish and crops"},
	"kiln": {"name": "Kiln", "tab": "Work", "slot": "free", "cost": {"stone": 12}, "size": Vector3(1.4, 1.9, 1.4), "station": true, "dry": true, "about": "Melts copper and glass"},
	"sunfurnace": {"name": "Sun furnace", "tab": "Work", "slot": "free", "cost": {"plank": 4, "copper": 3, "glass": 3}, "size": Vector3(1.6, 2.6, 1.6), "station": true, "dry": true, "sun": true, "about": "Melts sand and ore with nothing but sunlight. Needs open sky"},
	"sawbench": {"name": "Saw bench", "tab": "Work", "slot": "free", "cost": {"plank": 6, "stone": 4, "copper": 2}, "size": Vector3(2.0, 1.0, 1.0), "station": true, "dry": true, "about": "Three planks from every log"},
	"chest": {"name": "Chest", "tab": "Work", "slot": "free", "cost": {"plank": 5}, "size": Vector3(1.1, 0.8, 0.7), "store": true, "about": "Building and crafting nearby uses what's inside"},
	"trap": {"name": "Fish trap", "tab": "Work", "slot": "free", "cost": {"plank": 4, "rope": 2}, "size": Vector3(1.2, 0.8, 1.2), "wet": true, "about": "Set it on the sea floor. Deeper gets better fish"},
	"planter": {"name": "Planter", "tab": "Garden", "slot": "free", "cost": {"plank": 4}, "size": Vector3(1.8, 0.5, 1.0), "about": "Grows food on land and glow bait under water"},
	"barrel": {"name": "Rain barrel", "tab": "Garden", "slot": "free", "cost": {"plank": 5, "rope": 1}, "size": Vector3(0.9, 1.1, 0.9), "dry": true, "about": "Catches up to 20 fills of fresh water when it rains"},
	"water_tank": {"name": "Water tank", "tab": "Garden", "slot": "free", "cost": {"plank": 12, "copper": 3, "glass": 1, "rope": 2}, "size": Vector3(1.28, 1.62, 1.44), "dry": true, "about": "Holds 80 fills. Nearby stills and filters fill it through a hose"},
	"sun_still": {"name": "Sun still", "tab": "Garden", "slot": "free", "cost": {"plank": 3, "sand": 2, "glass": 1}, "size": Vector3(1.77, 0.80, 1.14), "dry": true, "about": "Pour in sea water and leave it in the sun. Its jar catches rain too"},
	"kettle_still": {"name": "Kettle still", "tab": "Garden", "slot": "free", "cost": {"plank": 4, "copper": 7, "stone": 4, "glass": 2}, "size": Vector3(1.67, 1.49, 1.13), "dry": true, "about": "Boils sea water over a wood fire and leaves sea salt"},
	"water_filter": {"name": "Water filter", "tab": "Garden", "slot": "free", "cost": {"plank": 8, "glass": 5, "copper": 9, "gear": 3, "rope": 2}, "size": Vector3(1.42, 1.83, 1.06), "about": "Pumps sea water with sparks. Add sand, charcoal and fibre when the filling wears out"},
	"bed": {"name": "Bed", "tab": "Home", "slot": "free", "cost": {"plank": 5, "fibre": 8}, "size": Vector3(1.2, 0.8, 2.2), "dry": true, "about": "Sleep through the night. You wake up here from now on"},
	"lamp": {"name": "Lamp", "tab": "Home", "slot": "free", "cost": {"wood": 1, "fibre": 1}, "size": Vector3(0.4, 1.6, 0.4)},
	"crystal_lamp": {"name": "Crystal lamp", "tab": "Home", "slot": "free", "cost": {"crystal": 2, "copper": 1}, "size": Vector3(0.5, 1.3, 0.5), "about": "Bright enough for crops to grow underground"},
	"table": {"name": "Table", "tab": "Home", "slot": "free", "cost": {"plank": 3}, "size": Vector3(1.5, 0.8, 1.0)},
	"stool": {"name": "Stool", "tab": "Home", "slot": "free", "cost": {"plank": 1}, "size": Vector3(0.5, 0.5, 0.5), "seat": 0.48},
	"turbine": {"name": "Wind turbine", "tab": "Workshop", "slot": "free", "cost": {"plank": 6, "gear": 2, "copper": 2}, "size": Vector3(0.9, 4.2, 0.9), "dry": true, "about": "Makes sparks when the wind blows"},
	"solder_bench": {"name": "Electronics bench", "tab": "Workshop", "slot": "free", "cost": {"plank": 5, "copper": 2, "glass": 1}, "size": Vector3(1.7, 1.4, 0.75), "station": true, "dry": true, "about": "Circuit boards for the bigger machines"},
	"winder": {"name": "Filament winder", "tab": "Workshop", "slot": "free", "cost": {"plank": 4, "copper": 2, "gear": 2}, "size": Vector3(1.3, 1.4, 0.7), "station": true, "power": true, "dry": true, "about": "Turns plant fibre into filament for the printer"},
	"printer": {"name": "3D printer", "tab": "Workshop", "slot": "free", "cost": {"copper": 3, "gear": 3, "circuit": 2, "glass": 1}, "size": Vector3(1.1, 1.9, 0.8), "station": true, "power": true, "dry": true, "about": "Pots, vases, lamps, figurines of your fish"},
	"cnc": {"name": "CNC router", "tab": "Workshop", "slot": "free", "cost": {"plank": 6, "copper": 4, "gear": 4, "circuit": 2}, "size": Vector3(2.1, 1.5, 1.5), "station": true, "power": true, "dry": true, "about": "Carves furniture, signs and fences. Cuts gears"},
	"lathe": {"name": "Lathe", "tab": "Workshop", "slot": "free", "cost": {"plank": 4, "copper": 3, "gear": 2}, "size": Vector3(1.9, 1.3, 0.7), "station": true, "power": true, "dry": true, "about": "Candlesticks, a rocking chair, a better rod"},
	"sewing": {"name": "Sewing table", "tab": "Workshop", "slot": "free", "cost": {"plank": 4, "copper": 1, "gear": 1}, "size": Vector3(1.4, 1.3, 0.7), "station": true, "dry": true, "about": "Rugs, bunting and soft things"},
	"parts_shelf": {"name": "Parts shelf", "tab": "Workshop", "slot": "free", "cost": {"plank": 8}, "size": Vector3(1.6, 1.9, 0.5), "store": true, "about": "A chest in little coloured drawers"},
	"tool_wall": {"name": "Tool wall", "tab": "Workshop", "slot": "free", "cost": {"plank": 3, "copper": 1}, "size": Vector3(1.9, 2.0, 0.2), "dry": true},
	"work_light": {"name": "Work light", "tab": "Workshop", "slot": "free", "cost": {"copper": 2, "glass": 1}, "size": Vector3(0.8, 2.1, 0.8)},
	"sprinkler": {"name": "Sprinkler", "tab": "Garden", "slot": "free", "cost": {"copper": 2, "gear": 1, "rope": 1}, "size": Vector3(0.4, 0.7, 0.4), "about": "Waters planters within 4.5 m from a fresh water source within 9 m"},
	"flower_bed": {"name": "Flower bed", "tab": "Garden", "slot": "free", "cost": {"stone": 4, "daisy": 1, "poppy": 1, "tulip": 1}, "size": Vector3(2.7, 0.6, 1.4), "dry": true},
	"arch": {"name": "Flower arch", "tab": "Garden", "slot": "edge", "cost": {"plank": 4, "tulip": 2, "daisy": 2}},
	"pot": {"name": "Flower pot", "slot": "free", "cost": {"pot": 1}, "size": Vector3(0.4, 0.6, 0.4), "small": true},
	"tree_palm": {"name": "Palm sapling", "slot": "free", "cost": {"sapling_palm": 1}, "size": Vector3(0.6, 0.6, 0.6), "small": true},
	"tree_pine": {"name": "Pine sapling", "slot": "free", "cost": {"sapling_pine": 1}, "size": Vector3(0.6, 0.6, 0.6), "small": true},
	"vase": {"name": "Vase", "slot": "free", "cost": {"vase": 1}, "size": Vector3(0.3, 0.6, 0.3), "small": true},
	"moon_lamp": {"name": "Moon lamp", "slot": "free", "cost": {"moon_lamp": 1}, "size": Vector3(0.5, 0.7, 0.5), "small": true},
	"tugboat": {"name": "Little tugboat", "slot": "free", "cost": {"tugboat": 1}, "size": Vector3(0.3, 0.4, 0.5), "small": true},
	"figurine": {"name": "Fish figurine", "slot": "free", "cost": {"figurine": 1}, "size": Vector3(0.4, 0.5, 0.4), "small": true},
	"candle": {"name": "Candlestick", "slot": "free", "cost": {"candle": 1}, "size": Vector3(0.26, 0.5, 0.26), "small": true},
	"plush": {"name": "Plush otter", "slot": "free", "cost": {"plush": 1}, "size": Vector3(0.36, 0.5, 0.4), "small": true},
	"chair": {"name": "Carved chair", "slot": "free", "cost": {"chair": 1}, "size": Vector3(0.6, 1.2, 0.6), "seat": 0.46},
	"rocking_chair": {"name": "Rocking chair", "slot": "free", "cost": {"rocking_chair": 1}, "size": Vector3(0.7, 1.3, 1.1), "seat": 0.58},
	"bench": {"name": "Garden bench", "slot": "free", "cost": {"bench": 1}, "size": Vector3(1.8, 1.0, 0.8), "seat": 0.46},
	"bookshelf": {"name": "Bookshelf", "slot": "free", "cost": {"bookshelf": 1}, "size": Vector3(1.3, 1.9, 0.4)},
	"sign": {"name": "Carved sign", "slot": "free", "cost": {"sign": 1}, "size": Vector3(1.6, 1.4, 0.2)},
	"rug": {"name": "Rug", "slot": "free", "cost": {"rug": 1}, "size": Vector3(2.4, 0.04, 1.6), "flat": true},
	"bunting": {"name": "Bunting", "slot": "free", "cost": {"bunting": 1}, "size": Vector3(2.9, 2.3, 0.1)},
	"fence": {"name": "Picket fence", "slot": "edge", "cost": {"fence": 1}},
	"aquarium": {"name": "Aquarium", "tab": "Home", "slot": "free", "cost": {"glass": 5, "copper": 1, "sand": 2}, "size": Vector3(1.9, 1.5, 0.9), "dry": true, "about": "Any size and shape you like, with plants and little castles"},
	"trophy": {"name": "Trophy board", "tab": "Home", "slot": "free", "cost": {"plank": 2}, "size": Vector3(1.3, 2.1, 0.2), "dry": true, "about": "For the fish you're proudest of, with your name on it"},
	"castle": {"name": "Sand castle", "slot": "free", "cost": {}, "size": Vector3(0.3, 0.3, 0.3)},
	"tank": {"name": "Fish tank", "tab": "Home", "slot": "free", "cost": {"glass": 3, "copper": 1}, "size": Vector3(1.5, 1.3, 0.8), "dry": true, "about": "Show off your best catch"},
	"hand_crank": {"name": "Hand crank", "tab": "Power", "slot": "free", "cost": {"plank": 8, "copper": 4, "gear": 2, "rope": 1}, "size": Vector3(1.15, 1.16, 1.1), "dry": true, "about": "Hold use to make sparks. Room for two friends"},
	"sunflower_panel": {"name": "Sun flower", "tab": "Power", "slot": "free", "cost": {"plank": 6, "copper": 7, "glass": 8}, "size": Vector3(1.85, 2.25, 1.85), "dry": true, "about": "Follows the sun and folds its petals at night. Give it open sky"},
	"sail_wheel": {"name": "Sail wheel", "tab": "Power", "slot": "free", "cost": {"plank": 12, "copper": 6, "gear": 3, "rope": 4, "fibre": 12}, "size": Vector3(2.45, 3.62, 1.4), "dry": true, "about": "Catches the breeze in five cloth sails"},
	"tide_wheel": {"name": "Tide wheel", "tab": "Power", "slot": "free", "cost": {"plank": 10, "copper": 9, "gear": 4, "scrap": 2}, "size": Vector3(1.48, 1.92, 1.52), "wet": true, "about": "Steady sparks on the sea floor. Makes more in deeper water"},
	"spark_jar": {"name": "Spark jar", "tab": "Power", "slot": "free", "cost": {"plank": 3, "copper": 4, "glass": 5}, "size": Vector3(0.82, 1.0, 0.82), "dry": true, "about": "Holds 180 sparks"},
	"spark_bank": {"name": "Big spark jar", "tab": "Power", "slot": "free", "cost": {"plank": 8, "copper": 12, "glass": 12, "crystal": 2}, "size": Vector3(1.28, 1.22, 1.28), "dry": true, "about": "Holds 720 sparks for long nights"},
	"wire_post": {"name": "Cable post", "tab": "Power", "slot": "free", "cost": {"plank": 4, "copper": 2}, "size": Vector3(0.72, 2.05, 0.72), "about": "Hang up to four cables on it"},
	"power_cable": {"name": "Copper cable", "tab": "Power", "slot": "cable", "cost": {"rope": 1, "copper": 2}, "about": "Click one post or box, then another within 16 m"},
	"shell_lamp": {"name": "Shell lamp", "tab": "Power", "slot": "free", "cost": {"plank": 2, "copper": 2, "glass": 2}, "size": Vector3(0.98, 0.82, 0.64), "dry": true, "small": true, "about": "A little pool of amber light"},
	"petal_lamp": {"name": "Petal lamp", "tab": "Power", "slot": "free", "cost": {"plank": 3, "copper": 3, "glass": 3}, "size": Vector3(0.92, 1.82, 0.92), "dry": true, "about": "A warm lamp under pink petals"},
	"string_lights": {"name": "String lights", "tab": "Power", "slot": "free", "cost": {"plank": 6, "copper": 4, "glass": 4, "rope": 2}, "size": Vector3(3.18, 2.42, 0.42), "dry": true, "about": "Seven little glass lanterns between two posts"},
	"garden_pump": {"name": "Garden pump", "tab": "Power", "slot": "free", "cost": {"plank": 4, "copper": 6, "gear": 3, "rope": 2}, "size": Vector3(1.06, 1.04, 1.12), "dry": true, "about": "Waters planters within 4.5 m from a fresh water source within 9 m"},
	"music_box": {"name": "Music box", "tab": "Power", "slot": "free", "cost": {"plank": 5, "copper": 5, "gear": 3, "glass": 2}, "size": Vector3(0.85, 0.97, 0.86), "dry": true, "small": true, "about": "Plays a quiet tune when it has sparks"},
	"power_switch": {"name": "Switch", "tab": "Power", "slot": "free", "cost": {"plank": 3, "copper": 3, "gear": 1}, "size": Vector3(0.72, 0.98, 0.75), "dry": true, "about": "Turns the grid's appliances on or off"},
	"dusk_sensor": {"name": "Dusk sensor", "tab": "Power", "slot": "free", "cost": {"plank": 2, "copper": 4, "glass": 3}, "size": Vector3(0.72, 0.91, 0.67), "dry": true, "about": "Turns the grid's electric lights on at dusk"},
	"round_window": {"name": "Round window", "tab": "Structure", "slot": "edge", "cost": {"plank": 3, "glass": 2, "copper": 2}},
	"glass_wall": {"name": "Glass wall", "tab": "Structure", "slot": "edge", "cost": {"plank": 2, "glass": 5}},
	"half_wall": {"name": "Half wall", "tab": "Structure", "slot": "edge", "cost": {"plank": 2}, "size": Vector3(3.0, 1.06, 0.58), "top": 1.06},
	"gate": {"name": "Garden gate", "tab": "Structure", "slot": "edge", "cost": {"plank": 3, "copper": 1}},
	"glass_floor": {"name": "Glass floor", "tab": "Structure", "slot": "plane", "cost": {"plank": 2, "glass": 5, "copper": 1}},
	"skylight": {"name": "Skylight", "tab": "Structure", "slot": "volume", "cost": {"plank": 2, "glass": 4}},
	"ramp": {"name": "Ramp", "tab": "Structure", "slot": "volume", "cost": {"plank": 5}},
	"fireplace": {"name": "Fireplace", "tab": "Home", "slot": "free", "cost": {"stone": 16, "wood": 3, "copper": 2}, "size": Vector3(1.74, 2.42, 1.06), "dry": true},
	"sofa": {"name": "Sofa", "tab": "Home", "slot": "free", "cost": {"plank": 5, "fibre": 12}, "size": Vector3(2.08, 1.12, 1.0), "seat": 0.51, "dry": true},
	"hammock": {"name": "Hammock", "tab": "Garden", "slot": "free", "cost": {"plank": 5, "fibre": 9, "rope": 3}, "size": Vector3(2.8, 1.42, 1.04), "seat": 0.69, "dry": true},
	"porch_swing": {"name": "Porch swing", "tab": "Garden", "slot": "free", "cost": {"plank": 9, "rope": 5, "fibre": 6}, "size": Vector3(2.72, 2.29, 1.38), "seat": 0.59, "dry": true},
	"tall_clock": {"name": "Tall clock", "tab": "Home", "slot": "free", "cost": {"plank": 6, "glass": 2, "gear": 2, "copper": 2}, "size": Vector3(0.82, 2.08, 0.52), "dry": true},
	"kitchen": {"name": "Kitchen counter", "tab": "Home", "slot": "free", "cost": {"plank": 7, "stone": 4, "copper": 2}, "size": Vector3(2.17, 1.25, 0.89), "top": 0.93, "dry": true},
	"wall_lantern": {"name": "Wall lantern", "tab": "Home", "slot": "free", "cost": {"copper": 2, "glass": 2, "plank": 1}, "size": Vector3(0.49, 2.13, 0.49), "wall_prop": true},
	"wall_shelf": {"name": "Wall shelf", "tab": "Home", "slot": "free", "cost": {"plank": 3, "copper": 1}, "size": Vector3(1.64, 1.55, 0.51), "top": 1.43, "wall_prop": true},
	"curtains": {"name": "Curtains", "tab": "Home", "slot": "free", "cost": {"plank": 1, "fibre": 7, "rope": 1}, "size": Vector3(2.48, 2.21, 0.33), "wall_prop": true, "dry": true},
	"wind_chime": {"name": "Wind chime", "tab": "Garden", "slot": "free", "cost": {"plank": 2, "copper": 3, "rope": 1}, "size": Vector3(0.78, 2.03, 0.75)},
	"parasol": {"name": "Parasol", "tab": "Garden", "slot": "free", "cost": {"plank": 3, "fibre": 8, "rope": 1}, "size": Vector3(0.62, 2.25, 0.62)},
	"deck_chair": {"name": "Deck chair", "tab": "Garden", "slot": "free", "cost": {"plank": 4, "fibre": 5}, "size": Vector3(0.87, 0.98, 1.64), "seat": 0.45, "dry": true},
	"hot_tub": {"name": "Hot tub", "tab": "Garden", "slot": "free", "cost": {"plank": 14, "stone": 6, "copper": 4}, "size": Vector3(2.29, 0.94, 2.56), "seat": 0.61, "dry": true},
	"bird_house": {"name": "Bird house", "tab": "Garden", "slot": "free", "cost": {"plank": 4, "fibre": 2}, "size": Vector3(0.91, 2.18, 0.75)},
	"rose_trellis": {"name": "Rose trellis", "tab": "Garden", "slot": "free", "cost": {"plank": 5, "rope": 2, "poppy": 3}, "size": Vector3(1.78, 2.15, 0.42)},
	"garden_light": {"name": "Garden light", "tab": "Garden", "slot": "free", "cost": {"glass": 1, "copper": 1, "stone": 2}, "size": Vector3(0.57, 0.56, 0.57)},
	"stepping_stones": {"name": "Stepping stones", "tab": "Garden", "slot": "free", "cost": {"stone": 5}, "size": Vector3(1.19, 0.09, 2.6), "flat": true},
	"frog_pond": {"name": "Frog pond", "tab": "Garden", "slot": "free", "cost": {"stone": 10, "sand": 3, "fibre": 3}, "size": Vector3(2.19, 0.35, 1.9), "dry": true},
}
const TABS := ["Structure", "Docks", "Work", "Workshop", "Garden", "Home", "Power"]

const WOOD := Color("b98a5c")
const PALE := Color("d9b483")
const DARK := Color("7a5638")
const COPPER := Color("d98850")
const STONE := Color("8f9098")

static var _cache := {}


static func role(kind: String) -> String:
	match kind:
		"round_window", "glass_wall": return "window"
		"half_wall": return "rail"
		"gate": return "fence"
		"glass_floor": return "floor"
		"skylight": return "roof"
		"ramp": return "stairs"
	return kind


static func level_y(level: int) -> float:
	return DATUM + level * LEVEL


static func center(cell: Vector3i) -> Vector3:
	return Vector3(cell.x * CELL, level_y(cell.y), cell.z * CELL)


static func cell_of(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / CELL), floori((p.y - DATUM) / LEVEL + 0.0001), roundi(p.z / CELL))


static func dir_basis(dir: int) -> Basis:
	## Turns -Z to face DIRS[dir].
	return Basis(Vector3.UP, [-PI / 2, PI, PI / 2, 0.0][dir])


## Below 10 m, pods need plating from the wreck.
static func cost_of(kind: String, level: int) -> Dictionary:
	var cost: Dictionary = LIST[kind].cost.duplicate()
	if kind == "pod" and level < -4:
		cost["scrap"] = 1 + (-5 - level) / 4
	return cost


static func _cached(key: String, build: Callable) -> ArrayMesh:
	if not _cache.has(key):
		var k := MeshKit.new()
		build.call(k)
		_cache[key] = k.commit()
	return _cache[key]


## A piece on its own, for icons and for the one you're about to place.
static func sample(kind: String) -> ArrayMesh:
	if kind in Homely.NEW:
		return Homely.sample(kind)
	if kind in PowerLooks.NEW:
		return PowerLooks.sample(kind)
	match kind:
		"pod": return pod(0)
		"roof": return roof(0)
		"aquarium": return _cached("aquarium_sample", func(k: MeshKit) -> void:
			var d := Cute.fresh_tank()
			var a := Cute.tank_solid(d).surface_get_arrays(0)
			k.verts = a[Mesh.ARRAY_VERTEX]
			k.norms = a[Mesh.ARRAY_NORMAL]
			k.cols = a[Mesh.ARRAY_COLOR])
		"castle": return Cute.castle({Vector3i.ZERO: 0})
		"dug": return _cached("dug_sample", func(k: MeshKit) -> void: _build_dug(k, 2 | 16, 1))
	return plain(kind)


static func plain(kind: String) -> ArrayMesh:
	return _cached(kind, func(k: MeshKit) -> void: _build(k, kind))


static func _build(k: MeshKit, kind: String) -> void:
	if Waterworks.CAPACITY.has(kind):
		WaterLooks.build(k, kind)
		return
	if LIST.has(kind) and LIST[kind].has("model"):
		ModModel.add(k, LIST[kind].model)
		return
	if Homely.build(k, kind) or PowerLooks.build(k, kind) or Workshop.build(k, kind):
		return
	match kind:
		"boat_dock", "boathouse", "walnut_pool":
			ShipDock.model(k, kind)
		"floor":
			for i in 6:
				k.box(Vector3(0, -0.06, -1.25 + i * 0.5), Vector3(3.0, 0.12, 0.5), [WOOD, PALE, WOOD.darkened(0.08)][i % 3])
			for x: float in [-1.3, 1.3]:
				k.box(Vector3(x, -0.2, 0), Vector3(0.16, 0.18, 3.0), DARK)
		"hatch", "hatch_metal":
			var metal := kind == "hatch_metal"
			var rim := 1.5 - HOLE
			var c := Color("74808f") if metal else WOOD
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * (HOLE + rim * 0.5), -0.08, 0), Vector3(rim, 0.16, 3.0), c)
				k.box(Vector3(0, -0.08, s * (HOLE + rim * 0.5)), Vector3(HOLE * 2, 0.16, rim), c.lightened(0.05))
				k.box(Vector3(s * (HOLE + 0.05), 0.03, 0), Vector3(0.1, 0.08, HOLE * 2 + 0.2), COPPER if metal else PALE)
				k.box(Vector3(0, 0.03, s * (HOLE + 0.05)), Vector3(HOLE * 2 + 0.2, 0.08, 0.1), COPPER if metal else PALE)
			# The ladder hangs on the -Z side.
			for x: float in [-0.26, 0.26]:
				k.rod(Vector3(x, 0.0, -HOLE + 0.08), Vector3(x, -2.6, -HOLE + 0.08), 0.045, 0.045, 5, Color("e8e0cc"))
			for i in 6:
				k.rod(Vector3(-0.26, -0.25 - i * 0.42, -HOLE + 0.08), Vector3(0.26, -0.25 - i * 0.42, -HOLE + 0.08), 0.035, 0.035, 4, Color("e8e0cc"))
		"wall":
			_posts(k)
			for i in 5:
				k.box(Vector3(0, 0.25 + i * 0.5, 0), Vector3(2.8, 0.5, 0.12), [PALE, WOOD.lightened(0.1), PALE.darkened(0.05)][i % 3])
		"window":
			_posts(k)
			k.box(Vector3(0, 0.45, 0), Vector3(2.8, 0.9, 0.12), PALE)
			k.box(Vector3(0, 2.3, 0), Vector3(2.8, 0.4, 0.12), PALE)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 1.1, 1.5, 0), Vector3(0.6, 1.2, 0.12), WOOD.lightened(0.1))
			k.box(Vector3(0, 0.93, 0), Vector3(1.8, 0.08, 0.3), DARK)
			k.box(Vector3(0, 1.5, 0), Vector3(0.07, 1.2, 0.08), DARK)
			k.box(Vector3(0, 1.5, 0), Vector3(1.6, 0.07, 0.08), DARK)
		"door":
			_posts(k)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * 1.02, 1.1, 0), Vector3(0.76, 2.2, 0.12), PALE)
				k.box(Vector3(s * 0.66, 1.1, 0), Vector3(0.08, 2.2, 0.2), DARK)
			k.box(Vector3(0, 2.35, 0), Vector3(2.8, 0.3, 0.12), WOOD.lightened(0.1))
		"door_leaf":
			for i in 4:
				k.box(Vector3(0.155 + i * 0.31, 1.08, 0), Vector3(0.29, 2.1, 0.08), Color("4fa3a5") if i % 2 else Color("458f94"))
			for y: float in [0.5, 1.7]:
				k.box(Vector3(0.62, y, 0), Vector3(1.2, 0.14, 0.12), Color("357c82"))
			k.blob(Vector3(1.1, 1.05, 0.0), Vector3(0.06, 0.06, 0.12), Color("ffcf5c"), 4, 6)
		"rail":
			for x: float in [-1.42, 0.0, 1.42]:
				k.box(Vector3(x, 0.5, 0), Vector3(0.12, 1.0, 0.12), DARK)
			k.box(Vector3(0, 0.98, 0), Vector3(3.0, 0.1, 0.16), PALE)
			k.box(Vector3(0, 0.55, 0), Vector3(3.0, 0.08, 0.08), WOOD)
		"stairs", "stairs_long":
			# Climbs toward -Z. The long kind carries on below the floor line to
			# meet sloping ground.
			var first := 0 if kind == "stairs" else -5
			for i in range(first, 10):
				var t := (i + 0.5) / 10.0
				k.box(Vector3(0, t * LEVEL, STAIR_RUN - 1.5 - t * STAIR_RUN), Vector3(2.3, 0.1, 0.28), PALE if i % 2 else WOOD)
			var from := first / 10.0
			var mid := (from + 1.0) * 0.5
			for x: float in [-1.18, 1.18]:
				k.box(Vector3(x, mid * LEVEL - 0.08, STAIR_RUN - 1.5 - mid * STAIR_RUN), Vector3(0.1, 0.26, (1.0 - from) * Vector2(LEVEL, STAIR_RUN).length()), DARK, Basis(Vector3.RIGHT, atan2(LEVEL, STAIR_RUN)))
		"post":
			k.rod(Vector3.ZERO, Vector3(0, -1, 0), 0.13, 0.13, 6, DARK)
		"pane":
			k.box(Vector3(0, 1.25, 0), Vector3(2.7, 2.2, 0.05), Color("bfeef2"))
		"window_pane":
			k.box(Vector3(0, 1.5, 0), Vector3(1.6, 1.2, 0.04), Color("bfeef2"))
		"workbench":
			k.box(Vector3(0, 0.88, 0), Vector3(1.8, 0.12, 0.8), PALE)
			for x: float in [-0.8, 0.8]:
				k.box(Vector3(x, 0.42, 0), Vector3(0.12, 0.84, 0.7), DARK)
			k.box(Vector3(0, 0.3, 0), Vector3(1.6, 0.08, 0.6), WOOD)
			k.box(Vector3(-0.5, 1.0, 0.05), Vector3(0.5, 0.05, 0.16), STONE.lightened(0.1), Basis(Vector3.UP, 0.5))
			k.box(Vector3(-0.78, 1.0, -0.1), Vector3(0.16, 0.07, 0.1), Color("e2604f"), Basis(Vector3.UP, 0.5))
			k.rod(Vector3(0.35, 0.98, 0.15), Vector3(0.7, 0.98, -0.1), 0.03, 0.03, 5, WOOD)
			k.box(Vector3(0.72, 0.99, -0.12), Vector3(0.2, 0.1, 0.1), STONE, Basis(Vector3.UP, 0.6))
			k.box(Vector3(0.1, 0.43, 0), Vector3(0.4, 0.16, 0.3), PALE.darkened(0.1))
		"mine_door":
			k.box(Vector3(0, -0.07, -1.92), Vector3(3.0, 0.14, 0.86), Color("968777"))
			for x: float in [-1.3, 1.3]:
				k.box(Vector3(x, 1.12, -1.95), Vector3(0.28, 2.24, 0.3), DARK)
				k.box(Vector3(x * 0.84, 2.0, -1.95), Vector3(0.14, 0.7, 0.2), DARK.lightened(0.1), Basis(Vector3.BACK, 0.8 * signf(x)))
			k.box(Vector3(0, 2.34, -1.95), Vector3(3.1, 0.3, 0.36), DARK.lightened(0.06))
			# Rough rock between the frame and the room, so no gaps show.
			for x: float in [-1.5, 1.5]:
				k.box(Vector3(x, 1.2, -1.75), Vector3(0.16, 2.5, 0.62), Color("7f6f64"))
			k.box(Vector3(0, 2.5, -1.75), Vector3(3.1, 0.14, 0.62), Color("75675f"))
		"campfire":
			for i in 8:
				var a := i * TAU / 8.0
				k.blob(Vector3(cos(a) * 0.45, 0.07, sin(a) * 0.45), Vector3(0.16, 0.13, 0.14), STONE.darkened(0.1 * (i % 2)), 4, 5)
			for i in 4:
				var a := i * TAU / 4.0 + 0.4
				k.rod(Vector3(cos(a) * 0.36, 0.08, sin(a) * 0.36), Vector3(0, 0.34, 0), 0.06, 0.05, 5, Color("6e4a30"))
			for s: float in [-0.5, 0.5]:
				k.rod(Vector3(s, 0, 0), Vector3(s, 0.85, 0), 0.03, 0.03, 4, DARK)
			k.rod(Vector3(-0.55, 0.83, 0), Vector3(0.55, 0.83, 0), 0.025, 0.025, 4, DARK)
		"flame":
			for i in 5:
				var a := i * TAU / 5.0
				k.rod(Vector3(cos(a) * 0.1, 0.0, sin(a) * 0.1), Vector3(cos(a) * 0.05, 0.42 + 0.12 * (i % 2), sin(a) * 0.05), 0.11, 0.0, 5, MeshKit.glow(Color("ff9a3c") if i % 2 else Color("ffd25e"), 1.0))
		"kiln":
			k.rod(Vector3(0, 0, 0), Vector3(0, 0.9, 0), 0.72, 0.66, 9, Color("a9806a"))
			k.rod(Vector3(0, 0.9, 0), Vector3(0, 1.45, 0), 0.66, 0.3, 9, Color("b98d74"))
			k.rod(Vector3(0, 1.4, 0), Vector3(0, 1.95, 0), 0.22, 0.2, 7, Color("8a6a5c"))
			for i in 9:
				var a := i * TAU / 9.0
				k.box(Vector3(cos(a) * 0.7, 0.14, sin(a) * 0.7), Vector3(0.3, 0.28, 0.3), STONE.darkened(0.12 * (i % 2)), Basis(Vector3.UP, -a))
			k.box(Vector3(0, 0.45, 0.62), Vector3(0.52, 0.5, 0.2), Color("3a2a2a"))
		"sawbench":
			k.box(Vector3(0, 0.8, 0), Vector3(2.0, 0.1, 1.0), PALE)
			for x: float in [-0.85, 0.85]:
				for z: float in [-0.4, 0.4]:
					k.box(Vector3(x, 0.38, z), Vector3(0.12, 0.76, 0.12), DARK)
			k.box(Vector3(0, 0.45, 0), Vector3(0.7, 0.4, 0.5), COPPER.darkened(0.15))
			k.box(Vector3(0.62, 0.92, 0.32), Vector3(0.6, 0.12, 0.16), WOOD)
		"blade":
			k.rod(Vector3(0, 0, -0.02), Vector3(0, 0, 0.02), 0.36, 0.36, 12, Color("d5dce4"))
			for i in 12:
				var a := i * TAU / 12.0
				k.fin(Vector3(cos(a) * 0.34, sin(a) * 0.34, 0), Vector3(cos(a + 0.2) * 0.46, sin(a + 0.2) * 0.46, 0), Vector3(cos(a + 0.35) * 0.34, sin(a + 0.35) * 0.34, 0), Color("b9c3cf"))
		"chest":
			k.box(Vector3(0, 0.28, 0), Vector3(1.1, 0.56, 0.7), WOOD)
			k.box(Vector3(0, 0.66, 0), Vector3(1.14, 0.22, 0.74), PALE)
			for x: float in [-0.42, 0.42]:
				k.box(Vector3(x, 0.39, 0), Vector3(0.1, 0.8, 0.78), COPPER)
			k.box(Vector3(0, 0.52, 0.38), Vector3(0.16, 0.2, 0.06), Color("ffcf5c"))
		"trap":
			for y: float in [0.06, 0.74]:
				for s: float in [-0.55, 0.55]:
					k.box(Vector3(s, y, 0), Vector3(0.08, 0.08, 1.2), DARK)
					k.box(Vector3(0, y, s), Vector3(1.2, 0.08, 0.08), DARK)
			for i in 5:
				var p := -0.55 + i * 0.275
				for s: float in [-0.55, 0.55]:
					k.rod(Vector3(p, 0.06, s), Vector3(p, 0.74, s), 0.025, 0.025, 4, PALE)
					k.rod(Vector3(s, 0.06, p), Vector3(s, 0.74, p), 0.025, 0.025, 4, PALE)
				k.rod(Vector3(p, 0.74, -0.55), Vector3(p, 0.74, 0.55), 0.02, 0.02, 4, Color("d8c27a"))
			k.rod(Vector3(0, 0.74, 0), Vector3(0, 2.4, 0), 0.02, 0.02, 4, Color("d8c27a"))
			k.blob(Vector3(0, 2.5, 0), Vector3.ONE * 0.16, Color("ff4b3e"), 4, 7, 0.0, null, Color("ffffff"))
		"tree_palm", "tree_pine":
			k.blob(Vector3(0, 0.06, 0), Vector3(0.29, 0.11, 0.24), Color("79563e"), 4, 7)
			if kind == "tree_palm":
				var tip := Vector3(0, 0.43, 0)
				k.rod(Vector3(0, 0.08, 0), tip, 0.036, 0.022, 5, Color("639645"))
				for side: float in [-1.0, 1.0]:
					var mid := tip + Vector3(side * 0.16, 0.075, 0)
					var end := tip + Vector3(side * 0.31, 0.055, 0)
					k.fin(tip, mid + Vector3(0, 0, 0.09), mid - Vector3(0, 0, 0.09), Color("82b84c"))
					k.fin(mid + Vector3(0, 0, 0.09), end, mid - Vector3(0, 0, 0.09), Color("70a245"))
			else:
				k.rod(Vector3(0, 0.07, 0), Vector3(0, 0.39, 0), 0.055, 0.035, 5, DARK)
				for i in 3:
					var y := 0.26 + i * 0.13
					k.rod(Vector3(0, y, 0), Vector3(0, y + 0.24, 0), 0.22 - i * 0.05, 0.01, 7, Color("4d8a54").lightened(0.07 * i))
		"planter":
			k.box(Vector3(0, 0.2, 0), Vector3(1.8, 0.4, 1.0), WOOD)
			for s: float in [-0.46, 0.46]:
				k.box(Vector3(0, 0.38, s), Vector3(1.86, 0.12, 0.1), PALE)
			for s: float in [-0.88, 0.88]:
				k.box(Vector3(s, 0.38, 0), Vector3(0.1, 0.12, 1.0), PALE)
		"soil_dry", "soil_wet":
			k.box(Vector3(0, 0.4, 0), Vector3(1.66, 0.06, 0.84), Color("a98460") if kind == "soil_dry" else Color("5e4230"))
		"bed":
			k.box(Vector3(0, 0.2, 0), Vector3(1.2, 0.2, 2.2), DARK)
			k.box(Vector3(0, 0.38, 0.02), Vector3(1.08, 0.2, 2.04), Color("f3ead8"))
			k.box(Vector3(0, 0.46, 0.35), Vector3(1.14, 0.14, 1.4), Color("e2604f"))
			k.box(Vector3(0, 0.47, -0.36), Vector3(1.14, 0.13, 0.12), Color("f7e9c8"))
			k.box(Vector3(0, 0.54, -0.76), Vector3(0.7, 0.16, 0.4), Color.WHITE)
			k.box(Vector3(0, 0.55, -1.08), Vector3(1.2, 0.9, 0.1), WOOD)
		"lamp", "lamp_post", "lamp_top":
			if kind != "lamp_top":
				k.rod(Vector3(-0.16, 0, 0), Vector3(-0.16, 1.64, 0), 0.06, 0.043, 6, DARK)
				k.rod(Vector3(-0.16, 1.64, 0), Vector3(0, 1.64, 0), 0.043, 0.036, 6, DARK)
				k.box(Vector3(-0.04, 0.04, 0), Vector3(0.38, 0.08, 0.34), STONE)
			if kind != "lamp_post":
				k.rod(Vector3(0, 1.64, 0), Vector3(0, 1.50, 0), 0.018, 0.018, 5, PALE)
				for x: float in [-0.105, 0.105]:
					for z: float in [-0.105, 0.105]:
						k.box(Vector3(x, 1.34, z), Vector3(0.027, 0.28, 0.027), DARK)
				for y: float in [1.19, 1.49]:
					k.box(Vector3(0, y, 0), Vector3(0.25, 0.05, 0.25), DARK)
		"lamp_glow":
			k.box(Vector3(0, 1.34, 0), Vector3(0.18, 0.25, 0.18), MeshKit.glow(Color("ffcf7a"), 1.0))
		"crystal_lamp":
			k.rod(Vector3.ZERO, Vector3(0, 0.3, 0), 0.24, 0.16, 7, STONE)
			k.rod(Vector3(0, 0.3, 0), Vector3(0, 0.38, 0), 0.19, 0.19, 7, COPPER)
			for i in 4:
				var a := i * 1.6
				var lean := Vector3(cos(a), 0, sin(a)) * 0.16 * minf(i, 1.0)
				k.rod(Vector3(0, 0.34, 0) + lean * 0.5, Vector3(0, 0.8 - 0.1 * i, 0) + lean, 0.1, 0.09, 5, MeshKit.glow(Color("8fd8ff"), 0.9))
				k.rod(Vector3(0, 0.8 - 0.1 * i, 0) + lean, Vector3(0, 1.1 - 0.13 * i, 0) + lean * 1.2, 0.09, 0.0, 5, MeshKit.glow(Color("c8f0ff"), 0.9))
		"table":
			k.box(Vector3(0, 0.74, 0), Vector3(1.5, 0.1, 1.0), PALE)
			for x: float in [-0.62, 0.62]:
				for z: float in [-0.38, 0.38]:
					k.box(Vector3(x, 0.35, z), Vector3(0.1, 0.7, 0.1), DARK)
		"stool":
			k.rod(Vector3(0, 0.4, 0), Vector3(0, 0.48, 0), 0.25, 0.25, 8, PALE)
			for i in 3:
				var a := i * TAU / 3.0
				k.rod(Vector3(cos(a) * 0.14, 0.42, sin(a) * 0.14), Vector3(cos(a) * 0.22, 0, sin(a) * 0.22), 0.035, 0.03, 5, DARK)
		"tank":
			k.box(Vector3(0, 0.22, 0), Vector3(1.5, 0.44, 0.8), WOOD)
			k.box(Vector3(0, 1.26, 0), Vector3(1.5, 0.06, 0.8), COPPER)
			for x: float in [-0.72, 0.72]:
				for z: float in [-0.37, 0.37]:
					k.box(Vector3(x, 0.84, z), Vector3(0.06, 0.8, 0.06), COPPER)
			k.box(Vector3(0, 0.47, 0), Vector3(1.4, 0.06, 0.7), Color("f0dca8"))
			k.blob(Vector3(-0.45, 0.55, 0.1), Vector3(0.14, 0.12, 0.12), Color("ef7d8e"), 4, 6)
		"tank_water":
			k.box(Vector3(0, 0.84, 0), Vector3(1.4, 0.74, 0.7), Color("8fe0ea"))


static func _posts(k: MeshKit) -> void:
	for x: float in [-1.5, 1.5]:
		k.box(Vector3(x, 1.25, 0), Vector3(0.2, 2.5, 0.2), DARK)


static func roof_ring(mask: int) -> Array[Vector3]:
	var ring: Array[Vector3] = []
	for d in 4:
		var v := Vector3(DIRS[d])
		var w := Vector3(DIRS[(d + 1) % 4])
		var side := mask >> d & 1
		var corner := mask >> (4 + d) & 1
		var full := side and (mask >> ((d + 1) % 4) & 1) and corner
		var reach := 1.5 if side else 1.72
		ring.append(v * reach + Vector3(0, ROOF_RISE if side else -0.12, 0))
		var cx := 1.5 if side else 1.72
		var cz := 1.5 if mask >> ((d + 1) % 4) & 1 else 1.72
		ring.append(v * cx + w * cz + Vector3(0, ROOF_RISE if full else -0.12, 0))
	return ring


## A roof finds its own shape: it slopes down at open sides and runs level into
## the next roof. `mask` has a bit for each neighbour: 4 sides, then 4 corners.
static func roof(mask: int) -> ArrayMesh:
	return _cached("roof%d" % mask, func(k: MeshKit) -> void:
		var top := Vector3(0, ROOF_RISE, 0)
		var ring := roof_ring(mask)
		var tile := [Color("d0584a"), Color("c24e42")]
		for i in 8:
			k.tri_out(top, ring[i], ring[(i + 1) % 8], tile[(i / 2) % 2], Vector3(0, -2, 0))
			k.tri_out(top - Vector3(0, 0.1, 0), ring[i] - Vector3(0, 0.1, 0), ring[(i + 1) % 8] - Vector3(0, 0.1, 0), DARK.lightened(0.1), Vector3(0, 6, 0))
			k.fin(ring[i], ring[(i + 1) % 8], ring[(i + 1) % 8] - Vector3(0, 0.1, 0), DARK)
			k.fin(ring[i], ring[(i + 1) % 8] - Vector3(0, 0.1, 0), ring[i] - Vector3(0, 0.1, 0), DARK))


## The solid part of a pod. Bits 0-3: open to that side. 4: no ceiling. 5: no floor.
## Bits 6-9: pods all around the corner between side n and the next, so no post.
static func pod(mask: int) -> ArrayMesh:
	return _cached("pod%d" % mask, func(k: MeshKit) -> void:
		for d in 4:
			if not (mask >> (6 + d) & 1):
				k.box((Vector3(DIRS[d]) + Vector3(DIRS[(d + 1) % 4])) * 1.42 + Vector3(0, 1.17, 0), Vector3(0.2, 2.34, 0.2), COPPER)
		for d in 4:
			var turn := dir_basis(d)
			if not (mask >> d & 1):
				k.box(turn * Vector3(0, 0.08, -1.42), Vector3(2.8, 0.2, 0.18), COPPER.darkened(0.1), turn)
			k.box(turn * Vector3(0, 2.25, -1.42), Vector3(2.8, 0.18, 0.18), COPPER.darkened(0.1), turn)
			if not (mask >> d & 1):
				k.box(turn * Vector3(0, 1.15, -1.44), Vector3(0.1, 2.1, 0.1), COPPER, turn)
		if not (mask & 32):
			k.box(Vector3(0, -0.06, 0), Vector3(3.0, 0.14, 3.0), Color("74808f"))
			for i in 5:
				k.box(Vector3(0, 0.02, -1.1 + i * 0.55), Vector3(2.6, 0.04, 0.46), PALE if i % 2 else WOOD)
		if not (mask & 16):
			k.box(Vector3(0, 2.28, 0), Vector3(2.8, 0.1, 0.14), COPPER)
			k.box(Vector3(0, 2.28, 0), Vector3(0.14, 0.1, 2.8), COPPER)
			k.blob(Vector3(0, 2.18, 0), Vector3(0.18, 0.1, 0.18), MeshKit.glow(Color("ffdf9a"), 0.9), 4, 8))


## A room in the rock. Same bits as a pod; `look` varies the walls.
static func dug(mask: int, look: int) -> ArrayMesh:
	return _cached("dug%d_%d" % [mask, look], func(k: MeshKit) -> void: _build_dug(k, mask, look))


static func _build_dug(k: MeshKit, mask: int, look: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + look
	var rock := [Color("8c7a6c"), Color("7f6f64"), Color("988678"), Color("75675f")]
	for d in 4:
		var turn := dir_basis(d)
		if not (mask >> (6 + d) & 1):
			var corner := (Vector3(DIRS[d]) + Vector3(DIRS[(d + 1) % 4])) * 1.36
			k.box(corner + Vector3(0, 1.18, 0), Vector3(0.24, 2.36, 0.24), DARK)
		k.box(turn * Vector3(0, 2.26, -1.38), Vector3(2.8, 0.2, 0.22), DARK.lightened(0.06), turn)
		if mask >> d & 1:
			continue
		# Hewn on the inside, flat on the outside.
		var grid: Array = []
		for y in 5:
			var row: Array[Vector3] = []
			for x in 7:
				var edge := x == 0 or x == 6
				row.append(turn * Vector3(-1.5 + x * 0.5, y * 0.625, -1.48 + (0.0 if edge else rng.randf_range(0.02, 0.24))))
			grid.append(row)
		for y in 4:
			for x in 6:
				k.quad_out(grid[y][x], grid[y][x + 1], grid[y + 1][x + 1], grid[y + 1][x], rock[rng.randi() % 4], turn * Vector3(0, 1.25, -9))
		k.quad_out(turn * Vector3(-1.5, 0, -1.5), turn * Vector3(1.5, 0, -1.5), turn * Vector3(1.5, 2.5, -1.5), turn * Vector3(-1.5, 2.5, -1.5), rock[1], Vector3(0, 1.25, 0))
	if not (mask & 32):
		k.box(Vector3(0, -0.07, 0), Vector3(3.0, 0.12, 3.0), Color("8a7a6c"))
		for x in 3:
			for z in 3:
				k.box(Vector3(x - 1.0, 0.0, z - 1.0), Vector3(0.94, rng.randf_range(0.03, 0.07), 0.94), [Color("a39382"), Color("968777"), Color("ad9d8b")][rng.randi() % 3])
	if not (mask & 16):
		k.box(Vector3(0, 2.42, 0), Vector3(3.0, 0.12, 3.0), Color("75675f"))
		for x: float in [-0.75, 0.75]:
			k.box(Vector3(x, 2.28, 0), Vector3(0.18, 0.16, 2.9), DARK.lightened(0.06))


static func crop(kind: String, stage: int) -> ArrayMesh:
	return _cached("crop_%s%d" % [kind, stage], func(k: MeshKit) -> void: _build_crop(k, kind, stage))


static func _build_crop(k: MeshKit, kind: String, stage: int) -> void:
	k.parts = kind == "tomato"
	var size: float = [0.22, 0.5, 0.8, 1.0][stage]
	for i in 4:
		var at := Vector3(-0.6 + i * 0.4, 0.42, 0.14 if i % 2 else -0.14)
		match kind:
			"daisy", "poppy", "tulip", "sunflower", "bluebell", "lavender":
				if stage < 2:
					for j in 3:
						k.fin(at, at + Vector3(cos(j * 2.1 + i), 1.2, sin(j * 2.1 + i)) * 0.2 * size, at + Vector3(0.03, 0, 0.03), Color("5f9c48"))
				else:
					for j in (2 if stage == 2 else 4):
						Plants.flower(k, kind, at + Vector3(cos(j * 1.7 + i) * 0.11, 0, sin(j * 1.7 + i) * 0.13), size * 1.15, j * 1.5 + i)
			"potato", "tomato":
				var tall := (0.45 if kind == "potato" else 0.85) * size
				if kind == "tomato" and stage > 0:
					k.part = -1.0
					k.rod(at, at + Vector3(0, 0.95, 0), 0.02, 0.02, 4, DARK)
					k.part = 0.0
				for j in 6:
					var a := j * 1.1 + i
					var up := at + Vector3(0, tall * (0.3 + 0.12 * j), 0)
					k.fin(up, up + Vector3(cos(a), 0.5, sin(a)) * 0.26 * size, up + Vector3(cos(a + 0.6), 0.1, sin(a + 0.6)) * 0.2 * size, Color("5c9e48").lightened(0.05 * j))
				if stage == 3:
					for j in 3:
						var a := j * 2.1 + i
						if kind == "tomato":
							k.blob(at + Vector3(cos(a) * 0.12, 0.35 + j * 0.2, sin(a) * 0.12), Vector3.ONE * 0.08, Color("e2483a"), 4, 6)
						else:
							k.blob(at + Vector3(cos(a) * 0.14, 0.02, sin(a) * 0.14), Vector3(0.1, 0.07, 0.08), Color("c99a5e"), 4, 6)
			"pumpkin":
				for j in 4:
					var a := j * 1.6 + i
					k.fin(at, at + Vector3(cos(a) * 0.3, 0.16, sin(a) * 0.3) * size, at + Vector3(cos(a + 0.7) * 0.24, 0.08, sin(a + 0.7) * 0.24) * size, Color("5f8d3a"))
				if stage >= 2 and i % 2 == 0:
					k.blob(at + Vector3(0.12, 0.1, 0), Vector3(0.2, 0.16, 0.2) * (0.5 if stage == 2 else 1.0), Color("a9b04a") if stage == 2 else Color("ee8a2c"), 5, 7)
			"flax":
				for j in 5:
					var a := j * 1.3 + i
					var foot := at + Vector3(cos(a), 0, sin(a)) * 0.08
					var top := foot + Vector3(cos(a) * 0.06, 0.85 * size, sin(a) * 0.06)
					k.fin(foot + Vector3(0.02, 0, 0), top, foot - Vector3(0.02, 0, 0), Color("9dbf6a"))
					if stage >= 2:
						k.box(top, Vector3.ONE * 0.07, Color("6f9be0") if stage == 2 else Color("d8c27a"))
			"glowcap":
				for j in 3:
					var foot := at + Vector3(cos(j * 2.1 + i), 0, sin(j * 2.1 + i)) * 0.11
					var tall := (0.2 + 0.1 * j) * size
					k.rod(foot, foot + Vector3(0, tall, 0), 0.025, 0.02, 4, Color("cfe0d8"))
					k.rod(foot + Vector3(0, tall, 0), foot + Vector3(0, tall + 0.08, 0), 0.11 * size, 0.02, 7, MeshKit.glow(Color("5fe0b0"), 0.2 + 0.5 * size))
			"glow":
				k.rod(at, at + Vector3(0, 0.45 * size, 0), 0.04, 0.03, 4, Color("6b5a3a"))
				k.blob(at + Vector3(0, 0.5 * size, 0), Vector3(0.13, 0.16, 0.13) * size, MeshKit.glow(Color("ffb52e"), 0.25 + 0.75 * size), 4, 6)
