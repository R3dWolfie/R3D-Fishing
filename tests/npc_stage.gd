extends Bot
## Frames in a row of neighbours and islanders living their day, to judge how they move:
## tools/shots.sh /folder npc[:walk,hello,follow,visitor,chat,isle,isle_walk]

const Fixture := preload("res://tests/neighbour_fixture.gd")
const ROOM := Vector3i(1, 0, -15)
const SECOND := Vector3i(-1, 0, -17)
const SHOT := Vector2i(450, 300)

var _out := ""
var _only := ""
var _cam := Camera3D.new()
var _n: Neighbours
var _info: Dictionary
var _next_door: Dictionary
var _frames: Array[Image] = []
var _you := Critter.new()        # the player's body, which a clean screen hides


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	if _out.is_empty():
		get_tree().quit(1)
		return
	seed(5150)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	# The sheet is half size anyway, and the software display is slow.
	get_viewport().scaling_3d_scale = 0.5
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Settings.now.bubbles = true
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.clean = true
	world.lurker.set_physics_process(false)
	me().set_physics_process(false)
	_n = world.neighbours
	world.add_child(_cam)
	_cam.far = 400.0
	_cam.make_current()
	_build()
	_you.look = Save.look_of_me
	world.add_child(_you)
	await get_tree().physics_frame
	for scene: String in ["walk", "hello", "follow", "visitor", "chat", "isle", "isle_walk"]:
		if _only.is_empty() or scene in _only.split(","):
			_reset()
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _build() -> void:
	var f := Fixture.new()
	_info = f.room(ROOM, 2)
	_next_door = f.room(SECOND, 1)
	for x in range(-2, 3):
		for z in range(-18, -11):
			if Vector3i(x, 0, z) not in [ROOM, SECOND] and not f.rows.any(func(row: Array) -> bool:
				return row[1] == "floor" and row[2] == Vector3i(x, 0, z)):
				f.put("floor", Vector3i(x, 0, z))
	f.prop("campfire", Vector3(-3.6, 1.3, -41.1))
	f.prop("bench", Vector3(-5.55, 1.3, -41.7), -PI / 2)
	f.prop("stool", Vector3(-2.7, 1.3, -39.8))
	f.prop("aquarium", Vector3(-1.72, 1.3, -38.40), PI / 2)
	f.prop("flower_bed", Vector3(-5.9, 1.3, -44.8), PI / 2)
	var plots: Array = []
	for j in 6:
		plots.append(Garden.plant("carrot", 0, 0.9, 0.8))
	f.prop("planter", Vector3(-0.94, 1.3, -47.22), PI / 12, {"plots": plots, "rich": 1, "moisture": 0.7})
	world.base.load_state(f.rows)
	_n.rooms.index()


func _reset() -> void:
	for id: int in _n.homes.keys():
		_n.homes.erase(id)
		_n.publish(id)
	_n.visits.reset()
	_frames.clear()


## A resident record as if they had lived here a while.
func _move_in(who: String, at: Vector3, room := {}) -> int:
	var id: int = (room if not room.is_empty() else _info).mat
	_n.homes[id] = {"who": who, "mat": id, "at": world.base.pieces[id].pos, "plan": NeighbourPose.still(at, NeighbourPose.WAIT),
		"phase": "", "day": Clock.day(), "watered": [], "lights": [], "leaving": false, "parcel": "",
		"landing": Neighbours.PIER, "layout": _n._layout, "welcome": ""}
	_n.publish(id)
	return id


func _walk_me(to: Vector3, seconds: float) -> void:
	var from := me().global_position
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		var at := from.lerp(to, clampf(t / seconds, 0.0, 1.0))
		at.y = world.base._surface_under(at + Vector3.UP * 0.3)
		me().teleport(at)
		face(at + (to - from).normalized() * 3.0 + Vector3.UP * 1.2)


func _walk() -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.0 + 0.5575)
	_n.rooms.index()
	_move_in("briar", _n.walk.stand(ROOM))
	_n.homes[_info.mat].phase = "visit"
	me().teleport(Vector3(4.5, 1.3, -58))
	_view(Vector3(-6.8, 5.2, -33.8), Vector3(-0.6, 1.0, -42.6), 50.0)
	await wait(0.4)
	for i in 6:
		await _grab()
		await wait(1.1)
	_sheet("walk")


func _hello() -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.0 + 0.09)
	var at := Pieces.center(ROOM) + Vector3(0, 0, 3.4)
	_move_in("fig", at)
	me().teleport(Vector3(-4.0, 1.3, -38.6))
	face(Vector3(-4, 2.2, -50))
	_view(Vector3(3.6, 5.3, -32.2), Vector3(-1.6, 1.0, -40.6), 56.0)
	await wait(0.3)
	for i in 6:
		await _grab()
		await wait(2.2)
	_sheet("hello")


func _follow() -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.0 + 0.30)
	var at := Pieces.center(ROOM) + Vector3(0, 0, 3.4)
	var id := _move_in("dew", at)
	me().teleport(at + Vector3(0.5, 0, 1.6))
	face(at + Vector3.UP)
	await wait(0.3)
	if "company" in _n:
		check(_n.company.come_along(id, me()), "dew comes along")
	_view(Vector3(-9.5, 7.4, -33.6), Vector3(-2.6, 1.0, -43.0), 58.0)
	var path := [Vector3(-2.2, 1.3, -38.8), Vector3(-4.6, 1.3, -40.2), Vector3(-4.6, 1.3, -44.6), Vector3(-1.6, 1.3, -46.4)]
	for i in path.size():
		await _walk_me(path[i], 2.0)
		await _grab()
	await wait(1.6)
	await _grab()
	await wait(1.6)
	await _grab()
	_sheet("follow")


func _visitor() -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.0 + 0.22)
	me().teleport(Vector3(-3.0, 1.3, -40.5))
	await wait(0.1)
	var v := _n.visits
	v.next = Clock.now / Clock.DAY
	if not v._to_pier(1, me()):
		check(false, "a visitor finds a berth")
		return
	v.visit.thanked = {}
	v.visit.turn = 0
	v._publish()
	var times: PackedFloat32Array = v.visit.plan.times
	Clock.now += times[-1] + 0.1
	await wait(0.4)
	_view(Vector3(-10.5, 7.6, -31.0), Vector3(-1.6, 1.0, -43.0), 56.0)
	await _grab()
	await _walk_me(Vector3(-4.5, 1.3, -44.0), 3.0)
	await _grab()
	await wait(3.0)
	await _grab()
	await _walk_me(Vector3(-1.5, 1.3, -37.0), 3.0)
	await _grab()
	await wait(3.0)
	await _grab()
	await wait(3.0)
	await _grab()
	_sheet("visitor")


## Two neighbours visiting: one waits, the other comes over, and they pass the time.
func _chat() -> void:
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.0 + 0.4565)
	_n.rooms.index()
	var one := _move_in("sol", _n.walk.stand(ROOM + Vector3i(0, 0, 1)))
	var two := _move_in("kip", _n.walk.stand(SECOND + Vector3i(0, 0, 2)), _next_door)
	_n.homes[one].phase = "tank"
	_n.homes[two].phase = "tank"
	# They've said hello today already, so they keep to their visit.
	for id: int in [one, two]:
		_n.company._greeted["%d:%d" % [id, me().id]] = Clock.day()
	me().teleport(Vector3(-6.0, 1.3, -38.2))
	face(Vector3(-1.0, 2.0, -46.0))
	_view(Vector3(-9.6, 4.4, -37.6), Vector3(-0.6, 1.0, -46.5), 46.0)
	await wait(0.3)
	for i in 6:
		await _grab()
		await wait(2.4)
	_sheet("chat")


## An islander passing close by on their way to work.
func _isle() -> void:
	var site: IsleSite = world.isles.sites[0]
	var start := Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.0 + IsleResident.TIMES[1])
	Clock.now = start + 2.0
	var mid := site.bed.lerp(site.work, 0.5)
	var side := Vector3.UP.cross(site.work - site.bed).normalized()
	var stand := mid + side * 2.6
	stand.y = world.terrain.height(stand.x, stand.z)
	me().teleport(stand)
	face(site.bed + Vector3.UP)
	_view(mid + side * 9.0 + Vector3.UP * 4.5 - (site.work - site.bed).normalized() * 3.0, mid + Vector3.UP * 0.8, 50.0)
	await wait(0.3)
	for i in 6:
		await _grab()
		await wait(1.0)
	_sheet("isle")


## Walking with an islander on their own island.
func _isle_walk() -> void:
	var site: IsleSite = world.isles.sites[0]
	Clock.now = Clock.DAY * (floorf(Clock.now / Clock.DAY) + 1.0 + 0.20)
	var near := site.work + Vector3(1.6, 0, 1.2)
	near.y = world.terrain.height(near.x, near.z)
	me().teleport(near)
	face(site.work + Vector3.UP)
	await wait(0.3)
	if "walks" in world.isles:
		check(world.isles.walks.start(0, me()), "purl comes for a walk")
	var path: Array[Vector3] = []
	for step: Vector2 in [Vector2(2, 6), Vector2(4, 10), Vector2(1, 13), Vector2(-3, 11)]:
		path.append(site.ground(step))
	_view(site.ground(Vector2(12, 14)) + Vector3.UP * 7.0, site.ground(Vector2(1, 7)) + Vector3.UP * 0.8, 58.0)
	for at: Vector3 in path:
		await _walk_me(at, 2.2)
		await _grab()
	await wait(1.5)
	await _grab()
	await wait(1.5)
	await _grab()
	_sheet("isle_walk")


func _view(at: Vector3, look: Vector3, fov: float) -> void:
	_cam.position = at
	_cam.look_at(look)
	_cam.fov = fov
	_cam.reset_physics_interpolation()


func _grab() -> void:
	for frame in 2:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.resize(SHOT.x, SHOT.y, Image.INTERPOLATE_LANCZOS)
	_frames.append(image)


## Six frames, read left to right and top to bottom.
func _sheet(name_: String) -> void:
	if _frames.is_empty():
		return
	var columns := 3
	var rows := ceili(_frames.size() / float(columns))
	var sheet := Image.create(SHOT.x * columns, SHOT.y * rows, false, _frames[0].get_format())
	for i in _frames.size():
		sheet.blit_rect(_frames[i], Rect2i(Vector2i.ZERO, SHOT), Vector2i(i % columns * SHOT.x, i / columns * SHOT.y))
	var path := _out.path_join(name_ + ".webp")
	var error := sheet.save_webp(path, true, 0.88)
	if error == OK:
		print("PICTURE ", path, " ", sheet.get_size())
	else:
		check(false, "could not save %s" % path)
	_frames.clear()


func _process(_delta: float) -> void:
	if world != null and world.me != null:
		_you.position = world.me.global_position
		_you.rotation.y = world.me.yaw if "yaw" in world.me else 0.0

