extends Bot
## tools/test.sh words: the rule for everything one can look at. One line says what it is and the one
## thing that matters now, one line has the keys. This walks past every piece there is, as it stands
## when it's just built, on sparks, and at work, with six things in the paw, and fails at a third
## line. `--only=kiln,stove` for some of them, `--table=/file` writes down the longest of each.

const AT := Vector3(0.0, 1.3, -40.0)             # on the pier
const PAWS := ["", "hammer", "can", "carrot", "plank", "charcoal", "jar"]
const STATES := ["new", "sparks", "work"]
const LETTERS := 76                                # of the first line. A long one is two lines with one break less

var b: Base
var only: PackedStringArray = []
var table := ""
var rows := {}                                     # kind -> [lines, letters, words, how]
var sum := 0
var looks := 0
var under_hammer := {}                             # kind -> what it says besides its name


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		if arg.begins_with("--table="):
			table = arg.trim_prefix("--table=")
	await start()
	b = world.base
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_building": true, "free_ideas": true}
	Net.play_solo()
	await wait(0.4)
	world.lurker.set_physics_process(false)
	world.neighbours.visits.process_mode = Node.PROCESS_MODE_DISABLED
	Settings.now.tips = false
	Save.log_book = {"0": 1.0}
	Save.tally["told_cross"] = 9
	Save.tools = ["rod", "axe", "pick", "can", "hoe", "hammer", "brush"]
	Save.pack = {"wood": 20, "plank": 20, "stone": 20, "sand": 9, "carrot": 9, "charcoal": 9, "fibre": 20, "coconut": 3, "honey": 3, "flour": 3, "rope": 5, "copper": 9, "goods:jam:2:0:tomato": 1}
	Save.kitchen_learned = {"honey_carrots": true}
	Save.bag = [{"species": 0, "weight": 0.4, "value": 4}]
	for kind: String in Pieces.LIST:
		if (only.is_empty() or kind in only) and Pieces.LIST[kind].slot != "cable" and not DeckSets.LIST.has(kind):      # a whole corner at once is never one piece
			await _piece(kind)
	var bad := rows.keys().filter(func(kind: String) -> bool: return rows[kind][0] > WordsReader.MOST)
	bad.sort_custom(func(x: String, y: String) -> bool: return rows[x][0] > rows[y][0] if rows[x][0] != rows[y][0] else rows[x][1] > rows[y][1])
	for kind: String in bad:
		print("LONG %s, %d lines, %d letters (%s): %s" % ([kind] + rows[kind].slice(0, 2) + [rows[kind][3], rows[kind][2]]))
	var wide := rows.keys().filter(func(kind: String) -> bool: return Array(String(rows[kind][2]).split(" / ")).any(func(line: String) -> bool: return line.length() > LETTERS))
	for kind: String in wide:
		print("WIDE %s: %s" % [kind, rows[kind][2]])
	print("NOTE  %d pieces, %d looks, %.1f letters each time" % [rows.size(), looks, sum / maxf(1.0, looks)])
	check(rows.size() > 200 or not only.is_empty(), "there was enough to look at (%d)" % rows.size())
	check(bad.is_empty(), "nothing says more than two lines (%d do)" % bad.size())
	for kind: String in under_hammer:
		print("HAMMER %s: %s" % [kind, under_hammer[kind]])
	check(under_hammer.is_empty(), "with the hammer in the paw a piece only says its name (%d say more)" % under_hammer.size())
	check(wide.is_empty(), "and no line is longer than %d letters (%d are)" % [LETTERS, wide.size()])
	if table:
		FileAccess.open(table, FileAccess.WRITE).store_string(JSON.stringify(rows))
	Net.leave()
	await get_tree().process_frame
	finish()


func _piece(kind: String) -> void:
	var info: Dictionary = Pieces.LIST[kind]
	var free: bool = info.slot == "free"
	for state: String in STATES if Power.KINDS.has(kind) or Base.is_machine(kind) else ["new"]:
		var p := await _build(kind, free, state)
		if p == null:
			return
		var size: Vector3 = info.get("size", Vector3(2.6, 2.4, 0.4))
		var at := p.at()
		for paw: String in PAWS:
			if paw == "hammer":
				me().hold("hammer")
				me().hands.builder.choose("")
			elif paw == "can":
				me().hold("can")
				me().can_water = 3
			elif paw == "jar":
				me().hold_item("goods:jam:2:0:tomato")
			elif paw.is_empty():
				me().hold("rod")
			else:
				me().hold_item(paw)
			var met := false
			for side: float in [1.0, -1.0]:
				if met:
					break                          # from behind only what can't be reached from the front
				me().teleport(at + Vector3(0, 0.06 - (at.y - AT.y), side * (size.z * 0.5 + 0.95)))
				for high: float in [0.3, 0.72]:
					face(at + Vector3(0, size.y * high, 0))
					for i in 4:
						await get_tree().physics_frame
					await get_tree().process_frame
					if not b.pieces.has(p.id) or me().hands.aimed_piece() != p:
						continue
					met = true
					var row := WordsReader.now(main.hud)
					looks += 1
					if paw == "hammer" and not main.hud._prompt.text in ["", info.name]:
						under_hammer[kind] = main.hud._prompt.text.replace("\n", " / ")
					sum += row[1]
					if not rows.has(kind) or row[0] > rows[kind][0] or row[0] == rows[kind][0] and row[1] > rows[kind][1]:
						rows[kind] = row + ["%s, holding %s" % [state, paw if paw else "the rod"]]


## Built the way the hammer does it, so it starts with what a new one has. What the pier won't take
## is put there all the same.
func _build(kind: String, free: bool, state: String) -> Base.Piece:
	var around: Array = []
	if state != "new":
		around = [[900, "spark_jar", Vector3i.ZERO, 0, AT + Vector3(4.6, 0, 0), 0.0, {"sparks": 150.0}]]
	b.load_state(around)
	me().teleport(AT + Vector3(0, 0.06, 2.2))
	await get_tree().physics_frame
	var cell := Pieces.cell_of(AT + Vector3(0, 0.3, 0))
	if free:
		b.build(kind, Vector3i.ZERO, 0, AT, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
	var p := _find(kind)
	if p == null:
		b.load_state(around + [[1, kind, cell if not free else Vector3i.ZERO, 0, AT, 0.0, _first(kind)]])
		await get_tree().physics_frame
		p = _find(kind)
	if p == null:
		return null
	if state == "work" and Base.is_machine(kind):
		for i in Items.RECIPES.size():
			var r: Dictionary = Items.RECIPES[i]
			if r.at == kind and float(r.get("seconds", 0.0)) > 0.0 and not DiveGear.TOOLS.has(r.gives):
				p.data["queue"] = [i, i, i]
				p.data["left"] = float(r.seconds)
				b._tell(p)
				break
	b.power.rebuild()
	b.power.step(1.0, Clock.now)
	await get_tree().physics_frame
	return _find(kind)


func _find(kind: String) -> Base.Piece:
	for p: Base.Piece in b.pieces.values():
		if p.kind == kind and p.id != 900:
			return p
	return null


func _first(kind: String) -> Dictionary:
	if AnimalHome.managed(kind):
		return AnimalHome.fresh(kind)
	if Waterworks.CAPACITY.has(kind):
		return {"water": 5}
	if Base.is_store(kind):
		return {"items": {"wood": 30, "plank": 12}}
	if kind == "castle":
		return {"bits": {Vector3i.ZERO: 0}}
	return {}
