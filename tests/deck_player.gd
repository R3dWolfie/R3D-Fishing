extends RefCounted
## A new player who has bought nothing dresses a bare deck, through the real keys and the real
## window, and counts every press. Used by the deck suite and by the pictures.

var bot: Bot
var presses := 0
var log := PackedStringArray()
var before := 0


func _init(b: Bot) -> void:
	bot = b


func _panels() -> Panels:
	return bot.main.hud.panels


func _button(words: String) -> Button:
	for b: Node in _panels().find_children("*", "Button", true, false):
		if b.is_queued_for_deletion():
			continue
		if b.text == words:
			return b
		for l: Node in b.find_children("*", "Label", true, false):
			if l.text == words:
				return b
	return null


func _click(words: String) -> bool:
	var b := _button(words)
	if b == null:
		print("  no button says ", words)
		return false
	presses += 1
	b.pressed.emit()
	await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	return true


## Right mouse, the tab when it isn't open yet, the card.
func pick(piece: String) -> void:
	presses += 1
	await bot.tap("pick_piece")
	await bot.wait(0.1)
	if _panels().tab != DeckData.TAB:
		await _click(DeckData.TAB)
	await _click(Pieces.LIST[piece].name)
	await bot.wait(0.12)


## Stand here, look there, left mouse.
func put(from: Vector3, at: Vector3) -> int:
	var base := bot.world.base
	var had := base.pieces.size()
	bot.me().teleport(from)
	await bot.wait(0.2)
	bot.face(at)
	await bot.wait(0.2)
	presses += 1
	await bot.tap("reel")
	await bot.wait(0.15)
	return base.pieces.size() - had


func turn(times := 1) -> void:
	for i in times:
		presses += 1
		await bot.tap("turn")


## Hold the button and walk along, looking out over the edge.
func sweep(from: Vector3, to: Vector3, out: Vector3) -> int:
	var base := bot.world.base
	var had := base.pieces.size()
	bot.me().teleport(from)
	await bot.wait(0.2)
	bot.face(from + out)
	await bot.wait(0.15)
	presses += 1
	bot.press("reel")
	var steps := ceili(from.distance_to(to) / 0.12)
	for i in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		bot.me().teleport(at)
		bot.face(at + out)
		await bot.get_tree().physics_frame
		await bot.get_tree().physics_frame
	bot.press("reel", false)
	await bot.wait(0.1)
	return base.pieces.size() - had


func note(what: String, made: int, since: int) -> void:
	log.append("%s: %d things, %d presses" % [what, made, presses - since])


## A deck six floors wide and at least four deep, with its front edge at this z. Returns how many
## things stand on it afterwards.
func dress(front := -55.5) -> int:
	var base := bot.world.base
	var y := Pieces.DATUM
	Net.set_rule("free_ideas", false)
	Net.set_rule("free_building", false)
	Save.tools = ["rod", "hammer", "big_pack"]
	Save.pack = {"wood": 40, "plank": 60, "fibre": 80, "rope": 30, "stone": 20}
	bot.me().hold("hammer")
	bot.me().hands.builder.choose("")
	await bot.wait(0.2)
	before = base.pieces.size()
	var since := presses
	await pick("set_shade")
	note("A shady corner", await put(Vector3(6.0, y + 0.05, -46.2), Vector3(6.0, y, -50.0)), since)
	since = presses
	await pick("set_green")
	note("A green corner", await put(Vector3(12.8, y + 0.05, -52.0), Vector3(14.0, y, -48.3)), since)
	since = presses
	await pick("set_harbour")
	note("A harbour corner", await put(Vector3(13.5, y + 0.05, -52.6), Vector3(16.6, y, -50.8)), since)
	since = presses
	await pick("set_fishing")
	note("A fishing spot", await put(Vector3(10.5, y + 0.05, front + 3.3), Vector3(10.5, y, front + 0.3)), since)
	since = presses
	await pick("rope_rail")
	await turn(2)
	var made := await sweep(Vector3(2.2, y + 0.05, front + 1.9), Vector3(8.2, y + 0.05, front + 1.9), Vector3(0, -0.4, -2.2))
	note("Flower boxes along the edge", made, since)
	since = presses
	await pick("flag_post")
	made = 0
	for x: float in [2.6, 8.0, 13.2, 18.4]:
		made += await put(Vector3(x - 0.4, y + 0.05, front + 2.1), Vector3(x, y, front + 0.5))
	note("Flag posts", made, since)
	bot.me().hands.builder.choose("")
	Net.set_rule("free_ideas", true)
	return base.pieces.size() - before
