extends Bot
## tools/shots.sh /folder toys[:name,name]: the three wind-up toys at a small garden bed. With
## --frames=N a scene is taken as N pictures, --every=F game frames apart, for looking at moves.

const SCENES := ["farm", "asleep", "wind", "pick", "head", "plant", "wrong", "water", "feet", "full", "prompt", "hand", "mouths", "poles"]

var folder := ""
var only := ""
var part := ""                     # --part=chest,kiln: only these of a scene
var frames := 1
var every := 6
var cam := Camera3D.new()
var spot := Vector3.ZERO
var yaw := 0.35
var bed: Base.Piece
var crab: Base.Piece
var mole: Base.Piece
var snail: Base.Piece
var chest: Base.Piece
var _id := 1


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
		if arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=").to_int()
		if arg.begins_with("--every="):
			every = arg.trim_prefix("--every=").to_int()
	if folder.is_empty():
		finish()
		return
	seed(11)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.tips = false
	Settings.now.fov = 68.0
	main._fit_pixels()
	get_viewport().msaa_3d = Viewport.MSAA_4X
	Save.player_name = "Hazel"
	Save.tools = ["rod", "axe", "hammer", "can"]
	Net.play_solo()
	await wait(0.2)
	Net.set_rule("free_building", true)
	for rule: String in ["hunger", "thirst"]:
		Net.set_rule(rule, 0.0)
	world.lurker.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	cam.make_current()
	me().set_physics_process(false)
	me().hands.set_physics_process(false)
	Controls.clean = true
	spot = _flat()
	print("SPOT ", spot)
	for scene: String in SCENES:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


## Level grass near the beach with room round it.
func _flat() -> Vector3:
	var best := Vector3(4.0, world.terrain.height(4.0, -27.0), -27.0)
	var worst := INF
	for x in range(-44, 44, 2):
		for z in range(-44, 24, 2):
			var y := world.terrain.height(x, z)
			if y < 1.8 or y > 7.0 or Vector2(x - Scenery.SHOP.x, z - Scenery.SHOP.z).length() < 12.0 or world.harvest.covers(Vector3(x, y, z), 5.0):
				continue
			var rough := 0.0
			for dx in range(-4, 5, 2):
				for dz in range(-4, 5, 2):
					rough += absf(world.terrain.height(x + dx, z + dz) - y)
			if rough < worst:
				worst = rough
				best = Vector3(x, y, z)
	return best


func ground(x: float, z: float, up := 0.0) -> Vector3:
	var at := spot + Basis(Vector3.UP, yaw) * Vector3(x, 0, z)
	at.y = world.terrain.height(at.x, at.z) + up
	return at


func put(kind: String, x: float, z: float, turned := 0.0, data := {}) -> Base.Piece:
	var at := ground(x, z)
	var why := world.base.why_not(kind, Vector3i.ZERO, 0, at, yaw + turned)
	check(why.is_empty(), "%s can stand at %.1f, %.1f%s" % [kind, x, z, ": " + why if why else ""])
	world.base._add(_id, kind, Vector3i.ZERO, 0, at, yaw + turned, data, false)
	_id += 1
	return world.base.pieces[_id - 1]


## One bed, the three round it, a box of seeds and a chest, and a barrel of rain.
func farm(crops: Array, grown: Array, wound := 500.0, moisture := 0.6) -> void:
	world.base.load_state([])
	_id = 1
	Clock.now = Clock.DAY * 4.25
	var plots: Array[Dictionary] = []
	for i in 6:
		if crops[i].is_empty():
			plots.append(Garden.empty(1))
			plots[i]["was"] = "tomato"
		else:
			plots.append(Garden.plant(crops[i], 1, grown[i], grown[i] * 0.7))
	bed = put("planter", 0, 0, 0.0, {"plots": plots, "moisture": moisture, "rich": 0})
	crab = put(TidyData.CRAB, 0.35, 0.5 + ToyWays.AWAY, PI, {"out": {}, "wound": wound})
	mole = put(TidyData.MOLE, -0.9 - 0.5, 0.1, PI / 2, {"out": {}, "wound": wound, "seeds": {"seed_tomato": 5}})
	snail = put(TidyData.SNAIL, 0.1, -0.5 - 0.55, PI / 2, {"out": {}, "wound": wound, "drops": 4})
	chest = put("chest", 2.6, 0.6, -0.5, {"items": {"tomato": 7, "seed_tomato": 9}})
	put("barrel", -1.9, -1.8, 0.0, {"water": 14})
	crab.data["line_links"] = PackedInt32Array([chest.id])
	crab.data["line_ways"] = {chest.id: 1}
	mole.data["line_links"] = PackedInt32Array([chest.id])
	mole.data["line_ways"] = {chest.id: -1}
	for p: Base.Piece in world.base.pieces.values():
		world.base._tell(p)
	world.base.tidy.invalidate()
	await wait(0.6)


func look(from: Vector3, to: Vector3, fov := 46.0) -> void:
	cam.position = from
	cam.look_at(to)
	cam.fov = fov
	me().teleport(from + Vector3(0, -1.0, 0) + (from - to).normalized() * 3.0)


func snap(name_: String) -> void:
	for i in frames:
		if i > 0:
			for f in every:
				await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("%s%s.png" % [name_, "_%03d" % i if frames > 1 else ""]))
	print("PICTURE  %s" % name_)


const RIPE := ["tomato", "carrot", "tomato", "tomato", "pea", "tomato"]


func _farm() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 1.0, 0.7, 1.0])
	look(ground(2.9, 3.6, 2.0), ground(0.1, 0.0, 0.45), 42.0)
	await wait(1.0)
	await snap("farm")


func _asleep() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 1.0, 0.7, 1.0], 0.0)
	look(ground(-0.6, 4.0, 1.9), ground(-0.1, 0.2, 0.45), 40.0)
	await wait(1.0)
	await snap("asleep")


func _wind() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.9], 0.0)
	look(ground(-0.6, 4.0, 1.9), ground(-0.1, 0.2, 0.45), 40.0)
	await wait(0.5)
	for p: Base.Piece in [mole, crab, snail]:
		world.base.tidy._wind(p, me())
	await snap("wind")


func _job(what: String, p: Base.Piece, oops: int, slot := -1) -> void:
	var chance: Dictionary = {}
	var work := world.base.tidy.work
	work._free.clear()
	work._last.clear()
	var next := work._next(p)
	check(not next.is_empty(), "%s has something to do" % what)
	if next.is_empty():
		return
	next.oops = oops
	if slot >= 0:
		next.slot = slot
	if p.kind == TidyData.MOLE:
		next.due = Clock.now + (ToyWays.DIG_WRONG if oops else ToyWays.DIG)
	elif p.kind == TidyData.SNAIL:
		next.due = Clock.now + (ToyWays.SPRAY_FEET if oops else ToyWays.SPRAY)
	work.jobs[p.id] = next
	world.base.tidy.tell_toy(p.id, ToyWork.Act.GO, next)


func _pick() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.95])
	look(ground(2.0, 2.9, 1.5), ground(0.3, 0.3, 0.5), 44.0)
	await wait(0.4)
	bed.data.plots[0].grown = 1.0
	world.base._tell(bed)
	_job("the crab", crab, 0)
	await snap("pick")


func _head() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.95])
	look(ground(1.2, -1.4, 1.5), ground(0.5, 0.9, 0.6), 44.0)
	await wait(0.4)
	bed.data.plots[5].grown = 1.0
	world.base._tell(bed)
	_job("the crab", crab, 1)
	await snap("head")


func _plant() -> void:
	await farm(["tomato", "carrot", "tomato", "", "pea", "tomato"], [0.6, 0.8, 0.9, 0.0, 0.7, 0.95])
	look(ground(-1.6, 2.7, 1.5), ground(-0.7, 0.1, 0.5), 44.0)
	await wait(0.4)
	_job("the mole", mole, 0)
	await snap("plant")


func _wrong() -> void:
	await farm(["tomato", "carrot", "tomato", "", "pea", ""], [0.6, 0.8, 0.9, 0.0, 0.7, 0.0])
	look(ground(-1.0, 3.2, 1.6), ground(-0.4, 0.1, 0.45), 44.0)
	await wait(0.4)
	_job("the mole", mole, 1, 3)
	await snap("wrong")


func _water() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.95], 500.0, 0.45)
	look(ground(-2.6, -2.7, 1.6), ground(0.1, -0.5, 0.5), 44.0)
	await wait(0.4)
	_job("the snail", snail, 0)
	await snap("water")


func _feet() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.95], 500.0, 0.45)
	await wait(0.2)
	look(ground(-2.9, -2.4, 1.6), ground(0.3, -1.2, 0.6), 50.0)
	me().teleport(ground(0.9, -2.5, 0.02))
	me().yaw = yaw + PI
	me().visible = true
	_job("the snail", snail, me().id)
	await snap("feet")


## The chest is full of other things: the basket that got there rocks and waits.
func _full() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.95])
	chest.data["items"] = {"stone": Items.STACK * Base.CHEST_SLOTS}
	crab.data["out"] = {"tomato": 6}
	for p: Base.Piece in [chest, crab]:
		world.base._tell(p)
	look(ground(3.4, 3.6, 1.7), ground(1.7, 0.6, 0.9), 44.0)
	await wait(9.0)
	await snap("full")


# Through the player's own eyes

func _mine(on: bool) -> void:
	Controls.clean = not on
	main.hud._root.visible = on
	me().set_physics_process(on)
	me().hands.set_physics_process(on)
	if on:
		me().camera.make_current()
	else:
		cam.make_current()


func _prompt() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.95])
	_mine(true)
	Save.hotbar = ["rod", "axe", "hammer", "seed_tomato", "", "", "", "", ""]
	Save.pack = {"seed_tomato": 4}
	Save.hot = 4
	for row: Array in [["snail", snail, Vector3(0.6, 0.1, -2.6)], ["mole", mole, Vector3(-2.6, 0.1, 1.1)], ["crab", crab, Vector3(1.0, 0.1, 2.9)]]:
		me().teleport(ground(row[2].x, row[2].z, 0.1))
		await wait(0.3)
		face(row[1].pos + Vector3.UP * 0.4)
		await wait(0.4)
		print("NOTE  %s: %s" % [row[0], me().hands.prompt.replace("\n", " / ")])
		await snap("prompt_" + row[0])
	_mine(false)


func _hand() -> void:
	await farm(RIPE, [0.6, 0.8, 0.9, 0.9, 0.7, 0.95])
	_mine(true)
	Save.hotbar = ["rod", "axe", "hammer", "seed_tomato", "", "", "", "", ""]
	Save.pack = {"seed_tomato": 4}
	Save.hot = 3
	me().teleport(ground(-2.6, 1.1, 0.1))
	await wait(0.4)
	face(mole.pos + Vector3.UP * 0.4)
	await wait(0.4)
	print("NOTE  seeds: %s" % me().hands.prompt.replace("\n", " / "))
	await snap("hand")
	_mine(false)


## Everything a basket can come to, one after another, each with a basket of tomatoes just there.
func _mouths() -> void:
	var tidy := world.base.tidy
	for kind: String in ["goods_pot", "goods_barrel", "chest", "chest_sign", "chest_back", "parts_shelf", "cafe_icebox", "cafe_icebox_sign", TidyData.BARREL, "campfire", "kiln", "kiln_sign", "sunfurnace", "sawbench", "solder_bench", "winder", "printer", "cnc", "lathe", "sewing", "flour_mill", "spark_mill", TidyData.MOLE]:
		if part and not kind in part.split(","):
			continue
		world.base.load_state([])
		_id = 1
		Clock.now = Clock.DAY * 4.25
		var post := put(TidyData.POST, -3.2, -0.4)
		var seen := kind
		kind = kind.trim_suffix("_sign").trim_suffix("_back")
		var there: Base.Piece
		if kind in BakeRules.MILLS:                      # on a table, and a bed beside the mole, or the game doesn't allow it
			var table := put("table", 0.2, 0)
			var on := table.pos + Vector3.UP * float(Pieces.LIST.table.size.y)
			check(world.base.why_not(kind, Vector3i.ZERO, 0, on, yaw).is_empty(), "%s can stand on a table (%s)" % [kind, world.base.why_not(kind, Vector3i.ZERO, 0, on, yaw)])
			world.base._add(_id, kind, Vector3i.ZERO, 0, on, yaw, {}, false)
			there = world.base.pieces[_id]
			_id += 1
		else:
			if kind == TidyData.MOLE:
				put("planter", 1.4, -0.1, 0.0, {"plots": range(6).map(func(_i: int) -> Dictionary: return Garden.plant("tomato", 1, 0.5, 0.4)), "moisture": 0.5, "rich": 0})
			there = put(kind, 0, 0, PI if seen.ends_with("_back") else 0.0, {"items": {}} if Base.is_store(kind) else {"out": {}, "wound": 900.0, "seeds": {}} if kind == TidyData.MOLE else {})
		if seen.ends_with("_sign"):
			there.data["wants"] = "tomato"
			world.base._tell(there)
		post.data["line_links"] = PackedInt32Array([there.id])
		world.base._tell(post)
		tidy.invalidate()
		var tall: float = Pieces.LIST[kind].get("size", Vector3.ONE).y + there.pos.y - ground(0, 0).y
		look(ground(1.7, 2.7, tall + 0.9), ground(0, 0, tall * 0.5 + 0.35), 46.0)
		await wait(0.4)
		var shell := Tidy.Shell.new()
		shell.path = PackedInt32Array([post.id, there.id])
		shell.brought = {"seed_tomato" if kind == TidyData.MOLE else "tomato": 4}
		shell.born = Clock.now - 1.0
		shell.ends = Clock.now
		tidy.shells[9999] = shell
		tidy.view.landed(9999)
		tidy.shells.erase(9999)
		await snap("mouth_" + seen)
		await wait(1.5)


## Three chests in a row at a wall: where do their poles go, and what do the lids do.
func _poles() -> void:
	world.base.load_state([])
	_id = 1
	Clock.now = Clock.DAY * 4.25
	var cell := Pieces.cell_of(spot + Vector3.UP * 1.6)
	for x in [-1, 0, 1]:
		for kind: String in ["floor", "wall"]:
			world.base._add(_id, kind, cell + Vector3i(x, 0, 0), 1 if kind == "wall" else 0, Vector3.ZERO, 0.0, {}, false)
			_id += 1
	var mid := Pieces.center(cell)
	var row: Array[Base.Piece] = []
	for i in 5:
		var kind: String = ["chest", "chest", "chest", "sawbench", "kiln"][i]
		var deep: float = Pieces.LIST[kind].size.z * 0.5
		world.base._add(_id, kind, Vector3i.ZERO, 0, Vector3(mid.x + [-1.1, 0.0, 1.1, 3.0, -2.7][i], Pieces.level_y(cell.y), mid.z + 1.38 - deep), PI, {"items": {}, "wants": ["", "tomato", "", "", ""][i]} if kind == "chest" else {}, false)
		row.append(world.base.pieces[_id])
		_id += 1
	world.base._add(_id, TidyData.POST, Vector3i.ZERO, 0, Vector3(mid.x + 4.6, Pieces.level_y(cell.y), mid.z - 0.6), 0.0, {"line_links": PackedInt32Array([row[0].id, row[1].id, row[2].id, row[3].id])}, false)
	var post := _id
	world.base._add(_id + 1, TidyData.POST, Vector3i.ZERO, 0, Vector3(mid.x - 3.2, Pieces.level_y(cell.y), mid.z - 1.4), 0.0, {"line_links": PackedInt32Array([row[4].id])}, false)
	_id += 2
	for i in 5:
		row[i].data["line_links"] = PackedInt32Array([post if i < 4 else post + 1])
		world.base._tell(row[i])
	world.base.tidy.invalidate()
	look(Vector3(mid.x + 0.9, Pieces.level_y(cell.y) + 2.5, mid.z - 2.4), Vector3(mid.x + 0.1, Pieces.level_y(cell.y) + 0.85, mid.z + 1.0), 66.0)
	await wait(0.8)
	for i in 4:
		var shell := Tidy.Shell.new()
		shell.path = PackedInt32Array([post, row[i].id])
		shell.brought = {"tomato": 4}
		shell.born = Clock.now - 1.0
		shell.ends = Clock.now
		world.base.tidy.shells[9000 + i] = shell
		world.base.tidy.view.landed(9000 + i)
		world.base.tidy.shells.erase(9000 + i)
	await snap("poles")
	await wait(1.5)
