extends Node3D
## One picture per piece or held tool, the same way every time, so models can be
## compared before and after: tools/shots.sh /folder round[:kind,kind]
## "all" takes every free piece in the build menu and every held tool.

const KINDS := [
	"chest", "tank", "trap", "chair", "rocking_chair", "bench", "bookshelf", "sawbench", "cnc",
	"tool:hammer", "workbench", "tool:axe", "tool:hoe", "parts_shelf", "trophy", "work_light", "tool_wall",
]
const TOOLS := ["hammer", "axe", "copper_axe", "pick", "copper_pick", "hoe", "can", "brush", "bucket", "paper_roller", "rod"]
## These face the camera with their back, so they're turned round for the picture.
const TURNED := ["chair", "rocking_chair", "bench", "stool"]
const SIDE := 600
## Their dressing asks the world about wind, smoke or wet ground, which this stage has none of.
const NEEDS_WORLD := ["campfire", "planter", "scarecrow", "lamp", "turbine", "sign", "sea_glass_chime", "greenhouse", "farm_stand",
	"tree_palm", "tree_pine", "tree_apple", "tree_cherry", "tree_lemon"]
const EXTRA := {"sign": "sign_board", "turbine": "turbine_blades"}

var base := Base.new()
var camera := Camera3D.new()
var room := Environment.new()
var _next := 1


func _ready() -> void:
	var out := ""
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	if out.is_empty():
		get_tree().quit(1)
		return
	add_child(base)
	base.set_process(false)
	base.set_physics_process(false)
	base.power.set_process(false)
	_stage()
	var kinds: Array = KINDS
	if only.size() == 1 and only[0] == "all":
		kinds = []
		for kind: String in Pieces.LIST:
			if Pieces.LIST[kind].slot == "free" and not Pieces.LIST[kind].get("wall_prop", false) and kind != "castle":
				kinds.append(kind)
		for tool: String in TOOLS:
			kinds.append("tool:" + tool)
	elif not only.is_empty():
		kinds = Array(only)
	Clock.now = 143.3
	RenderingServer.global_shader_parameter_set("wave_time", Clock.now)
	var shots := 0
	for kind: String in kinds:
		var holder := Node3D.new()
		add_child(holder)
		var box := _tool(holder, kind.trim_prefix("tool:")) if kind.begins_with("tool:") else _piece(holder, kind)
		if box.size == Vector3.ZERO:
			holder.queue_free()
			continue
		_aim(box)
		for frame in 3:
			await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var cut := image.get_region(Rect2i((image.get_width() - SIDE) / 2, (image.get_height() - SIDE) / 2, SIDE, SIDE))
		var path := "%s/%s.png" % [out, kind.replace(":", "_")]
		var error := cut.save_png(path)
		if error != OK:
			push_error("Couldn't write %s (%s)" % [path, error_string(error)])
			get_tree().quit(1)
			return
		print("PICTURE  %s  %d triangles" % [path, _triangles(holder)])
		shots += 1
		for p: Base.Piece in base.pieces.values():
			base._making.forget(p.id)
		base.pieces.clear()
		holder.queue_free()
		await get_tree().process_frame
	print("PICTURES  ", shots)
	get_tree().quit()


func _stage() -> void:
	var env := WorldEnvironment.new()
	room.background_mode = Environment.BG_COLOR
	room.background_color = Color("d9c3b0")
	room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color = Color("fff0dd")
	room.ambient_light_energy = 0.55
	env.environment = room
	add_child(env)
	_light(Vector3(-48, -33, 0), Color("fff2d8"), 0.78, true)
	_light(Vector3(-27, 148, 0), Color("d2ddff"), 0.42, false)
	_light(Vector3(-18, 72, 0), Color("fff0e3"), 0.2, false)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	camera.make_current()
	get_viewport().msaa_3d = Viewport.MSAA_4X


func _light(turn: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.rotation_degrees = turn
	light.shadow_enabled = shadows
	add_child(light)


## A round floor under the piece, a little wider than it.
func _plinth(holder: Node3D, size: Vector3) -> void:
	var k := MeshKit.new()
	var r := maxf(0.5, Vector2(size.x, size.z).length() * 0.62)
	k.rod(Vector3.DOWN * 0.12, Vector3.DOWN * 0.03, r - 0.02, r + 0.02, 32, Color("9c6f58"))
	k.rod(Vector3.DOWN * 0.03, Vector3.ZERO, r + 0.02, r - 0.03, 32, Color("c99a78"))
	base._mesh(holder, k.commit()).set_meta("plinth", true)


func _data(kind: String) -> Dictionary:
	match kind:
		"chest", "parts_shelf":
			return {"items": {}}
		"tank":
			return {"species": 2, "weight": 5.0}
		"trap":
			return {"fish": [{"species": 0, "weight": 0.5}, {"species": 1, "weight": 0.9}, {"species": 0, "weight": 0.4}], "next": 999.0}
		"trophy":
			return {"species": 2, "weight": 6.4, "who": "Red"}
		"lamp", "work_light", "moon_lamp", "candle":
			return {"on": true}
	return {}


## Builds the piece the way the base does for free pieces, without the ground under it.
func _piece(holder: Node3D, kind: String) -> AABB:
	if not Pieces.LIST.has(kind):
		print("round: no piece called ", kind)
		return AABB()
	var p := Base.Piece.new()
	p.id = _next
	_next += 1
	p.kind = kind
	p.data = _data(kind)
	p.pos = Vector3.ZERO
	p.yaw = PI if kind in TURNED else 0.0
	base.pieces[p.id] = p
	var root := Node3D.new()
	p.node = root
	root.rotation.y = p.yaw
	var body := StaticBody3D.new()
	root.add_child(body)
	p.parts["body"] = body
	if kind in RoomFurniture.PIECES:
		RoomFurniture.furnish(base, p, root, body)
	elif kind in Cookbook.PIECES:
		KitchenLooks.furnish(base, p, root, body)
	elif kind in Homely.NEW:
		Homely.furnish(base, p, root, body)
	elif DiveGear.PIECES.has(kind) or AnimalHome.managed(kind) or kind in NEEDS_WORLD:
		base._mesh(root, Pieces.sample(kind))
		if EXTRA.has(kind):
			var extra := base._mesh(root, Pieces.plain(EXTRA[kind]))
			extra.position = Vector3(0, 4.25, -0.4) if kind == "turbine" else Vector3.ZERO
	else:
		match kind:
			"sprinkler": base._mesh(root, Pieces.plain("sprinkler_post"))
			"sign": base._mesh(root, Pieces.plain("sign_post"))
			"lamp": base._mesh(root, Pieces.plain("lamp_post"))
			"aquarium", "castle": pass
			_: base._mesh(root, Pieces.sample(kind))
		base._furnish(p, root)
		PowerLooks.furnish(base, p, root)
		if Waterworks.CAPACITY.has(kind):
			WaterLooks.furnish(base, p, root)
	holder.add_child(root)
	if not DiveGear.PIECES.has(kind) and not AnimalHome.managed(kind) and kind not in NEEDS_WORLD:
		base._dress(p)
	var box := _bounds(root)
	_plinth(holder, box.size)
	return box


func _tool(holder: Node3D, id: String) -> AABB:
	var mi := MeshInstance3D.new()
	mi.mesh = Items.mesh_of(id)
	mi.material_override = Scenery.material()
	mi.rotation = Vector3(0.0, 0.5, -0.35)
	holder.add_child(mi)
	return _bounds(holder)


func _bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Everything drawn for the piece apart from the floor under it.
func _triangles(holder: Node3D) -> int:
	var count := 0
	for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and not mi.has_meta("plinth"):
			for surface in mi.mesh.get_surface_count():
				count += mi.mesh.surface_get_array_len(surface) / 3
	return count


func _aim(box: AABB) -> void:
	var focus := box.get_center()
	var size := box.size
	camera.size = maxf(0.8, maxf(size.y * 1.05 + size.z * 0.35, maxf(size.x, size.z) * 1.12) * 1.18)
	camera.position = focus + Vector3(0.55, 0.62, 1.0).normalized() * 12.0
	camera.look_at(focus)
