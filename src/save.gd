extends Node
## Everything one player keeps between sessions. Each player has their own.

signal changed

const LINES := [15.0, 35.0, 65.0]
const LINE_COSTS := [0, 80, 320]
const TANKS := [40.0, 80.0, 140.0]
const TANK_COSTS := [0, 100, 380]

var path := "user://save.json"
var player_name := ""
var color := 0
var sensitivity := 0.5
var volume := 0.8
var last_address := ""
var money := 0
var line_level := 0
var tank_level := 0
var glow_bait := 0
var bag: Array = []       # [{species, weight, value}]
var log_book := {}        # species index as text -> {count, best}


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
	return TANKS[tank_level]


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


const FIELDS := ["player_name", "color", "sensitivity", "volume", "last_address", "money", "line_level", "tank_level", "glow_bait", "bag", "log_book"]


func store() -> void:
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
