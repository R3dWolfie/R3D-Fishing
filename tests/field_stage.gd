extends Bot
## Pictures of the tractor, its fields and the packing table: field_stage.tscn -- --out=/folder [--only=farm,tools]

const Fixture := preload("res://tests/field_fixture.gd")
const SCENES := ["farm", "night", "tools", "seat", "ride", "shed", "slope", "table", "pack", "cards", "walk", "gull", "table_night", "tris"]

var _out := ""
var _only: PackedStringArray = SCENES
var _cam := Camera3D.new()
var b: Base
var at := {}
var t: Tractor


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",", false)
	seed(4179)
	await start()
	get_window().content_scale_size = get_window().size
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.tips = false
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.places = false
	get_viewport().scaling_3d_scale = 1.0
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "free_ideas": true}
	Save.player_name = "Clover"
	Save.look_of_me = Wardrobe.of_animal("otter")
	Net.play_solo()
	b = world.base
	world.lurker.set_physics_process(false)
	world.add_child(_cam)
	_cam.far = 610.0
	for scene: String in SCENES:
		if scene in _only:
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _farm_up(part := 0.3, plots := [], moist := 0.5) -> void:
	Clock.now = Clock.DAY * (8.0 + part)
	var f := Fixture.new(world.terrain)
	world.shipyard.reset()
	at = f.farm(3, 3, plots, moist)
	b.load_state(f.rows)
	Fixture.clear(world.harvest)
	me().teleport(f.ground(Vector3(-20, 0, 1)) + Vector3.UP * 0.1)
	await wait(1.2)
	t = world.fields.tractor()


func _snap(name_: String) -> void:
	for frame in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))
	print("PICTURE ", name_)


func _look(from: Vector3, to: Vector3, fov := 42.0) -> void:
	_cam.make_current()
	_cam.position = from
	_cam.look_at(to)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	main.hud._root.hide()
	me().visible = false


func _mixed() -> Array:
	var out: Array = []
	for row: Array in [["carrot", 1.0], ["kale", 1.0], ["sweetcorn", 1.0], ["tomato", 0.8], ["pumpkin", 1.0], ["potato", 0.6]]:
		out.append(Garden.plant(row[0], 1, row[1], row[1] * 0.9))
	return out


## The tractor out on the field, somebody at the wheel and a friend behind.
func _out_there(where := Vector3(-24, 0, 7.4), yaw := PI, bend := 0.0) -> void:
	var yard := world.shipyard
	if t.berth == Ship.Berth.HELD:
		yard._release(t)
	where.y = world.terrain.height(where.x, where.z)
	yard._snap(t, where, yaw)
	t._axle = Vector3.INF
	t.items = {"carrot": 44, "kale": 20, "sweetcorn": 12, "pumpkin": 7, "seed_carrot": 9, "tomato": 21}
	t.jar = 0.8
	t.look_finished()
	for i in [0, 1]:
		var old := t.get_node_or_null("Crew%d" % i)
		if old != null:
			old.free()
		var c := Critter.new()
		c.name = "Crew%d" % i
		c.look = Wardrobe.of_animal(["otter", "sheep"][i])
		c.top_level = true
		t.add_child(c)
		c.sitting = true
	await wait(0.3)
	if bend != 0.0:
		t._axle = t._axle.rotated(Vector3.UP, 0.0)
	_seat_them()
	await wait(0.4)
	_seat_them()
	await wait(0.1)


func _seat_them() -> void:
	for i in [0, 1]:
		var c: Node3D = t.get_node("Crew%d" % i)
		var seat := t.seat_pose(i, true)
		c.global_transform = Transform3D(t.seat_lean(i) * seat.basis, seat.origin)


func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z) + y, z)


func _farm() -> void:
	await _farm_up(0.30, _mixed())
	await _out_there()
	t.tool = Tractor.PICK
	t.look_finished()
	t.motion = t.basis * Vector3.FORWARD * 2.0
	t.busy = Time.get_ticks_msec() * 0.001 + 3.0
	_look(_at(-16.5, 3.4, 13.0), t.global_position + Vector3(0.2, 0.7, -0.6))
	await wait(0.5)
	_seat_them()
	await _snap("farm")
	_look(_at(-18.0, 9.5, 17.0), _at(-24, 0, 4))
	await _snap("farm_high")


func _night() -> void:
	await _farm_up(0.80, _mixed())
	await _out_there()
	t.lamp = true
	t.look_finished()
	_look(_at(-18.0, 2.6, 13.5), t.global_position + Vector3(0, 0.8, 0))
	await wait(0.5)
	_seat_them()
	await _snap("night")
	_look(_at(-19.0, 2.6, 3.5), _at(-24, 1.4, -2.6))
	await wait(1.5)
	await _snap("shed_night")


func _tools() -> void:
	var plots: Array = []
	for i in 6:
		plots.append(Garden.empty(0, true))
		plots[i]["weed"] = i % 2 == 0
	for i in 4:
		await _farm_up(0.34, [plots, [Garden.empty()], _young(), _mixed()][i], 0.3)
		await _out_there()
		t.tool = i
		t.look_finished()
		t.motion = t.basis * Vector3.FORWARD * 2.0
		t.busy = Time.get_ticks_msec() * 0.001 + 4.0
		_look(t.to_global(Vector3(2.7, 1.7, -3.9)), t.to_global(Vector3(0, 0.6, -0.8)))
		await wait(0.8)
		_seat_them()
		await _snap("tool%d" % i)


func _young() -> Array:
	return [Garden.plant("carrot", 1, 0.3, 0.2), Garden.plant("kale", 1, 0.5, 0.4), Garden.plant("pea", 1, 0.4, 0.2)]


func _seat() -> void:
	await _farm_up(0.32, _mixed())
	t.items = {"seed_carrot": 12, "carrot": 30}
	me().teleport(_at(-22.0, 0.1, 0.2))
	await wait(0.3)
	world.shipyard.order(t.id, "board")
	await wait(0.4)
	world.shipyard.order(t.id, "launch")
	await wait(0.3)
	press("forward")
	await wait(1.9)
	me().visible = true
	me().camera.make_current()
	main.hud._root.show()
	await _snap("seat")
	await tap("turn")
	await wait(0.4)
	await _snap("seat_seeder")
	me().pitch = -0.7
	await wait(0.5)
	await _snap("seat_down")
	press("forward", false)
	me().yaw += 2.6
	await wait(0.4)
	await _snap("seat_back")
	world.shipyard.order(t.id, "leave")
	await wait(0.4)


func _ride() -> void:
	await _farm_up(0.32, _mixed())
	await _out_there()
	t.crew[1] = 1
	world.shipyard.riders[1] = t
	t.get_node("Crew1").hide()
	await wait(0.5)
	me().visible = true
	me().camera.make_current()
	main.hud._root.show()
	_seat_them()
	await _snap("ride")
	t.crew[1] = 0
	world.shipyard.riders.erase(1)


func _shed() -> void:
	await _farm_up(0.30, _mixed())
	t.items = {"carrot": 44, "kale": 20}
	t.look_finished()
	_look(_at(-19.2, 2.4, 3.2), _at(-24, 1.3, -2.4))
	await wait(0.5)
	await _snap("shed")
	_look(_at(-28.6, 2.2, -7.0), _at(-24, 1.2, -2.4))
	await _snap("shed_back")
	me().visible = true
	me().camera.make_current()
	main.hud._root.show()
	me().teleport(_at(-21.6, 0.1, -0.2))
	face(t.yard.dock_piece(t.dock).pos + Vector3(1.34, 0.95, 1.3))
	await wait(0.4)
	await _snap("shed_eyes")


func _slope() -> void:
	await _farm_up(0.30, _mixed())
	await _out_there(Vector3(-15.0, 0, -2.0), 0.9)
	_look(t.to_global(Vector3(6.0, 2.2, 1.0)), t.to_global(Vector3(0, 0.7, 0.8)))
	await wait(0.3)
	_seat_them()
	await _snap("slope")
	_look(t.to_global(Vector3(0.5, 1.6, -7.0)), t.to_global(Vector3(0, 0.9, 0)))
	await _snap("slope_front")


func _pack_up(way := "post") -> Base.Piece:
	var p: Base.Piece = b.pieces[at.table]
	p.data.merge({"cards": [{"id": 1, "who": "pip", "asks": [["carrot", 2], ["egg", 1], ["fruit", 1]], "day": 8, "reg": false}, {"id": 2, "who": "barnaby", "asks": [["pumpkin", 1], ["radish", 2], ["jar", 1]], "day": 8, "reg": true}],
		"note": {"who": "gus", "words": "My shelf is full and I'm in a good mood."}, "next": 99.0, "tin": {FarmStand.my_key(): 84}}, true)
	var box: Array = []
	for row: Array in [["pumpkin", -0.22, -0.10], ["carrot", 0.02, -0.14], ["carrot", 0.05, -0.02], ["kale", 0.22, -0.08], ["tomato", -0.24, 0.13], ["tomato", -0.10, 0.15], ["egg", 0.06, 0.16], ["egg", 0.15, 0.17], ["sweetcorn", 0.24, 0.10], ["apple", -0.05, 0.04]]:
		box.append({"i": row[0], "x": row[1], "z": row[2], "y": BoxData.lie(box, row[0], row[1], row[2]), "r": box.size() * 1.7, "by": FarmStand.my_key(), "f": row[0] in ["carrot", "kale"]})
	p.data.box = box
	b._tell(p)
	return p


func _table_cam(p: Base.Piece, from: Vector3, to: Vector3, fov := 42.0) -> void:
	_look(p.node.to_global(from), p.node.to_global(to), fov)


func _table() -> void:
	await _farm_up(0.28)
	var p := _pack_up()
	_table_cam(p, Vector3(1.5, 2.3, 3.2), Vector3(0, 1.0, 0))
	await wait(0.5)
	await _snap("table")
	_table_cam(p, Vector3(-0.45, 2.1, 1.05), Vector3(-0.42, 0.95, 0.05), 48.0)
	await _snap("box")


func _pack() -> void:
	await _farm_up(0.28)
	var p := _pack_up()
	me().visible = true
	me().camera.make_current()
	main.hud._root.show()
	Save.give({"carrot": 5, "apple": 2})
	me().hold_item("carrot")
	me().teleport(p.node.to_global(Vector3(-0.4, 0.1, 1.25)))
	face(p.node.to_global(BoxLooks.BOX + Vector3(0.16, 0.06, 0.02)))
	await wait(0.6)
	await _snap("pack")
	face(p.node.to_global(BoxLooks.LID_AT))
	await wait(0.4)
	await _snap("pack_lid")


func _cards() -> void:
	await _farm_up(0.28)
	var p := _pack_up()
	me().visible = true
	me().camera.make_current()
	main.hud._root.show()
	me().hold("hand")
	me().teleport(p.node.to_global(Vector3(-0.2, 0.1, 1.15)))
	face(p.node.to_global(BoxLooks.card_at(1)))
	await wait(0.6)
	await _snap("cards")


func _send(way: String) -> Base.Piece:
	await _farm_up(0.30)
	var p := _pack_up()
	main.hud._root.hide()
	_table_cam(p, Vector3(2.6, 2.2, 4.2), Vector3(0.1, 1.2, 0.3), 48.0)
	await wait(0.3)
	world.fields.boxes._shut(p)
	p.data.shut[0].way = way
	p.data.shut[0].goes = Clock.now + 2.4
	b._tell(p)
	await wait(0.33)
	await _snap(way + "_lid")
	await wait(0.6)
	await _snap(way + "_over")
	return p


func _walk() -> void:
	var p := await _send("walk")
	await until(func() -> bool: return p.data.has("sent"), 6.0)
	for i in 5:
		await wait(0.85)
		await _snap("walk%d" % i)


func _gull() -> void:
	var p := await _send("post")
	await until(func() -> bool: return p.data.has("sent"), 6.0)
	for i in 5:
		await wait(0.65)
		await _snap("gull%d" % i)


func _table_night() -> void:
	await _farm_up(0.82)
	var p := _pack_up()
	_table_cam(p, Vector3(1.5, 2.3, 3.2), Vector3(0, 1.0, 0))
	await wait(0.5)
	await _snap("table_night")


func _tris() -> void:
	await _farm_up()
	for kind: String in FieldData.KINDS + ["farm_stand", "planter", "popcorn_cart", "greenhouse"]:
		print("NOTE  %s %d triangles" % [kind, _count(Pieces.sample(kind))])
	for root: Node3D in [t._body, t._cart_node]:
		var n := 0
		for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			n += _count(m.mesh)
		print("NOTE  tractor part %d triangles" % n)
	print("NOTE  crop %d, clump %d" % [_count(Pieces.crop("carrot", 4)), _count(FieldRow.crop("carrot", 4))])


static func _count(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n
