extends Bot
## tools/test.sh cafe plays this too: somebody who has never opened a restaurant, with a hammer,
## one fish and the money for one idea. Real keys and real windows from the shop to the first paid
## guest, with every press, window and new word on the screen counted.

const FISH := 0

var presses := 0
var windows: Array[String] = []
var lines := {}                     # everything written over the world, once each
var window_words := {}
var log_: Array[String] = []
var _began := 0
var _kind := ""
var _watching := false


func _ready() -> void:
	await start()
	Settings.put("show_all", true)
	Settings.now.pause = 0
	Settings.now.tips = false                      # the general first steps are not about this
	Save.player_name = "Hazel"
	world.lurker.set_physics_process(false)
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	await wait(0.6)
	Clock.now = Clock.DAY * 3.2
	Save.tools = ["rod", "hammer"]
	Save.money = 60
	Save.bag.clear()
	Save.add_fish(FISH, 0.4, false)
	Save.give({"plank": 8, "wood": 5, "stone": 4})
	await _play()
	if Net.active:
		Net.leave()
	await get_tree().process_frame
	finish()


func _physics_process(_d: float) -> void:
	if not _watching or not Net.active or me() == null:
		return
	var now: String = main.hud.panels.kind
	if now != _kind:
		_kind = now
		if not now.is_empty():
			windows.append(now)
			_read_window.call_deferred()
	for text: String in [main.hud._prompt.text, main.hud._note.text if main.hud._note_left > 0.0 else ""] + ([me().hands.keys] if now.is_empty() else []):
		for line: String in text.split("\n", false):
			if not lines.has(line):
				lines[line] = true
				print("     sees: ", line)


func _read_window() -> void:
	for n: Node in main.hud.panels.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and n.is_visible_in_tree() and not String(n.text).strip_edges().is_empty():
			window_words[n.text] = true


func _count(table: Dictionary) -> int:
	var n := 0
	for text: String in table:
		n += text.split(" ", false).size()
	return n


func _press(action: String) -> void:
	presses += 1
	await tap(action)
	await wait(0.25)


## A click on a button in the open window: the one called `words`, or the one beside a label.
func _click(words: String) -> bool:
	var beside: Control = null
	for n: Node in main.hud.panels.find_children("*", "Control", true, false):
		if n is Button and n.is_visible_in_tree() and not n.disabled:
			var on: String = n.text
			for l: Node in n.find_children("*", "Label", true, false):
				on += "|" + l.text
			if words in on.split("|"):
				beside = n
				break
		if n is Label and n.text == words and beside == null:
			var up: Node = n
			for i in 4:
				up = up.get_parent()
				var list := up.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.disabled and b.text != "x5")
				if not list.is_empty():
					beside = list[0]
					break
			if beside != null:
				break
	if beside == null:
		check(false, "a button for %s in the %s window" % [words, main.hud.panels.kind])
		return false
	presses += 1
	beside.pressed.emit()
	await wait(0.2)
	_read_window()
	return true


func _step(words: String) -> void:
	log_.append("%3d s, %2d presses, %d windows, %3d words: %s" % [roundi((Engine.get_physics_frames() - _began) / 60.0), presses, windows.size(), _count(lines), words])


## Choose a piece in the hammer's window and click it onto the ground.
func _set_up(tab: String, title: String, kind: String, spot: Vector3, from: Vector3, first := false) -> Base.Piece:
	if me().held != "hammer":
		presses += 1
		me().hold("hammer")
		await wait(0.2)
	if me().hands.builder.kind != kind:
		await _press("pick_piece")
		if first:
			await _click(tab)
		await _click(title)
	me().teleport(Vector3(from.x, world.terrain.height(from.x, from.z) + 0.1, from.z))
	await wait(0.2)
	face(spot)
	await wait(0.3)
	var id := world.base._next_id
	await _press("reel")
	await wait(0.2)
	var p: Base.Piece = world.base.pieces.get(id)
	check(p != null and p.kind == kind, "%s stands on the beach %s" % [title, me().hands.prompt])
	return p


func _stand(at: Vector3, look: Vector3) -> void:
	me().teleport(Vector3(at.x, world.terrain.height(at.x, at.z) + 0.1, at.z))
	await wait(0.15)
	face(look)
	await wait(0.2)


func _flat(near: Vector3) -> Vector3:
	for ring in 12:
		for turn in 12:
			var mid := near + Vector3(ring * 1.5, 0, 0).rotated(Vector3.UP, turn * TAU / 12.0)
			mid.y = world.terrain.height(mid.x, mid.z)
			var flat := mid.y > 0.5
			for x: float in [-4.0, 0.0, 4.0]:
				for z: float in [-4.0, 0.0, 4.0]:
					flat = flat and absf(world.terrain.height(mid.x + x, mid.z + z) - mid.y) < 0.7
			if flat and world.base._why_not_free("table", mid, 0.0).is_empty():
				return mid
	return near


func _play() -> void:
	var cafe := world.cafe
	var shop := world.scenery.shop_spot
	me().teleport(shop + Vector3(0, 1.0, 0))
	await wait(0.8)
	_watching = true
	_began = Engine.get_physics_frames()
	await _press("interact")
	await _click("Ideas")
	await _click("A restaurant")
	check(Ideas.has("cafe"), "one click buys the idea")
	presses += 1
	main.hud.panels.close()
	await wait(0.2)
	_step("the idea is bought")
	var mid := _flat(Vector3(9, 0, -22))
	var ground := func(x: float, z: float) -> Vector3: return Vector3(mid.x + x, world.terrain.height(mid.x + x, mid.z + z), mid.z + z)
	var sign := await _set_up("Home", "Restaurant sign", "cafe_sign", ground.call(-2.0, -2.0), ground.call(-2.0, 1.0), true)
	if sign == null:
		return
	await wait(0.4)
	await _stand(ground.call(-2.0, 0.2), sign.pos + CafeLooks.SIGN_FACE)
	_step("the sign is up")
	var fire: Base.Piece
	check(me().hands.prompt == "Put a table next to the sign", "it asks for one thing (%s)" % me().hands.prompt)
	await _set_up("Home", "Table", "table", ground.call(0.2, 1.6), ground.call(0.2, 4.4))
	await _stand(ground.call(-2.0, 0.2), sign.pos + CafeLooks.SIGN_FACE)
	check(me().hands.prompt == "Put a stool at the table", "then for the next (%s)" % me().hands.prompt)
	await _set_up("Home", "Stool", "stool", ground.call(0.2, 2.75), ground.call(0.2, 5.2))
	_step("a table and a stool")
	await _stand(ground.call(-2.0, 0.2), sign.pos + CafeLooks.SIGN_FACE)
	check(me().hands.prompt == "Put a campfire near the table", "then for a fire (%s)" % me().hands.prompt)
	fire = await _set_up("Work", "Campfire", "campfire", ground.call(3.6, 2.6), ground.call(3.6, 5.2), true)
	await _stand(ground.call(-2.0, 0.2), sign.pos + CafeLooks.SIGN_FACE)
	check(me().hands.prompt == "Cook something and hold it up to the sign", "and then for a dish (%s)" % me().hands.prompt)
	await _stand(ground.call(3.6, 4.2), fire.pos + Vector3.UP * 0.3)
	await _press("interact")
	await _click("Grilled fish")
	if not main.hud.panels.kind.is_empty():
		presses += 1
		main.hud.panels.close()
	if not await until(func() -> bool: return Save.count("grilled_fish") > 0 or me().hands.prompt.contains("ready"), 20.0):
		check(false, "the fish is grilled (%s)" % me().hands.prompt)
	if Save.count("grilled_fish") == 0:
		await _press("interact")
		await _click("Take all")
		if not main.hud.panels.kind.is_empty():
			presses += 1
			main.hud.panels.close()
	check(Save.count("grilled_fish") > 0, "a grilled fish")
	presses += 1
	me().hold_item("grilled_fish")
	_step("a fish is grilled and in the paws")
	await _stand(ground.call(-2.0, 0.2), sign.pos + CafeLooks.SIGN_FACE)
	check(me().hands.prompt == "LMB  Open with grilled fish", "held up to the sign, it opens (%s)" % me().hands.prompt)
	await _press("reel")
	var rec: Dictionary = cafe.places[sign.id]
	check(rec.open and rec.menu.size() == 1 and Save.count("grilled_fish") == 1, "open, with grilled fish on the menu and still in the paws %s" % me().hands.prompt)
	_step("open")
	var got := [{}]
	check(await until(func() -> bool:
		for v: Dictionary in cafe.visits.values():
			if v.phase == "waiting":
				got[0] = v
				return true
		return false, 120.0), "somebody comes and orders %s" % rec.shut)
	var v: Dictionary = got[0]
	if v.is_empty():
		return
	_step("the first guest has sat down and asks for it")
	var row := cafe.site(sign.id).place(v.key)
	var head := cafe.guests.head_of(v)
	var side: Vector3 = head + (row.face as Vector3) * 2.2 + (row.face as Vector3).cross(Vector3.UP) * 0.7
	await _stand(side, head - Vector3.UP * 0.2)
	await _press("reel")
	check(v.phase == "eating", "a click serves them (%s)" % me().hands.prompt)
	_step("served")
	await until(func() -> bool: return not cafe.left.is_empty(), 40.0)
	check(not cafe.left.is_empty() and int(v.hearts) >= 3, "%d hearts" % v.hearts)
	var plate: Dictionary = cafe.left.values()[0].duplicate()
	var money := Save.money
	await _stand(plate.at + (row.face as Vector3) * 1.7, plate.at)
	await _press("interact")
	await wait(0.6)
	check(Save.money == money + int(plate.pay) + int(plate.tip), "and $%d in the pocket" % (Save.money - money))
	_step("paid")
	await wait(1.0)
	_watching = false
	print("  FIRST GUEST: %d s without walking, %d presses, %d windows (%s), %d words over the world, %d in the windows" % [
		roundi((Engine.get_physics_frames() - _began) / 60.0), presses, windows.size(), ", ".join(PackedStringArray(windows)), _count(lines), _count(window_words)])
	for line: String in log_:
		print("     ", line)
	check(Cafe.shells(rec) == 1 and world.cafe.need_shells("cafe_pass").is_empty() and not world.cafe.need_shells("cafe_board").is_empty(), "the first shell, and the pass comes with it")
	check(presses <= 24 and windows.size() <= 5 and (Engine.get_physics_frames() - _began) / 60.0 < 200.0, "no more than 24 presses, 5 windows and well under five minutes")
