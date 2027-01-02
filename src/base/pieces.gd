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
	"pod": {"name": "Pod", "tab": "Under water", "slot": "volume", "cost": {"copper": 2, "glass": 3}, "about": "A dry room under water, with its own way in. Put more beside it or on top"},
	"boat_dock": {"name": "Boat dock", "tab": "Docks", "slot": "volume", "cost": {"plank": 10, "rope": 4}, "about": "Build and tie up the Acorn, a sailing boat. Goes on the water beside a floor or the pier"},
	"boathouse": {"name": "Submarine dock", "tab": "Docks", "slot": "volume", "cost": {"plank": 16, "rope": 6, "copper": 5, "gear": 2}, "about": "Build and lift the Walnut, a submarine. A Hazelnut fits too. Goes on the water beside a floor or the pier"},
	"walnut_pool": {"name": "Submarine pool", "tab": "Docks", "slot": "plane", "cost": {"plank": 12, "copper": 8, "rope": 4, "gear": 2}, "about": "Any submarine comes up inside your home. Replaces the floor of a pod or a dome with open water under it"},
	"dug": {"name": "Dug room", "tab": "Structure", "slot": "volume", "cost": {"plank": 3}, "about": "Cut into solid rock with a pickaxe. Opens by itself into caves, pods, other rooms and open air"},
	"workbench": {"name": "Workbench", "tab": "Work", "slot": "free", "cost": {"wood": 6}, "size": Vector3(1.8, 1.0, 0.8), "station": true, "dry": true, "about": "Planks and better tools"},
	"campfire": {"name": "Campfire", "tab": "Work", "slot": "free", "cost": {"wood": 3, "stone": 4}, "size": Vector3(1.0, 0.6, 1.0), "station": true, "dry": true, "about": "Cooks fish and crops"},
	"kiln": {"name": "Kiln", "tab": "Work", "slot": "free", "cost": {"stone": 12}, "size": Vector3(1.4, 1.9, 1.4), "station": true, "dry": true, "about": "Melts copper and glass, burns wood to charcoal. 1.75× as fast on sparks"},
	"sunfurnace": {"name": "Sun furnace", "tab": "Work", "slot": "free", "cost": {"plank": 4, "copper": 3, "glass": 3}, "size": Vector3(1.6, 2.6, 1.6), "station": true, "dry": true, "sun": true, "about": "Melts sand and ore with nothing but sunlight. Needs open sky"},
	"sawbench": {"name": "Saw bench", "tab": "Work", "slot": "free", "cost": {"plank": 6, "stone": 4, "copper": 2}, "size": Vector3(2.0, 1.0, 1.0), "station": true, "dry": true, "about": "Three planks from every log. Twice as fast on sparks"},
	"chest": {"name": "Chest", "tab": "Work", "slot": "free", "cost": {"plank": 5}, "size": Vector3(1.1, 0.8, 0.7), "store": true, "about": "Building and crafting nearby uses what's inside"},
	"trap": {"name": "Fish trap", "tab": "Work", "slot": "free", "cost": {"plank": 4, "rope": 2}, "size": Vector3(1.2, 0.8, 1.2), "wet": true, "about": "Catches small fish for the kitchen and the bait hut, on the sea floor down to 36 m"},
	"planter": {"name": "Planter", "tab": "Garden", "slot": "free", "cost": {"plank": 4}, "size": Vector3(1.8, 0.5, 1.0), "about": "Six places for crops or flowers, under water for glow bait"},
	"barrel": {"name": "Rain barrel", "tab": "Garden", "slot": "free", "cost": {"plank": 5, "rope": 1}, "size": Vector3(0.9, 1.1, 0.9), "dry": true, "about": "Catches up to 20 fills of fresh water when it rains"},
	"water_tank": {"name": "Water tank", "tab": "Garden", "slot": "free", "cost": {"plank": 12, "copper": 3, "glass": 1, "rope": 2}, "size": Vector3(1.28, 1.62, 1.44), "dry": true, "about": "Holds 80 fills. Nearby stills and filters fill it through a hose"},
	"sun_still": {"name": "Sun still", "tab": "Garden", "slot": "free", "cost": {"plank": 3, "sand": 2, "glass": 1}, "size": Vector3(1.77, 0.80, 1.14), "dry": true, "about": "Pour in sea water. The sun makes fresh water and leaves sea salt. Its jar catches rain too"},
	"kettle_still": {"name": "Kettle still", "tab": "Garden", "slot": "free", "cost": {"plank": 4, "copper": 7, "stone": 4, "glass": 2}, "size": Vector3(1.67, 1.49, 1.13), "dry": true, "about": "Boils sea water over a wood fire and leaves sea salt"},
	"water_filter": {"name": "Water filter", "tab": "Garden", "slot": "free", "cost": {"plank": 8, "glass": 5, "copper": 9, "gear": 3, "rope": 2}, "size": Vector3(1.42, 1.83, 1.06), "about": "Pumps sea water with sparks. Add sand, charcoal and fibre when the filling wears out"},
	"compost_bin": {"name": "Compost bin", "tab": "Garden", "slot": "free", "cost": {"plank": 5, "rope": 1}, "size": Vector3(1.10, 1.08, 1.10), "dry": true, "about": "Turns weeds, spare crops, fibre and small fish into compost"},
	"scarecrow": {"name": "Scarecrow", "tab": "Garden", "slot": "free", "cost": {"wood": 2, "fibre": 4, "rope": 1}, "size": Vector3(1.52, 1.92, 0.54), "dry": true, "about": "Keeps gulls away from seeds within 12 m"},
	"bed": {"name": "Bed", "tab": "Home", "slot": "free", "cost": {"plank": 5, "fibre": 8}, "size": Vector3(1.2, 0.8, 2.2), "dry": true, "about": "Sleep through the night. You wake up here from now on"},
	"lamp": {"name": "Lamp", "tab": "Home", "slot": "free", "cost": {"wood": 1, "fibre": 1}, "size": Vector3(0.4, 1.6, 0.4)},
	"crystal_lamp": {"name": "Crystal lamp", "tab": "Home", "slot": "free", "cost": {"crystal": 2, "copper": 1}, "size": Vector3(0.5, 1.3, 0.5), "about": "Bright enough for crops to grow underground"},
	"table": {"name": "Table", "tab": "Home", "slot": "free", "cost": {"plank": 3}, "size": Vector3(1.5, 0.8, 1.0)},
	"stool": {"name": "Stool", "tab": "Home", "slot": "free", "cost": {"plank": 1}, "size": Vector3(0.5, 0.5, 0.5), "seat": 0.48},
	"solder_bench": {"name": "Electronics bench", "tab": "Work", "slot": "free", "cost": {"plank": 5, "copper": 2, "glass": 1}, "size": Vector3(1.7, 1.4, 0.75), "station": true, "dry": true, "about": "Circuit boards for machines and gear. 1.5× as fast on sparks"},
	"winder": {"name": "Filament winder", "tab": "Work", "slot": "free", "cost": {"plank": 4, "copper": 2, "gear": 2}, "size": Vector3(1.3, 1.4, 0.7), "station": true, "power": true, "dry": true, "about": "Fibre into filament for the printer. Runs while you're close, or alone on sparks"},
	"printer": {"name": "3D printer", "tab": "Work", "slot": "free", "cost": {"copper": 3, "gear": 3, "circuit": 2, "glass": 1}, "size": Vector3(1.1, 1.9, 0.8), "station": true, "power": true, "dry": true, "about": "Pots, vases, lamps, figurines of your fish. Runs alone on sparks"},
	"cnc": {"name": "CNC router", "tab": "Work", "slot": "free", "cost": {"plank": 6, "copper": 4, "gear": 4, "circuit": 2}, "size": Vector3(2.1, 1.5, 1.5), "station": true, "power": true, "dry": true, "about": "Carves furniture, signs and fences. Cuts gears. Runs alone on sparks"},
	"lathe": {"name": "Lathe", "tab": "Work", "slot": "free", "cost": {"plank": 4, "copper": 3, "gear": 2}, "size": Vector3(1.9, 1.3, 0.7), "station": true, "power": true, "dry": true, "about": "Candlesticks, a rocking chair, a faster handle for your reel. Runs alone on sparks"},
	"sewing": {"name": "Sewing table", "tab": "Work", "slot": "free", "cost": {"plank": 4, "copper": 1, "gear": 1}, "size": Vector3(1.4, 1.3, 0.7), "station": true, "dry": true, "about": "Rugs, bunting and soft things. 1.5× as fast on sparks"},
	"parts_shelf": {"name": "Parts shelf", "tab": "Work", "slot": "free", "cost": {"plank": 8}, "size": Vector3(1.6, 1.9, 0.5), "store": true, "about": "A chest in little coloured drawers"},
	"tool_wall": {"name": "Tool wall", "tab": "Work", "slot": "free", "cost": {"plank": 3, "copper": 1}, "size": Vector3(1.9, 2.0, 0.2), "dry": true},
	"work_light": {"name": "Work light", "tab": "Work", "slot": "free", "cost": {"copper": 2, "glass": 1}, "size": Vector3(0.8, 2.1, 0.8)},
	"sprinkler": {"name": "Sprinkler", "tab": "Garden", "slot": "free", "cost": {"copper": 2, "gear": 1, "rope": 1}, "size": Vector3(0.4, 0.7, 0.4), "about": "Waters planters within 4.5 m, 9 m on sparks, from fresh water within 9 m"},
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
	"hand_crank": {"name": "Hand crank", "tab": "Power", "slot": "free", "cost": {"plank": 8, "copper": 4, "gear": 2, "rope": 1}, "size": Vector3(1.15, 1.16, 1.1), "dry": true, "about": "Hold it to make sparks for anything within 7.5 m. Room for two friends"},
	"sunflower_panel": {"name": "Sun flower", "tab": "Power", "slot": "free", "cost": {"plank": 6, "copper": 7, "glass": 8}, "size": Vector3(1.85, 2.25, 1.85), "dry": true, "about": "Follows the sun and folds its petals at night. Give it open sky"},
	"sail_wheel": {"name": "Sail wheel", "tab": "Power", "slot": "free", "cost": {"plank": 12, "copper": 6, "gear": 3, "rope": 4, "fibre": 12}, "size": Vector3(2.45, 3.62, 1.4), "dry": true, "about": "Catches the breeze in five cloth sails"},
	"turbine": {"name": "Wind turbine", "tab": "Power", "slot": "free", "cost": {"plank": 6, "gear": 2, "copper": 2}, "size": Vector3(0.9, 4.2, 0.9), "dry": true, "about": "Sparks from the wind, up to 18 m on the same building. With blades or cloth sails"},
	"tide_wheel": {"name": "Tide wheel", "tab": "Power", "slot": "free", "cost": {"plank": 10, "copper": 9, "gear": 4, "scrap": 2}, "size": Vector3(1.48, 1.92, 1.52), "wet": true, "about": "Steady sparks on the sea floor, more in deeper water. Reaches through a pod's wall"},
	"spark_jar": {"name": "Spark jar", "tab": "Power", "slot": "free", "cost": {"plank": 3, "copper": 4, "glass": 5}, "size": Vector3(0.82, 1.0, 0.82), "dry": true, "about": "Holds 180 sparks"},
	"spark_bank": {"name": "Big spark jar", "slot": "free", "cost": {"plank": 8, "copper": 12, "glass": 12, "crystal": 2}, "size": Vector3(1.28, 1.22, 1.28), "dry": true, "about": "Holds 720 sparks for long nights"},
	"wire_post": {"name": "Cable post", "tab": "Power", "slot": "free", "cost": {"plank": 4, "copper": 2}, "size": Vector3(0.72, 2.05, 0.72), "about": "Shares sparks with everything within 7.5 m. Takes up to four cables"},
	"power_cable": {"name": "Copper cable", "tab": "Power", "slot": "cable", "cost": {"rope": 1, "copper": 2}, "about": "Joins two grids. Pick one glowing end, then another within 16 m"},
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
	"stove": {"name": "Clay stove", "tab": "Home", "slot": "free", "cost": {"stone": 10, "copper": 3, "glass": 1}, "size": Vector3(2.1, 1.40, 1.36), "dry": true, "about": "Cook by hand over wood or charcoal"},
	"chopping_board": {"name": "Chopping board", "tab": "Home", "slot": "free", "cost": {"plank": 1}, "size": Vector3(0.73, 0.14, 0.41), "small": true, "dry": true, "about": "Put it on a table or counter"},
	"dinner_table": {"name": "Dinner table", "tab": "Home", "slot": "free", "cost": {"plank": 5, "fibre": 2}, "size": Vector3(1.79, 0.92, 1.79), "dry": true, "about": "Room for four plates"},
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
static func _static_init() -> void:
	LIST.merge(RoomFurniture.PIECES)
	LIST.merge(AnimalHome.PIECES)
	LIST.merge(FindData.PIECES)
	LIST.merge(Baking.PIECE_LIST)
	LIST.merge(SparkMill.PIECE_LIST)
	LIST.merge(DiveGear.PIECES)
	LIST.merge(RacePieces.LIBRARY)
	NeighbourPeople.add_pieces(LIST)
	LIST.merge(HouseboatDock.PIECES)
	LIST.merge(Greenhouse.PIECES)
	LIST.merge(Orchard.PIECES)
	LIST.merge(FarmStand.PIECES)
	LIST.merge(PictureBox.PIECES)
	LIST.merge(DeepData.PIECES)
	LIST.merge(TidyData.PIECES)
	LIST.merge(DeckSets.LIST)
	LIST.merge(DeckData.PIECES)
	LIST.merge(HazelDock.PIECES)
	LIST.merge(CocoDock.PIECES)
	LIST.merge(BalloonStage.PIECES)
	LIST.merge(StarScope.PIECES)
	LIST.merge(SeaPower.PIECES)
	LIST.merge(ReefPlanter.PIECES)
	LIST.merge(GrowShelf.PIECES)
	LIST.merge(SeaAnimals.PIECES)
	LIST.merge(CafeData.PIECES)
	LIST.merge(CafeLoft.PIECES)
	LIST.merge(StockData.PIECES)
	LIST.merge(CafeBelt.PIECES)
	LIST.merge(ScoopData.PIECES)
	LIST.merge(Goods.PIECES)
	LIST.merge(PrintWork.PIECES)
	LIST.merge(PrintLooks.PIECES)
	LIST.merge(Sauna.PIECES)
	LIST.merge(ZipLines.PIECES)
	LIST.merge(CafeShow.PIECES)
	LIST.merge(CoupleThings.pieces())
	LIST.merge(ReefHome.PIECES)
	LIST.merge(NightCards.pieces())
	LIST.merge(GiftThings.pieces())
	LIST.merge(GreatThings.PIECES.duplicate(true))
	LIST.merge(GreatHoard.pieces())
	LIST.merge(LittleCare.PIECES)
	LIST.merge(Bundles.PIECES)
	LIST.merge(OwnSeat.PIECES)
	LIST.merge(HiredData.PIECES)
	LIST.merge(DeliveryData.PIECES)
	LIST.merge(GrandData.PIECES)
	LIST.merge(PrintShopData.PIECES)
	LIST.merge(ElectricData.PIECES)
	LIST.merge(LivelyData.PIECES)
	LIST.merge(CableData.PIECES)
	LIST.merge(FieldData.PIECES)
	LIST.merge(ClawData.PIECES)
	LIST.merge(FairData.PIECES)
	for kind: String in OLD:
		LIST[kind].erase("tab")
	Cosy.add_about(LIST)


## Something else does the same job, so the hammer doesn't offer these any more. What stands
## stays and works. Taken down it gives everything back, and the hammer holds it, ready to
## be put down somewhere else (see Builder).
const OLD := ["garden_pump", "sail_wheel", "string_lights", "music_box", "kettle_still", "tall_clock", "spark_bank"]

## Of these you mostly want one. Once it stands the hammer lets go of it, so you see the thing itself
## and what it says, not the outline of a second one in front of it.
const ONCE := ["workbench", "campfire", "kiln", "sunfurnace", "sawbench", "solder_bench", "winder", "printer", "cnc", "lathe", "sewing",
	"fireplace", "stove", "long_stove", "kitchen", "chopping_board", "oven", "flour_mill", "spark_mill", "mixing_bowl", "record_player", "tea_corner",
	"cafe_pass", "cafe_board", "cafe_icebox", "cafe_wanted", "cafe_tank", "cafe_stage", "cafe_loft", "nut_belt", "nut_belt_long", "scoop_bar",
	"compost_bin", "sun_still", "water_filter", "hand_crank", "home_dial", "grand_piano", "tower_clock", "own_lighthouse", "picture_box", "isle_mailbox", "keepsake_shelf", "winter_tree",
	"boat_dock", "boathouse", "houseboat_dock", "hazel_branch", "coconut_dock", "walnut_pool", "delivery_crate", PrintData.PRINTER, "print_counter", ClawData.KIND] + ElectricData.KINDS + [ElectricData.BAR] + LivelyData.ONE + [CableData.HOUSE] + [FieldData.SHED, FieldData.TABLE] + FairData.KINDS

## Furniture for rooms is shaded round. What stands outside keeps its edges, like the land.
const PLUMP := ["bed", "bunk_bed", "delivery_crate", "print_counter", "big_bed", "table", "dinner_table", "shell_table", "stool", "tide_stool", "chair", "rocking_chair", "bench", "sofa",
	"bookshelf", "chest", "kitchen", "tall_clock", "trophy", "trophy_hung", "parts_shelf", "workbench", "solder_bench", "winder", "spool", "printer",
	"printer_head", "lathe", "lathe_work", "sewing", "fence", "petal_lamp", "shell_lamp", "spark_jar", "stove", "long_stove", "oven",
	"corner_sofa", "grand_piano", "tower_clock", "chandelier", "cafe_sign", "cafe_sign_body", "cafe_board", "cafe_pass", "cafe_icebox", "cafe_tank", "cafe_wanted", "heart_jar", "cafe_loft", "balcony_table",
	"music_box", "hand_crank", "spark_bank", "garden_pump", "purl_chime", "marm_kettle", "wick_globe", "moth_seat", "tuck_bench", "walnut_pool"] + ElectricData.KINDS + [ElectricData.BAR] + LivelyData.KINDS + [LivelyData.NEON + "_hung", CableData.HOUSE, ClawData.KIND] + FieldData.KINDS + FairData.KINDS
const TABS := ["Structure", "Docks", "Deck", "Under water", "Work", "Garden", "Home", "Power"]

const WOOD := Color("b98a5c")
const PALE := Color("d9b483")
const DARK := Color("7a5638")
const COPPER := Color("d98850")
const STONE := Color("8f9098")

static var _cache := {}


static func role(kind: String) -> String:
	match kind:
		"round_window", "glass_wall": return "window"
		"half_wall", "rope_rail", "buoy_rail", "flower_rail": return "rail"
		"walkway": return "floor"
		"gate": return "fence"
		"glass_floor": return "floor"
		"skylight": return "roof"
		"ramp": return "stairs"
		ReefHome.DOME, ReefHome.TUNNEL: return "pod"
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


## Below 10 m, rooms need plating from the wreck, and below 45 m warm stones.
static func cost_of(kind: String, level: int) -> Dictionary:
	var cost: Dictionary = LIST[kind].cost.duplicate()
	cost.merge(ReefHome.extra(kind, level))
	return cost


static func _cached(key: String, build: Callable) -> ArrayMesh:
	if not _cache.has(key):
		var k := MeshKit.new()
		build.call(k)
		_cache[key] = k.commit()
	return _cache[key]


## A piece on its own, for icons and for the one you're about to place.
static func sample(kind: String) -> ArrayMesh:
	if kind == OwnSeat.KIND:
		return OwnSeat.sample()
	if kind == PrintLooks.KIND:
		return PrintLooks.sample()
	if GiftThings.has(kind):
		return plain(kind)
	if DeckData.PIECES.has(kind) or DeckSets.LIST.has(kind):
		return DeckModels.sample(kind)
	if kind in RoomFurniture.PIECES:
		return RoomFurniture.sample(kind)
	if kind in Homely.NEW:
		return Homely.sample(kind)
	if kind in ["planter", "compost_bin", "scarecrow"]:
		return GardenLooks.sample(kind)
	if kind == Greenhouse.KIND:
		return GreenhouseLooks.sample()
	if kind in PowerLooks.NEW:
		return PowerLooks.sample(kind)
	if SeaPower.PIECES.has(kind):
		return SeaLooks.sample(kind)
	if kind in SeaAnimals.KINDS or kind in Garden.LOOSE:
		return SeaFarmLooks.sample(kind)
	if kind == "sea_glass_chime":
		return _cached("sea_glass_chime_sample", func(k: MeshKit) -> void: FindLooks.furniture(k, kind, true))
	match kind:
		"roof": return roof(0)
		"aquarium": return _cached("aquarium_sample", func(k: MeshKit) -> void:
			var d := Cute.fresh_tank()
			var a := Cute.tank_solid(d).surface_get_arrays(0)
			k.verts = a[Mesh.ARRAY_VERTEX]
			k.norms = a[Mesh.ARRAY_NORMAL]
			k.cols = a[Mesh.ARRAY_COLOR])
		"turbine": return _cached("turbine_sample", func(k: MeshKit) -> void:
			Workshop.build(k, kind)
			Workshop._blades(k, Vector3(0, 4.25, -0.4)))
		"castle": return Cute.castle({Vector3i.ZERO: 0})
		"dug": return _cached("dug_sample", func(k: MeshKit) -> void: _build_dug(k, 2 | 16, 1))
	return plain(kind)


static func plain(kind: String) -> ArrayMesh:
	return _cached(kind, func(k: MeshKit) -> void:
		_build(k, kind)
		if kind in PLUMP:
			k.soften())


static func _build(k: MeshKit, kind: String) -> void:
	if GoodsLooks.build(k, kind) or PrinterLooks.build(k, kind) or NightCards.build(k, kind) or GiftThings.build(k, kind) or StarScope.build(k, kind) or LittleNest.build(k, kind) or Bundles.build(k, kind) or GreatThings.build(k, kind) or GreatHoard.build(k, kind):
		return
	if DiveGear.PIECES.has(kind):
		DiveLooks.piece(k, kind)
		return
	if ReefFittings.build(k, kind):
		return
	if SaunaLooks.build(k, kind) or ZipLooks.build(k, kind) or WheelLooks.build(k, kind) or ArcadeLooks.build(k, kind):
		return
	if RoomFurniture.build(k, kind):
		return
	if HomeLooks.build(k, kind) or HiredLooks.build(k, kind) or GrandLooks.build(k, kind) or DeliveryLooks.build(k, kind) or PrintCounter.build(k, kind) or CableLooks.build(k, kind) or ClawLooks.build(k, kind):
		return
	if AnimalModels.build(k, kind):
		return
	if RaceLooks.build(k, kind):
		return
	if Waterworks.CAPACITY.has(kind):
		WaterLooks.build(k, kind)
		return
	if NeighbourLooks.build(k, kind) or PictureBox.build(k, kind) or CoupleThings.build(k, kind):
		return
	if IsleCraft.build(k, kind) or FindLooks.furniture(k, kind):
		return
	if LIST.has(kind) and LIST[kind].has("model"):
		ModModel.add(k, LIST[kind].model)
		return
	if SeaFarmLooks.build(k, kind) or CafeLooks.build(k, kind) or CafeLoftLooks.build(k, kind):
		return
	if KitchenLooks.build(k, kind):
		return
	if RoundLooks.build(k, kind) or TidyLooks.build(k, kind):
		return
	if MakingModels.shell(k, kind) or Homely.build(k, kind) or PowerLooks.build(k, kind) or Workshop.build(k, kind) or GardenLooks.build(k, kind) or GreenhouseLooks.build(k, kind) or OrchardLooks.build(k, kind) or FarmStandLooks.build(k, kind) or FieldLooks.build(k, kind) or DeepLooks.build(k, kind) or SeaLooks.build(k, kind):
		return
	match kind:
		"boat_dock", "boathouse", "walnut_pool", "houseboat_dock", "hazel_branch", "coconut_dock", "balloon_stage":
			ShipDock.model(k, kind)
		"floor":
			for i in 6:
				k.box(Vector3(0, -0.06, -1.25 + i * 0.5), Vector3(3.0, 0.12, 0.5), [WOOD, PALE, WOOD.darkened(0.08)][i % 3])
			for x: float in [-1.3, 1.3]:
				k.box(Vector3(x, -0.2, 0), Vector3(0.16, 0.18, 3.0), DARK)
		"hatch":
			var rim := 1.5 - HOLE
			var c := WOOD
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(s * (HOLE + rim * 0.5), -0.08, 0), Vector3(rim, 0.16, 3.0), c)
				k.box(Vector3(0, -0.08, s * (HOLE + rim * 0.5)), Vector3(HOLE * 2, 0.16, rim), c.lightened(0.05))
				k.box(Vector3(s * (HOLE + 0.05), 0.03, 0), Vector3(0.1, 0.08, HOLE * 2 + 0.2), PALE)
				k.box(Vector3(0, 0.03, s * (HOLE + 0.05)), Vector3(HOLE * 2 + 0.2, 0.08, 0.1), PALE)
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
		"window_pane":
			k.box(Vector3(0, 1.5, 0), Vector3(1.6, 1.2, 0.04), Color("bfeef2"))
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
		"flame":
			for i in 5:
				var a := i * TAU / 5.0
				k.rod(Vector3(cos(a) * 0.1, 0.0, sin(a) * 0.1), Vector3(cos(a) * 0.05, 0.42 + 0.12 * (i % 2), sin(a) * 0.05), 0.11, 0.0, 5, MeshKit.glow(Color("ff9a3c") if i % 2 else Color("ffd25e"), 1.0))
		"blade":
			k.rod(Vector3(0, 0, -0.02), Vector3(0, 0, 0.02), 0.36, 0.36, 12, Color("d5dce4"))
			for i in 12:
				var a := i * TAU / 12.0
				k.fin(Vector3(cos(a) * 0.34, sin(a) * 0.34, 0), Vector3(cos(a + 0.2) * 0.46, sin(a + 0.2) * 0.46, 0), Vector3(cos(a + 0.35) * 0.34, sin(a + 0.35) * 0.34, 0), Color("b9c3cf"))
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


## A room in the rock. Bits 0-3: open to that side. 4: no ceiling. 5: no floor. 6-9: rooms
## all around the corner between side n and the next, so no post. `look` varies the walls.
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
	return GardenLooks.crop(kind, stage)
