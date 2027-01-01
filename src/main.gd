extends Node
## Puts the world and the screens together.

var world: World
var hud: Hud
var menu: Menu
var _closing := false


func _enter_tree() -> void:
	if Updates.relaunching:
		return
	if GameServer.wanted():
		GameServer.prepare(GameServer.wanted())


func _ready() -> void:
	if Updates.relaunching:
		return
	world = World.new()
	Net.set_world(world)
	if GameServer.wanted():
		world.name = "World"
		add_child(world)
		var server := GameServer.new()
		server.folder = GameServer.wanted()
		server.world = world
		add_child(server)
		return
	get_tree().auto_accept_quit = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	vp.size_changed.connect(_fit_pixels)
	_fit_pixels()
	Settings.changed.connect(func(key: String) -> void:
		if key == "pixels":
			_fit_pixels()
		elif key == "pause":
			_stop_time())
	Controls.menus_changed.connect(_stop_time)
	hud = Hud.new()
	menu = Menu.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	world.name = "World"
	hud.name = "Hud"
	menu.name = "Menu"
	hud.world = world
	add_child(world)
	add_child(hud)
	add_child(menu)
	# A theme doesn't reach through the layers by itself.
	var look := UiKit.theme()
	for layer: Node in [hud, menu]:
		for c in layer.get_children():
			if c is Control:
				c.theme = look
	Net.started.connect(func() -> void: hud.begin())
	Net.ended.connect(func(_r: String) -> void:
		hud.finish()
		get_tree().paused = false)


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST or _closing or Net.dedicated or Updates.relaunching:
		return
	_closing = true
	await Net.leave_gracefully()
	get_tree().quit()


func _fit_pixels() -> void:
	## Keep the 3D picture about this many lines tall, whatever the window size.
	var scale_ := scale_for(get_window().size.y, Settings.now.pixels)
	if Settings.now.pixels == 0 and OS.get_name() == "macOS":
		# A Mac's screen has four dots for every one the eye is meant to see. Drawing them all makes it crawl.
		scale_ = 1.0 / maxf(1.0, roundf(DisplayServer.screen_get_scale(get_window().current_screen)))
	get_viewport().scaling_3d_scale = scale_


## Always a whole number of screen pixels for each of ours, so they stay even.
static func scale_for(lines: int, want: int) -> float:
	return 1.0 / maxf(1.0, roundf(float(lines) / want)) if want > 0 else 1.0


## Alone, menus can stop time. With others around it has to go on.
func _stop_time() -> void:
	var alone := Net.active and multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	var stop: bool = Settings.now.pause == 1 and Controls.pausing or Settings.now.pause == 2 and Controls.menu_open
	get_tree().paused = alone and stop
