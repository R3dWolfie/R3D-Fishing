class_name WordsReader
extends Node
## Reads what the screen says about the thing looked at: the words in the middle, the card at the
## side and the keys at the bottom. The rule (tests/words.gd): one line for what it is and the one
## thing that matters now, one line of keys, and never a third.
## R3D_READ=/tmp/long.txt tools/test.sh cafe    lets it look over any suite's shoulder and adds what's
## longer to that file.

const MOST := 2

var main: Node
var seen := {}                       # the words without their numbers -> [lines, letters, words]
var _digits := RegEx.create_from_string("[0-9][0-9.,]*")


func _init(on: Node = null) -> void:
	main = on
	process_priority = 1000


## [lines, letters, words]. What a piece in the paw costs isn't about the thing looked at.
static func now(hud: Hud) -> Array:
	var lines: Array = []
	for l: Label in [hud._prompt, hud._side]:
		if l.is_visible_in_tree():
			for line: String in l.text.split("\n", false):
				lines.append(line)
	var me := hud.world.me
	if hud._build_hint.is_visible_in_tree() and me != null:
		var holds := me.hands.builder.kind
		var costs: String = Pieces.LIST[holds].name if Pieces.LIST.has(holds) else ""
		for line: String in hud._build_hint.text.split("\n", false):
			if costs.is_empty() or not line.begins_with(costs):
				lines.append(line)
	var words := " / ".join(PackedStringArray(lines))
	return [lines.size(), words.length(), words]


func _process(_delta: float) -> void:
	if main == null or main.world == null or main.world.me == null or not Net.active or not main.hud.panels.kind.is_empty():
		return
	var row := now(main.hud)
	if row[0] > MOST:
		var key := _digits.sub(row[2], "#", true)
		if not seen.has(key) or seen[key][1] < row[1]:
			seen[key] = row


func report() -> void:
	var all := seen.values()
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] > b[1])
	var path := OS.get_environment("R3D_READ")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line("%s: %d with more than %d lines" % [get_parent().scene_file_path.get_file().get_basename(), all.size(), MOST])
	for row: Array in all:
		file.store_line("	%d lines, %d letters: %s" % row)
