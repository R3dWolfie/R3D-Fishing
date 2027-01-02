class_name MakeSearch
extends RefCounted
## What somebody means by a word in the search field. "water" finds everything that gives water, "chair"
## everything one can sit on, whatever its name is. A word that stands for nothing looks in the
## names, and after that in what things say about themselves.

## Words people type -> what belongs to them: ids, parts of a name after a *, "+" for a property of a piece.
const TOPICS := [
	["water drink drinks thirst thirsty fresh watering", "barrel sun_still water_filter water_tank can sprinkler"],
	["chair chairs seat seats sit sitting sofa couch bench benches stool stools furniture", "+seat chair bench rocking_chair stool sofa cove_picnic deck_bed hot_tub *chair tuck_bench *seat *stool *sofa"],
	["table tables desk counter counters", "*table *counter cushion_table cove_picnic neighbour_plan_fig marm_kettle half_wall wall_shelf"],
	["light lights lamp lamps lantern lanterns lighting glow bright candle candles", "*lamp *light *lantern *candle *candles fireplace chandelier neon_sign wick_globe campfire clam_light"],
	["bed beds sleep sleeping", "bed big_bed bunk_bed deck_bed hammock little_basket little_raft"],
	["storage store chest chests box boxes keep shelf shelves container", "+store *shelf *shelves chest parts_shelf big_pack tool_wall fish_barrel company_warehouse basket_line bookshelf neighbour_plan_briar"],
	["food eat cook cooking kitchen meal hungry hunger stove oven", "campfire *stove *oven fryer coffee_machine coffee_bar foam_jug waffle_iron popcorn_cart drying_rack kitchen chopping_board mixing_bowl flour_mill spark_mill cafe_icebox big_fridge dishwasher goods_pot goods_barrel tea_corner grilled_fish baked_potato glowcap_skewer fish_stew eel_noodles grump_chili lantern_soup pumpkin_pie salted_fish roast_carrot pea_bowl"],
	["power electric electricity spark sparks energy battery cable", "hand_crank sunflower_panel turbine tide_wheel spark_jar wire_post power_cable power_switch dusk_sensor scrap_pot sun_leaf spring_cap granny_jar home_dial warm_kettle cable_house"],
	["farm farming garden plant plants planting grow growing crop crops seed seeds", "planter reef_planter grow_shelf greenhouse flower_bed field_row sprinkler compost_bin scarecrow hoe can windup_mole windup_snail tractor_shed packing_table farm_stand mussel_rope coral_pot water_tank barrel"],
	["fish fishing bait catch", "*fish set_fishing rod_holder pier_lamp bait_hut trap lure aquarium tank fish_pen fish_feeder drying_rack trophy turned_rod bait_hut"],
	["boat boats ship ships submarine dock docks sail", "boat_dock boathouse walnut_pool houseboat_dock hazel_branch coconut_dock balloon_stage landing ship_bottle delivery_crate"],
	["decor decoration decorations decorate pretty nice cute", "*picture *rug *chime *curtains *wreath *mirror *plant *lights vase pot tugboat figurine plush bunting flag_post wall_shelf keepsake_shelf arch rose_trellis ship_bottle winter_tree neon_sign"],
	["window windows glass", "*window glass_wall glass_floor skylight glass_tunnel glass greenhouse"],
	["floor floors ground path", "floor glass_floor walkway landing stepping_stones shell_path *rug ramp"],
	["wall walls fence fences rail rails railing", "*wall fence gate rail rope_rail wall_lantern room_screen kelp_hedge"],
	["stair stairs ladder up", "stairs ramp hatch landing cafe_loft zip_post"],
	["fire warm heat heater heating", "campfire fireplace warm_basket *stove barrel_sauna hot_tub kiln neighbour_plan_mica"],
	["music song songs instrument sound", "record_player jukebox grand_piano cafe_stage *chime *bell neighbour_plan_kip"],
	["game games play fun arcade toy toys", "arcade_hook arcade_crabs claw_machine ferris_wheel zip_post splash_chute bucket tugboat plush windup_crab windup_snail windup_mole"],
	["restaurant cafe guests guest customers", "cafe_sign cafe_board cafe_pass cafe_icebox cafe_lantern cafe_tank cafe_loft cafe_wanted cafe_stage balcony_table dinner_table long_stove nut_belt nut_belt_long scoop_bar coffee_bar foam_jug coffee_machine train_station train_rail train_corner jukebox"],
	["money sell selling shop earn", "farm_stand print_counter scoop_bar coffee_bar cafe_sign claw_machine ferris_wheel arcade_hook arcade_crabs delivery_crate packing_table company_sign cable_house"],
	["pet pets animal animals", "duck_house otter_den bee_hive bee_house bird_house frog_pond fish_pen snail_house little_basket little_raft"],
	["air breathe breathing oxygen", "air_bell bubble_fish bell_line rebreather pod big_dome"],
	["underwater diving dive sea", "pod big_dome glass_tunnel sea_door splash_chute bubble_window fish_feeder home_lantern bell_line air_bell flippers rebreather"],
	["machine machines automatic automation auto helper helpers robot", "windup_crab windup_snail windup_mole basket_line line_post drift_cradle sawbench printer cnc lathe winder shop_printer sprinkler"],
	["tool tools", "axe pick hammer hoe can bucket brush copper_axe copper_pick tool_wall workbench"],
	["metal ore melt smelt furnace", "kiln sunfurnace copper glass charcoal"],
	["wood planks plank log", "plank sawbench drift_cradle axe workbench"],
]


## Does this thing belong to what was typed?
static func finds(typed: String, id: String, title: String, about: String) -> bool:
	typed = typed.strip_edges().to_lower()
	if typed.is_empty() or title.to_lower().contains(typed):
		return true
	var topics := _topics(typed)
	if topics.is_empty():
		return typed.length() >= 4 and about.to_lower().contains(typed)
	var kind := PieceItems.kind_of(id) if PieceItems.is_one(id) else id
	var words := title.to_lower()
	for row: Array in topics:
		for what: String in (row[1] as String).split(" "):
			if what == kind or what.begins_with("*") and (words.ends_with(what.substr(1)) or words.contains(what.substr(1) + " ")):
				return true
			if what.begins_with("+") and Pieces.LIST.get(kind, {}).has(what.substr(1)):
				return true
	return false


## The start of a word will do from the third letter on.
static func _topics(typed: String) -> Array:
	return TOPICS.filter(func(row: Array) -> bool:
		return Array((row[0] as String).split(" ")).any(func(w: String) -> bool: return w == typed or typed.length() >= 3 and w.begins_with(typed)))
