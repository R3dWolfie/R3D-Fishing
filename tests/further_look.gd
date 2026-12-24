extends Newcomer
## The lighthouse window once the first steps are done and no lens piece is found yet, the tip
## that comes then, what the pictures of a cost say, and the shop with the hammer in hand.


func _ready() -> void:
	quiet = true
	await start()
	Save.player_name = "Hazel"
	Save.log_book = {"0": {"count": 1, "best": 0.4}}
	Save.tally["sold"] = 4.0
	Save.tools = ["rod", "hammer"]
	Save.hotbar[1] = "hammer"
	Save.money = 82
	Net.play_solo()
	await wait(0.3)
	world.lurker.set_physics_process(false)
	Clock.now = Clock.DAY * 0.3
	Ideas.bought = {"little_helpers": true, "windows": true, "pods": true}
	Save.give({"wood": 8, "stone": 5})
	me().teleport(world.scenery.shop_spot + Vector3(0, 0.3, 0))
	begin_watch()
	main.hud.panels.open("goal")
	await wait(0.3)
	var paper: Control = main.hud.panels.find_children("*", "PanelContainer", true, false)[0]
	check(get_viewport().get_visible_rect().encloses(paper.get_global_rect()), "the lighthouse window fits (%s in %s)" % [paper.get_global_rect(), get_viewport().get_visible_rect().size])
	await picture("lighthouse_window")
	main.hud.panels.close()
	me().hold("hammer")
	me().hands.builder.choose("workbench")
	await wait(0.4)
	face(world.scenery.shopkeeper.global_position + Vector3.UP)
	await wait(0.3)
	check(me().hands.prompt == "E  Shop", "the shop answers with a piece on the hammer (%s)" % me().hands.prompt)
	await picture("shop_with_hammer")
	main.hud.panels.tab = "Under water"
	main.hud.panels.open("build")
	await wait(0.3)
	for n: Node in main.hud.panels.find_children("*", "TextureRect", true, false):
		if n.mouse_filter == Control.MOUSE_FILTER_PASS and n.is_visible_in_tree():
			n.mouse_entered.emit()
			break
	await picture("what_is_copper")
	main.hud.panels.close()
	me().hold("rod")
	me().teleport(Vector3(0, 1.5, -50))
	await until(func() -> bool: return main.hud._cast_tip and main.hud._note_left > 0.0, 30.0)
	print("tip: ", main.hud._note.text)
	Net.leave()
	await get_tree().process_frame
	finish()
