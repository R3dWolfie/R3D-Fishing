extends Node
## Puts the world and the screens together.

var world := World.new()
var hud := Hud.new()
var menu := Menu.new()


func _enter_tree() -> void:
	if GameServer.wanted():
		GameServer.prepare(GameServer.wanted())


func _ready() -> void:
	Net.set_world(world)
	if GameServer.wanted():
		world.name = "World"
		add_child(world)
		var server := GameServer.new()
		server.folder = GameServer.wanted()
		server.world = world
		add_child(server)
		return
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	vp.size_changed.connect(_fit_pixels)
	_fit_pixels()
	world.name = "World"
	hud.name = "Hud"
	menu.name = "Menu"
	hud.world = world
	add_child(world)
	add_child(hud)
	add_child(menu)
	Net.started.connect(func() -> void: hud.begin())
	Net.ended.connect(func(_r: String) -> void: hud.finish())


func _fit_pixels() -> void:
	## Keep the 3D picture about 300 lines tall, whatever the window size.
	var lines := float(get_window().size.y)
	var chunk := maxf(1.0, roundf(lines / 300.0))
	get_viewport().scaling_3d_scale = 1.0 / chunk
