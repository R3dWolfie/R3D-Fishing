extends Node
## Everything one player keeps between sessions. Each player has their own.

signal changed
signal ate(what: String)

const LINES := [15.0, 35.0, 65.0]
const LINE_COSTS := [0, 80, 320]
const TANKS := [40.0, 80.0, 140.0]
const TANK_COSTS := [0, 100, 380]

var path := "user://save.json"
var player_name := ""
var color := 0
var last_address := ""
var money := 0
var line_level := 0
var tank_level := 0
var glow_bait := 0
var companion := {}
var fish_gifts := 0
var fish_on_offer := {}      # the last gift still waiting for the host
var bag: Array = []       # [{species, weight, value}]
var log_book := {}        # species index as text -> {count, best}
var pack := {}            # item -> how many
var tools: Array = ["rod"]
var food := 85.0          # 0..100
var buffs := {}           # buff -> seconds left
var world_slot := 1
var last_played := {}            # {how: "alone" | "host" | "join", address, name}, for Resume
var host_with := {"max_players": 4, "password": ""}
var world_names: Array = ["World 1", "World 2", "World 3"]
var world_rules: Array = [{}, {}, {}]       # only what was changed from the usual
var charms: Array = []    # hanging from the rod, up to three
var rod_paint: Array = ["", ""]   # flowers the rod is painted with
var halls: Array = []     # caves we've set foot in, for the map
var servers: Array = []          # [{name, address}]
var mod_sources: Array = []      # addresses of mod lists
var mods_on: Array = []
var mod_scripts: Array = []      # mods allowed to run their own code here
var token := ""                  # proves to a server that we're the same player as last time
var strangers := {}              # pack items from mods that aren't loaded right now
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
	return LINES[line_level]


func tank_seconds() -> float:
	var t: float = TANKS[tank_level]
	if buffs.has("lungs"):
		t *= 1.33
	return t * (0.6 if food <= 0.0 else 1.0)


# The pack

func slots() -> int:
	return 26 if tools.has("big_pack") else 18


static func slots_used(items: Dictionary) -> int:
	var n := 0
	for id: String in items:
		n += ceili(items[id] / float(Items.STACK))
	return n


func count(id: String) -> int:
	if id.begins_with("fish:"):
		var kind := id.trim_prefix("fish:")
		return bag.filter(func(f: Dictionary) -> bool: return kind == "any" or int(f.species) == kind.to_int()).size()
	if id == "glow_bait":
		return glow_bait
	return pack.get(id, 0)


func has_all(cost: Dictionary) -> bool:
	for id: String in cost:
		if count(id) < cost[id]:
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
		elif id == "glow_bait":
			glow_bait += int(items[id])
		else:
			pack[id] = int(pack.get(id, 0)) + int(items[id])
	touch()


## Takes the whole cost, or nothing.
func take(cost: Dictionary) -> bool:
	if not has_all(cost):
		return false
	for id: String in cost:
		if id.begins_with("fish:"):
			_take_fish(id.trim_prefix("fish:"), cost[id])
		elif id == "glow_bait":
			glow_bait -= int(cost[id])
		else:
			pack[id] -= int(cost[id])
			if pack[id] <= 0:
				pack.erase(id)
	touch()
	return true


func _take_fish(kind: String, n: int) -> void:
	# The cheapest ones go in the pot.
	for i in n:
		var pick := -1
		for j in bag.size():
			if (kind == "any" or int(bag[j].species) == kind.to_int()) and (pick < 0 or bag[j].value < bag[pick].value):
				pick = j
		bag.remove_at(pick)


## The best version of a tool we own, or "".
func tool_for(slot: String) -> String:
	for id: String in Items.TOOLS:
		if Items.TOOLS[id].get("better", "") == slot and tools.has(id):
			return id
	return slot if tools.has(slot) else ""


func eat(id: String) -> bool:
	var it: Dictionary = Items.LIST.get(id, {})
	if not it.has("food") or pack.get(id, 0) < 1:
		return false
	take({id: 1})
	food = minf(100.0, food + it.food)
	if it.has("buff"):
		buffs[it.buff] = Items.BUFF_SECONDS
	ate.emit(id)
	return true


func buy_seeds(id: String) -> bool:
	if money < Items.SEED_PRICES[id] or not room_for({id: 1}):
		return false
	money -= Items.SEED_PRICES[id]
	give({id: 1})
	return true


## How this player's rod looks, for everyone else to see.
func look() -> Dictionary:
	return {"charms": charms.duplicate(), "paint": rod_paint.duplicate()}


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


func add_fish(species: int, weight: float) -> bool:
	## Returns true the first time a species is caught.
	bag.append({"species": species, "weight": weight, "value": FishDB.value_of(species, weight)})
	var key := str(species)
	var first := not log_book.has(key)
	if first:
		log_book[key] = {"count": 0, "best": 0.0}
	log_book[key]["count"] += 1
	log_book[key]["best"] = maxf(log_book[key]["best"], weight)
	store()
	return first


func bag_value() -> int:
	var total := 0
	for f: Dictionary in bag:
		total += int(f["value"])
	return total


func sell_all() -> int:
	var total := bag_value()
	money += total
	bag.clear()
	store()
	return total


func buy_line() -> bool:
	if line_level + 1 >= LINES.size() or money < LINE_COSTS[line_level + 1]:
		return false
	line_level += 1
	money -= LINE_COSTS[line_level]
	store()
	return true


func buy_tank() -> bool:
	if tank_level + 1 >= TANKS.size() or money < TANK_COSTS[tank_level + 1]:
		return false
	tank_level += 1
	money -= TANK_COSTS[tank_level]
	store()
	return true


func change_bait(amount: int) -> void:
	glow_bait = maxi(0, glow_bait + amount)
	store()


const FIELDS := ["player_name", "color", "last_address", "money", "line_level", "tank_level", "glow_bait", "bag", "companion", "fish_gifts", "log_book", "pack", "tools", "food", "buffs", "world_slot", "world_names", "world_rules", "last_played", "host_with", "halls", "charms", "rod_paint", "servers", "mod_sources", "mods_on", "mod_scripts", "token", "strangers"]
## What a server may keep for us. The rest is about this computer.
const PROFILE := ["money", "line_level", "tank_level", "glow_bait", "bag", "companion", "fish_gifts", "log_book", "pack", "tools", "food", "buffs", "halls", "charms", "rod_paint", "strangers"]


func profile() -> Dictionary:
	var out := {"fish_ids": FishDB.ids()}
	for f: String in PROFILE:
		out[f] = get(f)
	out["bag"] = _bag_for_save()
	return out.duplicate(true)


## Play with a pack that lives on the server. Ours waits at home.
func lend(given: Dictionary) -> void:
	_home = profile()
	guest = true
	var fresh: Node = get_script().new()
	for f: String in PROFILE:
		set(f, fresh.get(f))
	fresh.free()
	_take_in(given)
	changed.emit()


func come_home() -> void:
	if guest:
		guest = false
		_take_in(_home)
		_home = {}
		changed.emit()


func store(tell := true) -> void:
	_dirty = false
	if Updates.relaunching:
		return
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
		if data.has(f) and f not in PROFILE:
			set(f, type_convert(data[f], typeof(get(f))))
	world_slot = clampi(world_slot, 1, 3)
	if world_names.size() != 3 or not world_names.all(func(n: Variant) -> bool: return n is String):
		world_names = ["World 1", "World 2", "World 3"]
	if world_rules.size() != 3 or not world_rules.all(func(n: Variant) -> bool: return n is Dictionary):
		world_rules = [{}, {}, {}]
	host_with = {"max_players": clampi(int(host_with.get("max_players", 4)), 2, 32), "password": str(host_with.get("password", ""))}
	_take_in(data)


## Reads the parts of a save that are about the player, whoever kept it.
func _take_in(data: Dictionary) -> void:
	for f: String in PROFILE:
		if data.has(f):
			set(f, type_convert(data[f], typeof(get(f))))
	companion = Companion.tidy(companion)
	fish_gifts = clampi(fish_gifts, 0, 2)
	line_level = clampi(line_level, 0, LINES.size() - 1)
	tank_level = clampi(tank_level, 0, TANKS.size() - 1)
	tools = tools.filter(func(t: Variant) -> bool: return t is String)
	if not tools.has("rod"):
		tools.push_front("rod")
	# Fish are numbered, and mods can change the numbers.
	var was: Array = data.get("fish_ids", FishDB.ids().slice(0, 7))
	var bagged: Array = []
	for f: Variant in bag:
		if f is Dictionary and f.has("species"):
			f.species = FishDB.renumber(was, int(f.species))
			if f.species >= 0 and f.species < FishDB.LIST.size():
				bagged.append(f)
	bag = bagged
	var book := {}
	for key: String in log_book:
		var n := FishDB.renumber(was, key.to_int())
		if n >= 0:
			book[str(n)] = log_book[key]
	log_book = book
	# JSON only knows decimals. Things from mods that are switched off wait aside.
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
			strangers[id] = int(pack[id])
			pack.erase(id)
