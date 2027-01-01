extends Node
## Everything one player keeps between sessions. Each player has their own.

signal changed
signal ate(what: String)
signal trophy_won(id: String)
signal rod_earned(id: String)

const ROD_FIELDS := ["charms", "rod_paint", "rods", "rod"]

var path := "user://save.json"
var player_name := ""
var color := 0
var look_of_me: Dictionary = Wardrobe.plain()
var owned: Array = []
var trophies: Array = []
var tally: Dictionary = {}
var unseen_clothes: Array = []
var last_address := ""
var money := 0
var line_level := 0
var tank_level := 0
var gear := {}
var gear_deal := {"now": 1, "back": 0, "ideas": []}      # what came back when gear got cheaper (GearSteps)
var dive_gear := DiveGear.tidy({})
var fishing_bait := ""
var glow_bait := 0
var companion := {}
var pet_care: Dictionary = {}
var pet_payment: Dictionary = {}
var fish_gifts := 0
var fish_on_offer := {}      # the last gift still waiting for the host
var bag: Array = []       # [{species, weight, value}]
var log_book := {}        # species index as text -> {count, best}
var missing_fish: Array = []     # bag records with a species ID in place of its number
var missing_fish_log := {}       # species ID -> {count, best}
var pack := {}            # item -> how many
var animal_baskets: Dictionary = {}
var tools: Array = ["rod"]
var hotbar: Array = ["rod", "", "", "", "", "", "", "", ""]
var hot := 0                 # which place is out
var food := 85.0          # 0..100
var drink := 85.0         # the same for water
var buffs := {}           # buff -> seconds left
var world_slot := 1
var last_played := {}            # {how: "alone" | "host" | "join", address, name}, for Resume
var host_with := {"max_players": 4, "password": ""}
var world_names: Array = ["World 1", "World 2", "World 3"]
var world_rules: Array = [{}, {}, {}]       # only what was changed from the usual
var rods := {Rods.FIRST: {"charms": [], "paint": ["", ""], "catches": 0}}
var rod := Rods.FIRST
# Keep the old fields as aliases for the selected rod.
var charms: Array:
	get:
		return rods[rod].charms
	set(value):
		rods[rod].charms = value
var rod_paint: Array:
	get:
		return rods[rod].paint
	set(value):
		rods[rod].paint = value
var kitchen_learned := {}
var plant_names := {}               # what plants of one's own were called where one met them
var kitchen_payment := {}
var islander_book: Dictionary = {}
var islander_payment: Dictionary = {}
var islander_parcels: Dictionary = {}
var islander_credit := 0
var finds_pages: Dictionary = {}
var finds_delivered: Dictionary = {}
var finds_parcels: Array = []
var finds_payment: Dictionary = {}
var bowl_fish: Array = []        # small live fish carried home from the Walnut's bowl
var neighbour_book: Dictionary = {}
var neighbour_payment: Dictionary = {}
var neighbour_deliveries: Dictionary = {}
var race_bests: Dictionary = {}
var contest_receipts: Dictionary = {}
var contest_ribbons: Dictionary = {}
var halls: Array = []     # caves we've set foot in, for the map
var servers: Array = []          # [{name, address}]
var mod_sources: Array = []      # addresses of mod lists
var mods_on: Array = []
var mod_scripts: Array = []      # mods allowed to run their own code here
var token := ""                  # proves to a server that we're the same player as last time
var strangers := {}              # pack items from mods that aren't loaded right now
var room_finishes: Dictionary = {}
var pack_slots: Array = []       # where things sit in the pack: PackOrder
var pictures: Array = []             # the ones you were in, newest first (PictureBox)
var tidy_away: Dictionary = {}       # what "put away" sent off, until the host has answered (Tidy)
var pocket_jars: Array = []          # sparks in each pocket jar we carry (PocketJars)
var springs_found: Array = []        # names of the warm springs we've been to (WarmSprings)
var hand_over: Dictionary = {}       # what we handed a friend, until the host has settled it
var cafe_paid: Dictionary = {}       # what we've had from tills, for each world (Cafe)
var cafe_served := 0
var cafe_tray: Array = []            # plates on our serving tray
var pair: Dictionary = {}            # who we belong with (Pairs)
var pairs_paid: Array = []           # the ones we gave our keepsake for
var pairs_over: Array = []           # and the ones that have ended
var love_notes: Array = []           # notes we found and kept
var nights: Dictionary = {"seen": {}, "owed": [], "globe": false}       # the night places we have watched (Nights)
var gift_book: Dictionary = {}       # presents we let go of until the host has them (Gifts)
var play_book: Dictionary = {}       # the song and the kite chosen last (PlayThings)
var crumpet: Dictionary = {"met": false, "fed": 0}       # the old turtle and us (CrumpetData)
var stars: Dictionary = {"found": [], "owed": false}     # the star pictures we have found (StarSky)
var legends: Dictionary = {"hat": []}                    # what the six old ones have of ours (Legends)
var guest := false               # playing with a pack the server keeps
var _home := {}
var _dirty := false
var _flush_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Updates.relaunching:
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			path = arg.trim_prefix("--save=")
	load_file()
	if player_name.is_empty():
		player_name = OS.get_environment("USER").left(16).capitalize()
	if player_name.is_empty():
		player_name = "Angler"
	if token.length() < 32:
		token = Crypto.new().generate_random_bytes(24).hex_encode()
		store(false)


func line_length() -> float:
	return gear_value("line")


func tank_seconds() -> float:
	var t := gear_value("tank")
	if buffs.has("lungs"):
		t *= 1.33
	return t * (0.6 if food <= 0.0 else 1.0)


# The pack

func slots() -> int:
	return int(gear_value("pack"))


static func slots_used(items: Dictionary) -> int:
	var n := 0
	var charts := 0
	for id: String in items:
		if FindData.is_chart(id):
			charts += int(items[id])
		else:
			n += ceili(items[id] / float(Items.STACK))
	return n + ceili(charts / float(Items.STACK))


func count(id: String) -> int:
	if id == AnimalHome.BASKET:
		return AnimalHome.basket_cards(animal_baskets)
	if id.begins_with("fish:"):
		var kind := id.trim_prefix("fish:")
		return bag.filter(func(f: Dictionary) -> bool: return kind == "any" or int(f.species) == kind.to_int()).size()
	if id == "glow_bait":
		return glow_bait
	return pack.get(id, 0)


func has_all(cost: Dictionary) -> bool:
	for id: String in cost:
		if Honey.count(id, count) < cost[id]:
			return false
	return true


func room_for(items: Dictionary) -> bool:
	var after := pack.duplicate()
	for id: String in items:
		if id != "glow_bait" and not Items.is_gear(id):
			after[id] = after.get(id, 0) + items[id]
	return slots_used(after) <= slots()


func give(items: Dictionary) -> void:
	for id: String in items:
		if Items.is_gear(id):
			if not tools.has(id):
				tools.append(id)
				Hotbar.add_tool(id)
		elif id == "glow_bait":
			glow_bait += int(items[id])
		elif Present.known(id) and id != AnimalHome.BASKET:
			pack[id] = int(pack.get(id, 0)) + int(items[id])
			if pack[id] == int(items[id]) and not id in Hotbar.STUFF:
				Hotbar.add(id)
		else:
			strangers[id] = int(strangers.get(id, 0)) + int(items[id])
	touch()


## Takes the whole cost, or nothing.
func take(cost: Dictionary, fish_taken: Array = []) -> bool:
	if cost.has(AnimalHome.BASKET):
		return false
	if not has_all(cost):
		return false
	cost = Honey.settle(cost, count)      # any honey pays for honey
	var after := bag
	var caught: Array = []
	var keys := cost.keys()
	keys.sort()      # Use specific fish first if the recipe also takes any fish.
	for id: String in keys:
		if not id.begins_with("fish:"):
			continue
		if caught.is_empty():
			after = bag.duplicate()
		var kind := id.trim_prefix("fish:")
		for i in int(cost[id]):
			var pick := _cheapest_fish(after, kind)
			if pick < 0:
				return false
			caught.append(after.pop_at(pick))
	bag = after
	fish_taken.append_array(caught)
	for id: String in cost:
		if id.begins_with("fish:"):
			continue
		elif id == "glow_bait":
			glow_bait -= int(cost[id])
		else:
			pack[id] -= int(cost[id])
			if pack[id] <= 0:
				pack.erase(id)
	touch()
	return true


static func _cheapest_fish(from: Array, kind: String) -> int:
	# The cheapest ones go in the pot.
	var pick := -1
	for j in from.size():
		if (kind == "any" or int(from[j].species) == kind.to_int()) and (pick < 0 or from[j].value < from[pick].value):
			pick = j
	return pick


## The best version of a tool we own, or "".
func tool_for(slot: String) -> String:
	if GearSteps.TOOL_NAMES.has(slot) and gear_level(slot) > 0:
		return GearSteps.TOOL_NAMES[slot][gear_level(slot)]
	for id: String in Items.TOOLS:
		if Items.TOOLS[id].get("better", "") == slot and tools.has(id):
			return id
	return slot if tools.has(slot) else ""


func eat(id: String) -> bool:
	var it: Dictionary = Items.LIST.get(id, {})
	if not it.has("food") or pack.get(id, 0) < 1:
		return false
	take({id: 1})
	feed(id)
	return true


## A shared plate applies the same food effects as a meal from your pack.
func feed(id: String) -> void:
	var it: Dictionary = Items.LIST[id]
	food = minf(100.0, food + it.food)
	drink = minf(100.0, drink + float(it.get("drink", 0.0)))
	if it.has("buff"):
		buffs[it.buff] = maxf(buffs.get(it.buff, 0.0), Cosy.meal_seconds(it.get("buff_seconds", Items.BUFF_SECONDS)))
	ate.emit(id)


func buy_seeds(id: String) -> bool:
	if money < Items.SEED_PRICES[id] or not room_for({id: 1}):
		return false
	money -= Items.SEED_PRICES[id]
	give({id: 1})
	return true


## How this player and their rod look to everyone else.
func look() -> Dictionary:
	var style: Dictionary = rods[rod]
	return {"rod": rod, "charms": charms.duplicate(), "paint": rod_paint.duplicate(),
		"growth": _rod_growth(rod, style.catches), "character": _wearable_look(look_of_me)}


static func _rod_growth(id: String, catches: int) -> int:
	if Rods.LIST[id].get("special", "") != "grow":
		return 0
	return 2 if catches >= Rods.FLOWER_AT else int(catches >= Rods.LEAF_AT)


func equip_rod(id: String) -> bool:
	if not rods.has(id) or rod == id:
		return false
	rod = id
	store()
	Net.show_look()
	return true


func buy_rod(id: String) -> bool:
	var price: int = Rods.LIST.get(id, {}).get("price", 0)
	if price <= 0 or rods.has(id) or money < price:
		return false
	tally["money"] = maxf(tally.get("money", 0), money)
	money -= price
	_add_rod(id)
	store()
	return true


func craft_rod(id: String) -> bool:
	var cost: Dictionary = Rods.LIST.get(id, {}).get("cost", {})
	if cost.is_empty() or rods.has(id) or not has_all(cost):
		return false
	_add_rod(id)
	take(cost)
	store()
	return true


func _add_rod(id: String) -> void:
	rods[id] = {"charms": [], "paint": ["", ""], "catches": 0}


func _check_rod_rewards() -> void:
	for id: String in Rods.LIST:
		if rods.has(id):
			continue
		var spec: Dictionary = Rods.LIST[id]
		var earned := trophies.has(spec.get("trophy", ""))
		var caught: bool = spec.has("catch") and tally.get("caught:" + str(spec.catch), 0) > 0
		if earned or caught:
			_add_rod(id)
			rod_earned.emit(id)


func note_rod_catch(id: String, amount: int) -> void:
	if not rods.has(id) or Rods.LIST[id].get("special", "") != "grow":
		return
	var style: Dictionary = rods[id]
	var before := _rod_growth(id, style.catches)
	style.catches = mini(style.catches + amount, Rods.FLOWER_AT)
	if id == rod and _rod_growth(id, style.catches) != before:
		Net.show_look()


## Read only known rods, and only their saved style and growth.
static func tidy_rods(raw: Variant) -> Dictionary:
	var clean := {Rods.FIRST: {"charms": [], "paint": ["", ""], "catches": 0}}
	if raw is Dictionary:
		for id: String in Rods.LIST:
			var style: Variant = raw.get(id)
			if style is Dictionary:
				var count: Variant = style.get("catches", 0)
				var catches := 0
				if (count is int or count is float) and is_finite(float(count)):
					catches = int(clampf(count, 0, Rods.FLOWER_AT))
				clean[id] = Net.tidy_rod_style(style)
				clean[id].catches = catches
	return clean


func can_wear(id: String) -> bool:
	if id.is_empty():
		return true
	if Legends.has_hat(id):
		return false                 # somebody else is wearing it
	var piece: Dictionary = Wardrobe.CLOTHES.get(id, {})
	if piece.is_empty():
		return false
	if piece.has("islander") or piece.has("neighbour") or piece.has("keepsake"):
		return id in owned
	if piece.has("trophy") and trophies.has(piece.trophy):
		return true
	return owned.has(id) if piece.has("price") else not piece.has("trophy")


func _wearable_look(raw: Variant) -> Dictionary:
	var clean := Wardrobe.tidy(raw)
	for slot: String in clean.wear.keys():
		if not can_wear(clean.wear[slot][0]):
			clean.wear.erase(slot)
	return clean


func set_look(raw: Dictionary) -> void:
	var clean := _wearable_look(raw)
	if clean == look_of_me:
		return
	look_of_me = clean
	color = look_of_me.fur
	store()
	Net.show_look()


func buy_clothes(id: String, dye: int) -> bool:
	var piece: Dictionary = Wardrobe.CLOTHES.get(id, {})
	if not piece.has("price") or can_wear(id) or money < int(piece.price):
		return false
	tally["money"] = maxf(tally.get("money", 0), money)
	money -= int(piece.price)
	owned.append(id)
	var next := look_of_me.duplicate(true)
	next.wear[piece.slot] = [id, dye]
	set_look(next)
	return true


## The new pieces of one kind, or of all kinds, that nobody has looked at yet.
func new_clothes(slot := "") -> Array:
	var out := []
	for id: Variant in unseen_clothes:
		if Wardrobe.CLOTHES.has(id) and not id in out and slot in ["", Wardrobe.CLOTHES[id].slot]:
			out.append(id)
	return out


func see_clothes(seen: Array) -> void:
	if not seen.is_empty():
		unseen_clothes = unseen_clothes.filter(func(id: Variant) -> bool: return not id in seen)
		touch()


func tally_up(what: String, by := 1) -> void:
	if by <= 0:
		return
	tally[what] = float(tally.get(what, 0)) + by
	_check_trophies()
	touch()


func tally_most(what: String, value: float) -> void:
	if not is_finite(value) or value <= float(tally.get(what, 0)):
		return
	tally[what] = value
	_check_trophies()
	touch()


func _check_trophies() -> void:
	for id: String in Wardrobe.TROPHIES:
		var trophy: Dictionary = Wardrobe.TROPHIES[id]
		if not trophies.has(id) and tally.get(trophy.count, 0) >= trophy.goal:
			trophies.append(id)
			unseen_clothes.append_array(Wardrobe.rewards(id))
			trophy_won.emit(id)
	_check_rod_rewards()


func _count_fish(id: String, weight: float, amount: int) -> void:
	var key := "caught:" + id
	tally[key] = float(tally.get(key, 0)) + amount
	tally["caught"] = float(tally.get("caught", 0)) + amount
	tally["kilos"] = maxf(tally.get("kilos", 0), weight)


func _count_kinds() -> void:
	var kinds := 0
	for fish: Dictionary in FishDB.LIST.slice(0, int(Wardrobe.TROPHIES.all_kinds.goal)):
		if tally.get("caught:" + str(fish.id), 0) > 0:
			kinds += 1
	tally["kinds"] = float(kinds)


func _old_catches(data: Dictionary) -> void:
	var ids: Array = data.get("fish_ids", FishDB.ids())
	for key: String in data.get("log_book", {}):
		if not key.is_valid_int() or key.to_int() < 0 or key.to_int() >= ids.size():
			continue
		var entry: Variant = data.log_book[key]
		if entry is Dictionary and int(entry.get("count", 0)) > 0:
			_count_fish(str(ids[key.to_int()]), float(entry.get("best", 0)), int(entry.count))
	_count_kinds()


## For things that change often: tells the screen now, writes the file soon.
func touch() -> void:
	changed.emit()
	if not _dirty:
		_dirty = true
		_flush_left = 1.5


func _process(delta: float) -> void:
	if _dirty:
		_flush_left -= delta
		if _flush_left <= 0.0:
			store(false)


func _exit_tree() -> void:
	if _dirty:
		store(false)


func add_fish(species: int, weight: float, clean := false) -> bool:
	## Returns true the first time a species is caught.
	_bag_fish(species, weight, clean)
	var key := str(species)
	var first := not log_book.has(key)
	if first:
		log_book[key] = {"count": 0, "best": 0.0}
	log_book[key]["count"] += 1
	log_book[key]["best"] = maxf(log_book[key]["best"], weight)
	var id: String = FishDB.get_species(species).id
	var new_kind := not tally.has("caught:" + id)
	_count_fish(id, weight, 1)
	if new_kind:
		_count_kinds()
	store()
	return first


func receive_fish(species: int, weight: float) -> void:
	_bag_fish(species, weight)
	store()


func _bag_fish(species: int, weight: float, clean := false) -> void:
	var value := FishDB.value_of(species, weight)
	var bonus := maxi(1, roundi(value * 0.08)) if clean and value > 0 else 0
	bag.append({"species": species, "weight": weight, "value": value + bonus})


func bag_value() -> int:
	var total := 0
	for f: Dictionary in bag:
		total += int(f["value"])
	return total


## `extra` is what the shop adds today (ShopDay), counted as earned like the rest.
func sell_all(extra := 0) -> int:
	var total := bag_value() + maxi(0, extra) if not bag.is_empty() else 0
	money += total
	bag.clear()
	if total > 0:
		tally["sold"] = float(tally.get("sold", 0)) + total
	store()
	return total


func gear_level(id: String) -> int:
	if id == "line":
		return GearSteps.limit(id, line_level)
	if id == "tank":
		return GearSteps.limit(id, tank_level)
	var level: int = gear.get(id, 0)
	var old: Array = GearSteps.OLD_TOOLS.get(id, [])
	if not old.is_empty() and tools.has(old[0]):
		level = maxi(level, old[1])
	return GearSteps.limit(id, level)


func gear_value(id: String) -> float:
	return GearSteps.value(id, gear_level(id))


## What we have under Gear right now, for taking a purchase back: see return_gear.
func gear_now() -> Dictionary:
	return {"line": line_level, "tank": tank_level, "gear": gear.duplicate(), "tools": tools.duplicate()}


## The last thing bought goes back, at the same counter and for the same price. `was`: gear_now() before it.
func return_gear(id: String, was: Dictionary) -> bool:
	if gear_level(id) < 1:
		return false
	var step: Array = GearSteps.steps(id)[gear_level(id)]
	var now := gear_now()
	_wear(was)
	if not room_for(GearSteps.parts(step)):          # it was a bigger pack, and it's full
		_wear(now)
		return false
	money += int(step[1])
	give(GearSteps.parts(step))
	store()
	return true


func _wear(what: Dictionary) -> void:
	line_level = what.line
	tank_level = what.tank
	gear = what.gear.duplicate()
	tools = what.tools.duplicate()


func buy_gear(id: String) -> bool:
	if not GearSteps.LIST.has(id):
		return false
	var level := gear_level(id) + 1
	var steps := GearSteps.steps(id)
	if level >= steps.size():
		return false
	var step: Array = steps[level]
	if money < int(step[1]) or not take(GearSteps.parts(step)):
		return false
	money -= int(step[1])
	match id:
		"line": line_level = level
		"tank": tank_level = level
		_: gear[id] = level
	var old: Array = GearSteps.OLD_TOOLS.get(id, [])
	var tool := "can" if id == "can" else ""
	if not old.is_empty() and level == int(old[1]):
		tool = old[0]
	if GearSteps.TOOL_NAMES.has(id):
		tool = GearSteps.TOOL_NAMES[id][level]
	if not tool.is_empty() and not tools.has(tool):
		tools.append(tool)
	store()
	return true


func buy_line() -> bool:
	return buy_gear("line")


func buy_tank() -> bool:
	return buy_gear("tank")


func pick_bait(id: String) -> void:
	if id.is_empty() or Baits.LIST.has(id) and tools.has(id) or Legends.is_treat(id) and count(id) > 0:
		fishing_bait = id
		touch()


func fish_room() -> int:
	return maxi(0, int(gear_value("box")) - bag.size() - int(not fish_on_offer.is_empty()))


func change_bait(amount: int) -> void:
	glow_bait = maxi(0, glow_bait + amount)
	store()


const FISH_FIELDS := ["missing_fish", "missing_fish_log"]
## What each part of the game keeps for a player, listed next to its own code.
const PART_FIELDS := FISH_FIELDS + RoomFinishes.FIELDS + AnimalHome.FIELDS + Cookbook.FIELDS + FindData.FIELDS + NeighbourBook.FIELDS + RaceProfile.FIELDS + PetCatalogue.FIELDS + DiveGear.FIELDS + SubTools.FIELDS + PackOrder.FIELDS + HandOver.FIELDS + PictureBox.FIELDS + Tidy.FIELDS + SeaPower.FIELDS + CafeData.FIELDS + Nights.FIELDS + Present.FIELDS + PlayThings.FIELDS + CrumpetData.FIELDS + GearSteps.FIELDS + StarSky.FIELDS + Legends.FIELDS + OwnPlants.FIELDS
const FIELDS := ["player_name", "color", "look_of_me", "owned", "trophies", "tally", "unseen_clothes", "last_address", "money", "line_level", "tank_level", "gear", "fishing_bait", "glow_bait", "bag", "companion", "fish_gifts", "log_book", "pack", "tools", "hotbar", "hot", "food", "drink", "buffs", "world_slot", "world_names", "world_rules", "last_played", "host_with", "halls", "charms", "rod_paint", "rods", "rod", "servers", "mod_sources", "mods_on", "mod_scripts", "token", "strangers", "islander_book", "islander_payment", "islander_parcels", "islander_credit"] + PART_FIELDS + Pairs.FIELDS
## What a server may keep for us. The rest is about this computer.
const PROFILE := ["money", "line_level", "tank_level", "gear", "fishing_bait", "glow_bait", "bag", "companion", "fish_gifts", "log_book", "pack", "tools", "hotbar", "hot", "food", "drink", "buffs", "halls", "charms", "rod_paint", "rods", "rod", "strangers", "islander_book", "islander_payment", "islander_parcels", "islander_credit"] + PART_FIELDS


func profile() -> Dictionary:
	var out := {"fish_ids": FishDB.ids()}
	for f: String in PROFILE:
		out[f] = get(f)
	out["bag"] = _bag_for_save()
	return out.duplicate(true)


## Play with a pack that lives on the server. Ours waits at home.
func lend(given: Dictionary) -> void:
	if not guest:                # a second pack from a server never replaces ours
		store(false)
		DirAccess.copy_absolute(path, path + ".home")        # and there's a copy, just in case
		_home = profile()
	guest = true
	var fresh: Node = get_script().new()
	for f: String in PROFILE:
		if f not in ROD_FIELDS:
			set(f, fresh.get(f))
	fresh.free()
	_take_in(given)
	_check_rod_rewards()
	tally_most("money", money)
	changed.emit()


func come_home() -> void:
	if guest:
		guest = false
		_take_in(_home)
		_check_rod_rewards()
		_home = {}
		changed.emit()


func store(tell := true) -> void:
	_dirty = false
	if Updates.relaunching:
		return
	tally["money"] = maxf(tally.get("money", 0), money)
	_check_trophies()
	if tell:
		changed.emit()
	if guest:
		Net.keep_profile()
	var data := {"fish_ids": _home.get("fish_ids", FishDB.ids())}
	for f: String in FIELDS:
		data[f] = _home[f] if guest and _home.has(f) else get(f)
	if not guest:
		data["bag"] = _bag_for_save()
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write the save: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	DirAccess.rename_absolute(tmp, path)


func _bag_for_save() -> Array:
	return bag if fish_on_offer.is_empty() else bag + [fish_on_offer]


func load_file() -> void:
	if Updates.relaunching or not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is not Dictionary:
		push_warning("The save at %s can't be read; keeping a copy and starting fresh" % path)
		DirAccess.copy_absolute(path, path + ".broken")
		return
	Settings.adopt(data)
	for f: String in FIELDS:
		if data.has(f) and f not in PROFILE and f != "look_of_me":
			set(f, type_convert(data[f], typeof(get(f))))
	world_slot = clampi(world_slot, 1, 3)
	if last_played.get("how", "alone") != "join":
		last_played.get_or_add("slot", world_slot)
	if world_names.size() != 3 or not world_names.all(func(n: Variant) -> bool: return n is String):
		world_names = ["World 1", "World 2", "World 3"]
	if world_rules.size() != 3 or not world_rules.all(func(n: Variant) -> bool: return n is Dictionary):
		world_rules = [{}, {}, {}]
	host_with = {"max_players": clampi(int(host_with.get("max_players", 4)), 2, 32), "password": str(host_with.get("password", ""))}
	_take_in(data)
	# Who we belong with is ours, whichever server keeps the pack.
	pair = Pairs.tidy(pair)
	pairs_paid = pairs_paid.filter(func(id: Variant) -> bool: return Pairs.is_id(id))
	pairs_over = pairs_over.filter(func(id: Variant) -> bool: return Pairs.is_id(id))
	love_notes = Pairs.tidy_notes(love_notes)
	if not data.has("tally"):
		tally = {}
		_old_catches(data)
	for key: Variant in tally.keys():
		var value: Variant = tally[key]
		if key is String and (value is int or value is float) and is_finite(float(value)):
			tally[key] = maxf(0.0, value)
		else:
			tally.erase(key)
	tally["money"] = maxf(tally.get("money", 0), money)
	var old_trophy_count := trophies.size()
	var old_rod_count := rods.size()
	_check_trophies()
	var old_look := Wardrobe.plain()
	old_look.fur = posmod(color, 6)
	look_of_me = _wearable_look(data.get("look_of_me", old_look))
	color = look_of_me.fur
	if is_inside_tree() and (not data.has("tally") or not data.has("look_of_me") or trophies.size() != old_trophy_count or rods.size() != old_rod_count or not data.has("rods")):
		touch()


## Reads the parts of a save that are about the player, whoever kept it.
func _take_in(data: Dictionary) -> void:
	kitchen_learned = {}
	kitchen_payment = {}
	RaceProfile.tidy(data)
	missing_fish = []
	missing_fish_log = {}
	for f: String in PROFILE:
		if data.has(f) and f not in ROD_FIELDS:
			set(f, type_convert(data[f], typeof(get(f))))
	rods = tidy_rods(data.get("rods"))
	var picked: Variant = data.get("rod")
	rod = picked if picked is String and rods.has(picked) else Rods.FIRST
	if not data.get("rods") is Dictionary:
		var style := Net.tidy_rod_style({"charms": data.get("charms"), "paint": data.get("rod_paint")})
		charms = style.charms
		rod_paint = style.paint
	kitchen_learned = Cookbook.tidy_book(kitchen_learned)
	for f: String in FindData.FIELDS:
		if not data.has(f):
			set(f, [] if f == "finds_parcels" else {})
	neighbour_book = NeighbourBook.tidy(data.get("neighbour_book"))
	neighbour_payment = NeighbourBook.tidy_receipts(data.get("neighbour_payment"), true)
	neighbour_deliveries = NeighbourBook.tidy_receipts(data.get("neighbour_deliveries"), false)
	islander_book = IsleBook.tidy(data.get("islander_book", {}))
	islander_payment = IsleBook.tidy_payments(data.get("islander_payment", {}))
	islander_credit = IsleBook.number(data.get("islander_credit"), 0, 1_000_000_000)
	animal_baskets = AnimalHome.clean_baskets(data.get("animal_baskets"))
	companion = Companion.tidy(companion)
	pet_care = PetCatalogue.clean_care(data.get("pet_care"))
	pet_payment = PetPayments.tidy(data.get("pet_payment"))
	hand_over = HandOver.tidy(data.get("hand_over"))
	gift_book = Present.tidy(data.get("gift_book"))
	play_book = PlayThings.tidy(data.get("play_book"))
	pictures = PictureBox.tidy_all(data.get("pictures"))
	springs_found = WarmSprings.tidy(data.get("springs_found"))
	pocket_jars = PocketJars.tidy(data.get("pocket_jars"))
	nights = Nights.tidy(data.get("nights"))
	crumpet = CrumpetData.tidy(data.get("crumpet"))
	stars = StarSky.tidy(data.get("stars"))
	legends = Legends.tidy(data.get("legends"))
	plant_names = OwnPlants.tidy_names(data.get("plant_names"))
	cafe_paid = CafeData.tidy_paid(data.get("cafe_paid"))
	cafe_served = maxi(0, cafe_served)
	fish_gifts = clampi(fish_gifts, 0, 2)
	GearSteps.settle(self, data)
	line_level = GearSteps.limit("line", int(clampf(float(line_level), 0, GearSteps.steps("line").size() - 1)))
	tank_level = GearSteps.limit("tank", int(clampf(float(tank_level), 0, GearSteps.steps("tank").size() - 1)))
	gear = GearSteps.tidy(gear)
	dive_gear = DiveGear.tidy(data.get("dive_gear"))
	if dive_gear.bottle_held:
		dive_gear.bottle_held = false
		pack["air_bottle"] = maxi(0, int(pack.get("air_bottle", 0))) + 1
	if not Baits.LIST.has(fishing_bait) or not tools.has(fishing_bait):
		fishing_bait = ""
	tools = tools.filter(func(t: Variant) -> bool: return t is String)
	if not tools.has("rod"):
		tools.push_front("rod")
	remap_fish(data.get("fish_ids", FishDB.ids().slice(0, 7)))
	remap_items()
	if data.get("hotbar") is Array:
		Hotbar.tidy()
	else:
		Hotbar.first_fill()


func remap_items() -> void:
	# JSON only knows decimals. Things from mods that are switched off wait aside.
	Present.meet(strangers)
	Present.meet(pack)
	for id: String in strangers.keys():
		if Items.LIST.has(id):
			pack[id] = int(pack.get(id, 0)) + int(strangers[id])
			strangers.erase(id)
	for id: String in pack.keys():
		if int(pack[id]) <= 0:
			pack.erase(id)
		elif Items.LIST.has(id):
			pack[id] = int(pack[id])
		else:
			strangers[id] = int(strangers.get(id, 0)) + int(pack[id])
			pack.erase(id)


func remap_fish(was: Array) -> void:
	var ids := FishDB.ids()
	var bagged: Array = []
	var waiting: Array = []
	for f: Variant in bag + missing_fish:
		if f is not Dictionary or not f.has("species"):
			continue
		var id := _saved_species(f.species, was, ids)
		if id.is_empty():
			continue
		var n := ids.find(id)
		var record: Dictionary = f.duplicate()
		record.species = n if n >= 0 else id
		if n >= 0:
			bagged.append(record)
		else:
			waiting.append(record)
	bag = bagged
	missing_fish = waiting

	var entries := missing_fish_log.duplicate()
	for key: String in log_book:
		if key.is_valid_int() and log_book[key] is Dictionary:
			var id := _saved_species(key.to_int(), was, ids)
			if not id.is_empty():
				entries[id] = log_book[key]
	var book := {}
	for id: String in entries.keys():
		var n := ids.find(id)
		if n >= 0 and entries[id] is Dictionary:
			book[str(n)] = entries[id]
			entries.erase(id)
	log_book = book
	missing_fish_log = entries

	for id: String in Rods.LIST:
		var spec: Dictionary = Rods.LIST[id]
		if spec.has("catch") and not rods.has(id):
			var kind := ids.find(spec.catch)
			var count: Variant = log_book.get(str(kind), {}).get("count", 0)
			if (count is int or count is float) and count > 0:
				_add_rod(id)


static func _saved_species(value: Variant, was: Array, ids: Array) -> String:
	if value is String:
		return value
	if value is int or value is float:
		var n := int(value)
		if n >= 0 and n < was.size():
			return str(was[n])
		if n >= 0 and n < ids.size():
			return ids[n]
	return ""
