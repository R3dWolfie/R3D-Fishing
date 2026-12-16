extends Bot
## Poses the game and saves pictures: res://tests/shots.tscn -- --out=/folder --save=/some/file.json

var out := "/tmp"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	seed(7)
	await start()
	print(RenderingServer.get_video_adapter_name())
	await snap("01_menu", 1.0)
	Save.log_book = {"0": {"count": 4, "best": 0.31}, "1": {"count": 2, "best": 1.4}, "3": {"count": 1, "best": 6.2}}
	Save.money = 64
	Net.play_solo()
	world.lurker._calm = 999.0
	await wait(0.5)
	var friend := _friend(Vector3(-0.9, Scenery.DECK, -57), 0.35, 2)
	_view(Vector3(0.9, 1.4, -53), Vector3(-0.3, 1.2, -75))
	await snap("02_pier", 0.6)
	_view(Vector3(-2.5, 2.2, -12.5), world.scenery.shop_spot + Vector3(-1.5, 1.6, -2))
	await snap("03_shop", 0.6)
	_view(Vector3(0, 1.4, -59), Vector3(0, -2, -80))
	await cast_to(0.8, 12.0)
	await snap("04_float", 1.5)
	if await until(func() -> bool: return me().line == Player.Line.BITE, 60.0):
		await snap("05_bite", 0.05)
		await tap("reel")
		press("reel")
		await snap("06_fight", 1.0)
		press("reel", false)
	me().angler.cancel()
	main.hud._on_caught(3, 7.4)
	await snap("07_card", 0.6)
	Save.glow_bait = 2
	friend.swimming = true
	friend.lamp = true
	friend.net_position = Vector3(-3, -9, -66)
	friend.yaw = 0.6
	friend.pitch = -0.4
	main.hud._card_left = 0.0
	_view(Vector3(1.5, -6, -60), Vector3(-6, -11, -72))
	await snap("08_shallow", 1.5)
	_view(Vector3(4, -9, -70), Vector3(2, 2, -62))
	await snap("09_look_up", 1.0)
	_view(Vector3(6, -20, -72), Vector3(-10, -40, -90))
	await snap("10_drop", 1.5)
	_view(Vector3(0, -5, -78), Vector3(0, -5, -90))
	var row: Array[FishView] = []
	for i in FishDB.LIST.size():
		var v := FishView.new()
		world.shoal.add_child(v)
		v.setup(i, FishDB.get_species(i).weight.y, Vector3(-2.4 + (i % 3) * 2.4, -4.1 if i < 3 else -6.0, -81.5))
		v.basis = Basis.looking_at(Vector3(-1, 0, 0.5)).scaled(v.scale)
		row.append(v)
	await snap("10b_fish", 0.6)
	for v in row:
		v.queue_free()
	me().lamp = true
	me().haul = 2
	_view(Vector3(8, -48, -86), Vector3(26, -55, -102))
	await snap("11_wreck", 1.5)
	var spot := world.beds.nearest_to(Vector3(0, -55, -105))
	var b := world.beds.spots[spot]
	_view(b + Vector3(1.5, 2.2, 2.5), b + Vector3(0, 0.4, 0))
	await snap("12_bait", 1.0)
	_view(Vector3(0, -50, -95), Vector3(8, -50, -108))
	world.lurker.head = Vector3(9, -51, -106)
	world.lurker.heading = Vector3(-0.8, 0.1, 0.5).normalized()
	world.lurker.net_head = world.lurker.head
	await wait(0.5)
	world.lurker._target_peer = 1
	world.lurker.mode = Lurker.Mode.WARN
	world.lurker._timer = 60.0
	await snap("13_lurker", 1.6)
	world.lurker._leave(99.0)
	me().lamp = false
	me().teleport(Vector3(0, 2, -45))
	Save.bag = [{"species": 0, "weight": 0.3, "value": 7}, {"species": 3, "weight": 6.0, "value": 52}]
	main.hud._shop()
	await snap("14_shop_panel", 0.5)
	main.hud.close_panel()
	main.hud._log()
	await snap("15_log", 0.5)
	main.hud.close_panel()
	main.menu.open_pause()
	await snap("16_pause", 0.4)
	finish()


func _friend(at: Vector3, yaw: float, color: int) -> Player:
	world.shoal.set_physics_process(true)
	Net.roster[99] = {"name": "Yahel", "color": color}
	world._sync_players()
	var p: Player = world.players[99]
	p.net_position = at
	p.global_position = at
	p.yaw = yaw
	p.line = Player.Line.FIGHT      # a state no fish will bite at
	p.bobber = Vector3(-6, 0, -72)
	p.hook = Vector3(-6, -5, -72)
	return p


func _view(from: Vector3, to: Vector3) -> void:
	me().teleport(from)
	me().oxygen = Save.tank_seconds() * 0.7
	face(to)


func snap(title: String, after: float) -> void:
	var hold := me().global_position if me() != null else Vector3.ZERO
	var left := after
	while left > 0.0:
		if me() != null and hold.y < 0.0:
			me().teleport(hold)
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, title])
