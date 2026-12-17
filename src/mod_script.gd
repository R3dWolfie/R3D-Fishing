class_name ModScript
extends Node
## What a mod's server.gd or client.gd extends. Override the ones you need.
## It's ordinary GDScript with the whole game in reach through `world`.

var world: World
var mod := {}


## The world is open.
func on_start() -> void:
	pass


## The world is about to close.
func on_stop() -> void:
	pass


func on_tick(_delta: float) -> void:
	pass


func on_join(_player: int, _name: String) -> void:
	pass


func on_leave(_player: int, _name: String) -> void:
	pass


## Return true to keep it out of the chat.
func on_chat(_player: int, _text: String) -> bool:
	return false


## Someone typed /word. Return true if it was yours.
func on_command(_player: int, _word: String, _rest: PackedStringArray) -> bool:
	return false


## Return a reason to refuse, or "" to let it happen.
func on_build(_player: int, _kind: String, _at: Vector3) -> String:
	return ""


func on_take_down(_player: int, _kind: String) -> String:
	return ""


## Return a reason to keep a power control or crank from being used.
func on_power_use(_player: int, _piece: int, _kind: String) -> String:
	return ""


func on_catch(_player: int, _species: int, _weight: float) -> void:
	pass


func on_harvest(_player: int, _kind: String) -> void:
	pass


func on_day(_day: int) -> void:
	pass


# Things to call

func say(text: String) -> void:
	Chat.announce(text)


func tell(player: int, text: String) -> void:
	Chat.whisper(player, text)


func give(player: int, items: Dictionary) -> void:
	world.base._give.rpc_id(player, items)


func move(player: int, to: Vector3) -> void:
	world.send_to(player, to)


func set_rule(key: String, value: Variant) -> void:
	Net.set_rule(key, value)


func players() -> Dictionary:
	return Net.roster


func is_admin(player: int) -> bool:
	return Net.is_admin(player)


## A place to keep things between sessions, next to the world save.
func remember(data: Dictionary) -> void:
	var f := FileAccess.open(_notes(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))


func recall() -> Dictionary:
	if not FileAccess.file_exists(_notes()):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_notes()))
	return data if data is Dictionary else {}


func _notes() -> String:
	return "%s.%s.json" % [World.world_path(Save.world_slot).get_basename(), mod.id]
