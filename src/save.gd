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
var sensitivity := 0.5
var volume := 0.8
var music := 0.6
var last_address := ""
var money := 0
var line_level := 0
var tank_level := 0
var glow_bait := 0
var bag: Array = []       # [{species, weight, value}]
var log_book := {}        # species index as text -> {count, best}
var pack := {}            # item -> how many
var tools: Array = ["rod"]
var food := 85.0          # 0..100
var buffs := {}           # buff -> seconds left
var world_slot := 1
var charms: Array = []    # hanging from the rod, up to three
var rod_paint: Array = ["", ""]   # flowers the rod is painted with
var halls: Array = []     # caves we've set foot in, for the map
var _dirty := false
var _flush_left := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			path = arg.trim_prefix("--save=")
	load_file()
	if player_name.is_empty():
		player_name = OS.get_environment("USER").left(16).capitalize()
	if player_name.is_empty():
		player_name = "Angler"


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


const FIELDS := ["player_name", "color", "sensitivity", "volume", "music", "last_address", "money", "line_level", "tank_level", "glow_bait", "bag", "log_book", "pack", "tools", "food", "buffs", "world_slot", "halls", "charms", "rod_paint"]


func store(tell := true) -> void:
	_dirty = false
	if tell:
		changed.emit()
	var data := {}
	for f: String in FIELDS:
		data[f] = get(f)
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write the save: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	DirAccess.rename_absolute(tmp, path)


func load_file() -> void:
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is not Dictionary:
		push_warning("The save at %s can't be read; keeping a copy and starting fresh" % path)
		DirAccess.copy_absolute(path, path + ".broken")
		return
	for f: String in FIELDS:
		if data.has(f):
			set(f, type_convert(data[f], typeof(get(f))))
	line_level = clampi(line_level, 0, LINES.size() - 1)
	tank_level = clampi(tank_level, 0, TANKS.size() - 1)
	world_slot = clampi(world_slot, 1, 3)
	if not tools.has("rod"):
		tools.push_front("rod")
	# JSON only knows decimals, and older versions may have had other items.
	for id: String in pack.keys():
		if Items.LIST.has(id) and int(pack[id]) > 0:
			pack[id] = int(pack[id])
		else:
			pack.erase(id)
