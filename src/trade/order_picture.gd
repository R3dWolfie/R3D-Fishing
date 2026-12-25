class_name OrderPicture
extends RefCounted
## The thank-you letter, and the drawing in it: what became of the things that were sent. A small scene of
## its own, set up once, drawn by the book's pencil and put away again. The jars in it are the very jars
## that were sent, with their label.

const WALL := Color("f2e2bd")
const FLOOR := Color("d9b283")
const WOOD := GoodsLooks.WOOD
const PALE := GoodsLooks.PALE

## Under the drawing, for each kind of scene.
const WORDS := {"table": "Not bought. Made.", "shelf": "Nine jars long", "wedding": "Pim, Odd and the cake"}


static func thank(trade: Trade, r: Dictionary) -> void:
	var spec := OrderLetters.spec(r.kind)
	var key := OrderMail.letter_key(trade.world, r.id, true)
	if trade.drawing.has(key):
		return
	trade.drawing[key] = true
	var pics: Array = []
	var image := await shoot(trade, r)
	if image != null:
		var bytes := small(image)
		if not bytes.is_empty():
			pics.append(bytes)
	trade.drawing.erase(key)
	if not Net.active or trade.world.me == null:
		return                               # they left while it was being drawn. It comes next time
	OrderMail._keep(trade, key, r, str(spec.get("late", spec.thanks) if r.late else spec.thanks), pics, [spec.get("words", WORDS.get(spec.scene, ""))] if not pics.is_empty() else [])


## Small enough for a letter.
static func small(image: Image) -> PackedByteArray:
	var picture := image.duplicate() as Image
	picture.resize(Post.PICTURE_SIZE.x, Post.PICTURE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGB8)
	for quality: float in [0.85, 0.72, 0.58, 0.42]:
		var bytes := picture.save_jpg_to_buffer(quality)
		if Post.fits(bytes):
			return bytes
	return PackedByteArray()


## Null where nothing can draw.
static func shoot(trade: Trade, r: Dictionary, plain := false) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Sketcher.shot()
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	trade.add_child(view)
	_set_up(view, r)
	for c: Node in view.find_children("*", "Node3D", true, false):
		if c is Critter:
			c.be_still()
			c.hold_head()
			PhotoBooth._settle(c)
	for c: Node in view.find_children("*", "Node3D", true, false):
		if c is Critter and c.has_meta("does"):
			(c.get_meta("does") as Callable).call(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	view.queue_free()
	if picture == null or picture.is_empty():
		return null
	if plain or not Sketcher.able():
		return picture
	var moments := trade.get_tree().get_first_node_in_group("moments") as Moments
	return await moments.pen.draw(picture, float(int(r.id) % 40) + 1.0) if moments != null else picture


# ------------------------------------------------------------------ setting it up

static func _drawn(parent: Node3D, mesh: Mesh, at := Vector3.ZERO, turn := 0.0, size := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Scenery.material()
	m.position = at
	m.rotation.y = turn
	m.scale = Vector3.ONE * size
	parent.add_child(m)
	return m


static func _made(build: Callable) -> ArrayMesh:
	var k := MeshKit.new()
	build.call(k)
	k.soften()
	return k.commit()


static func _person(root: Node3D, look: Dictionary, at: Vector3, to: Vector3, does := Callable()) -> Critter:
	var c := Critter.new()
	c.look = look
	root.add_child(c)
	c.position = at
	c.rotation.y = atan2(-(to - at).x, -(to - at).z)
	if does.is_valid():
		c.set_meta("does", does)
	return c


static func look_of(who: String) -> Dictionary:
	if OrderLetters.FAR.has(who):
		var row: Dictionary = OrderLetters.FAR[who]
		var out := Wardrobe.of_animal(row.animal)
		for key: String in row:
			if key != "animal":
				out[key] = row[key].duplicate(true) if row[key] is Dictionary else row[key]
		return out
	return CafePeople.look(who)


## The things that were sent, one after the other.
static func _things(r: Dictionary) -> Array:
	var out: Array = []
	for item: String in r.got:
		for i in int(r.got[item]):
			out.append(item)
	return out if not out.is_empty() else [Goods.id("jam", "cherry", 3, r.company)]


static func _thing(root: Node3D, item: String, foot: Vector3, high := 0.25, turn := 0.0) -> MeshInstance3D:
	var mesh := Items.mesh_of(item)
	var box := mesh.get_aabb()
	var k := high / maxf(box.size.y, 0.01)
	return _drawn(root, mesh, foot - Vector3(0, box.position.y * k, 0), turn, k)


static func _set_up(view: SubViewport, r: Dictionary) -> void:
	var root := Node3D.new()
	view.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f1e6cc")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.62
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 34.0
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 32, 0)
	sun.shadow_enabled = not Sketcher.light()
	view.add_child(sun)
	var things := _things(r)
	var spec := OrderLetters.spec(r.kind)
	var eye := Vector3(0, 1.85, 4.0)
	var at := Vector3(0, 0.98, 0)
	match str(spec.scene):
		"shelf":
			_shelf(root, things, look_of(spec.who))
		"wedding":
			_wedding(root, things)
			eye = Vector3(0.0, 1.75, 5.4)
			at = Vector3(0, 1.02, 0)
		"boat":
			_boat(root, things, look_of(spec.who))
			env.background_color = Color("dcebf0")
			eye = Vector3(0.5, 1.75, 4.6)
			at = Vector3(0, 0.80, 0)
		"window":
			_window(root, things, look_of(spec.who))
			at = Vector3(0, 1.20, 0)
			eye = Vector3(0.3, 1.45, 4.1)
		"legs":
			_legs(root, things, look_of(spec.who))
			at = Vector3(0, 0.78, 0)
		"cake":
			_cake(root, things)
			eye = Vector3(0.0, 2.35, 5.2)
			at = Vector3(0, 0.92, 0)
		_:
			_table(root, things, look_of(spec.who), look_of(spec.get("guest", "purl" if spec.who != "purl" else "marm")))
	cam.position = eye
	cam.look_at_from_position(eye, at)


## A small fire on a wick.
static func _flame(k: MeshKit, at: Vector3, size := 1.0) -> void:
	k.blob(at + Vector3(0, 0.040, 0) * size, Vector3(0.030, 0.058, 0.030) * size, Color("ffb43a"), 7, 10)
	k.blob(at + Vector3(0, 0.028, 0.012) * size, Vector3(0.017, 0.032, 0.020) * size, Color("fff0a8"), 6, 9)


## Out at sea in a boat like half a nutshell, with everything that was sent. Candles burn, one of them on
## the hat.
static func _boat(root: Node3D, things: Array, who: Dictionary) -> void:
	var candles: bool = Goods.read(things[0]).get("good", "") == "candle"
	_drawn(root, _made(func(k: MeshKit) -> void:
		k.box(Vector3(0, -0.06, 0), Vector3(14, 0.1, 12), Color("8cc7d6"))
		for i in 15:
			var at := Vector3(-3.6 + fposmod(i * 1.37, 7.2), 0.0, 1.9 - 0.36 * i * 0.9)
			k.blob(at, Vector3(0.34, 0.018, 0.045), Color("e9f6f8"), 5, 12)))
	var hull := _drawn(root, _made(func(k: MeshKit) -> void:
		ScoopLooks._turned(k, Vector3.ZERO, [[-0.10, 0.0], [-0.10, 0.42], [0.10, 0.80], [0.36, 0.98], [0.46, 1.0], [0.50, 0.96], [0.46, 0.92], [0.34, 0.88], [0.14, 0.70], [0.10, 0.0]], WOOD, 34,
			func(row: int, _s: int) -> Color: return GoodsLooks.CORAL if row in [3, 4, 5] else (WOOD if row < 3 else PALE))))
	hull.scale = Vector3(1.75, 1.0, 0.92)
	for i in mini(6, things.size()):
		_thing(root, things[i], Vector3(-1.18 + 0.30 * (i % 3) + 0.10 * (i / 3), 0.34 + 0.02 * (i / 3), 0.34 - 0.34 * (i / 3)), 0.33, 0.25 * sin(i * 2.1))
	_person(root, who, Vector3(0.42, 0.16, 0.0), Vector3(0.1, 0, 4.0), func(c: Critter) -> void:
		c.talking = 0.8
		if candles:
			var top := c.head.to_global(Vector3(0.0, 0.40, -0.30))
			_thing(root, things[0], top, 0.30)
			_drawn(root, _made(func(k: MeshKit) -> void: _flame(k, Vector3.ZERO, 1.3)), top + Vector3(0, 0.30, 0))
			ClosePose.arm_to(c, 1, Vector3(0.02, 1.02, 0.52), 1.0)
			_drawn(root, _made(func(k: MeshKit) -> void:
				k.rod(Vector3(0, -0.02, 0), Vector3(0, 0.02, 0), 0.10, 0.10, 14, Color("d99a4e"))
				k.rod(Vector3(0, 0.0, -0.005), Vector3(0, 0.025, -0.005), 0.080, 0.080, 14, Color("f0cd8a"))), Vector3(0.0, 1.10, 0.58)).rotation = Vector3(1.0, 0, 0.3)
		else:
			ClosePose.arm_to(c, 1, Vector3(0.10, 0.98, 0.50), 1.0)
			_thing(root, things[0], Vector3(0.06, 0.92, 0.56), 0.33, 0.1))


## Somebody at their window at night, with a row of candles and a notebook.
static func _window(root: Node3D, things: Array, who: Dictionary) -> void:
	_drawn(root, _made(func(k: MeshKit) -> void:
		var night := Color("7d7ea6")
		k.box(Vector3(-2.4, 1.6, 0.30), Vector3(2.6, 4.4, 0.16), night)
		k.box(Vector3(2.4, 1.6, 0.30), Vector3(2.6, 4.4, 0.16), night)
		k.box(Vector3(0, 0.10, 0.30), Vector3(2.4, 1.40, 0.16), night)
		k.box(Vector3(0, 3.20, 0.30), Vector3(2.4, 1.6, 0.16), night)
		k.box(Vector3(0, 1.4, -1.3), Vector3(5.0, 4.0, 0.1), Color("f7d898"))
		for x: float in [-1.12, 1.12]:
			Homely._soft(k, Vector3(x, 1.60, 0.40), Vector3(0.13, 1.72, 0.12), 0.03, PALE)
		Homely._soft(k, Vector3(0, 2.42, 0.40), Vector3(2.40, 0.13, 0.12), 0.03, PALE)
		RoundLooks._board(k, Vector3(0, 0.80, 0.46), Vector3(2.62, 0.085, 0.42), 0.10, 0.03, PALE)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.98, 2.02, 0.34), Vector3(0.20, 0.42, 0.06), Color("b982bf"), 8, 14)))
	for i in mini(6, things.size()):
		var x: float = [-0.94, -0.68, -0.42, 0.44, 0.70, 0.96][i]
		_thing(root, things[i], Vector3(x, 0.845, 0.50), 0.36, 0.1 * sin(i * 2.0))
		_drawn(root, _made(func(k: MeshKit) -> void: _flame(k, Vector3.ZERO, 1.5)), Vector3(x + 0.014, 1.20, 0.50))
	_person(root, who, Vector3(0.0, 0.36, -0.30), Vector3(-1.0, 0, 3.4), func(c: Critter) -> void:
		c.head.rotation.y += 0.25
		ClosePose.arm_to(c, 1, Vector3(0.16, 0.96, 0.36), 1.0)
		ClosePose.arm_to(c, 0, Vector3(-0.27, 0.93, 0.36), 1.0)
		_drawn(root, _made(func(k: MeshKit) -> void:
			k.box(Vector3(0, 0, 0), Vector3(0.40, 0.022, 0.28), Color("b6533f"))
			k.box(Vector3(0, 0.014, 0), Vector3(0.37, 0.014, 0.26), GoodsLooks.CREAM)
			for i in 5:
				k.box(Vector3(-0.09, 0.022, -0.09 + i * 0.045), Vector3(0.13, 0.003, 0.010), Color("7a6a8a"))
				k.box(Vector3(0.09, 0.022, -0.09 + i * 0.045), Vector3(0.11, 0.003, 0.010), Color("7a6a8a"))), Vector3(-0.05, 0.90, 0.48)).rotation.x = 0.35)


## A table on four piles of jars. One pile is a jar shorter, and somebody stands by it with a jar in one paw.
static func _legs(root: Node3D, things: Array, who: Dictionary) -> void:
	_room(root, Color("e9d9b2"))
	var high := 0.30
	var i := 0
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for y in 3 if x > 0.0 and z > 0.0 else 4:
				_thing(root, things[i % things.size()], Vector3(-0.42 + x * 0.68, 0.005 + y * high * 0.95, 0.10 + z * 0.34), high, 0.15 * sin(i * 1.9))
				i += 1
	_drawn(root, _made(func(k: MeshKit) -> void:
		var lean := Basis(Vector3.BACK, -0.125) * Basis(Vector3.RIGHT, 0.14)
		var top := Vector3(-0.42, 1.135, 0.10)
		RoundLooks._board(k, top, Vector3(1.90, 0.085, 1.10), 0.16, 0.03, PALE, lean)
		k.rod(top + lean * Vector3(0.34, 0.045, 0.22), top + lean * Vector3(0.34, 0.075, 0.22), 0.15, 0.19, 20, Color("e9f1f4"))
		k.rod(top + lean * Vector3(0.70, 0.045, 0.40), top + lean * Vector3(0.70, 0.18, 0.40), 0.060, 0.070, 14, GoodsLooks.CORAL)
		k.blob(top + lean * Vector3(0.52, 0.085, 0.42), Vector3(0.052, 0.050, 0.052), Color("d9483a"), 7, 11))
	)
	_person(root, who, Vector3(1.12, 0, -0.10), Vector3(-0.2, 0, 3.0), func(c: Critter) -> void:
		c.talking = 0.7
		ClosePose.arm_to(c, 0, Vector3(0.86, 0.98, 0.46), 1.0)
		_thing(root, things[0], Vector3(0.84, 0.90, 0.50), high, 0.2)
		c.head.rotation.x = -0.12)


## A very long cake with all of them on it, and who it's for.
static func _cake(root: Node3D, things: Array) -> void:
	_room(root, Color("f0dfd2"))
	for s: float in [-1.0, 1.0]:
		_drawn(root, PartyLooks.garland(2.6), Vector3(s * 1.32, 2.42, -1.2))
	_drawn(root, _made(func(k: MeshKit) -> void:
		RoundLooks._board(k, Vector3(0, 0.66, 0.45), Vector3(3.9, 0.08, 0.98), 0.18, 0.03, WOOD)
		for x: float in [-1.6, 1.6]:
			for z: float in [0.12, 0.80]:
				k.rod(Vector3(x, 0, z), Vector3(x, 0.64, z), 0.055, 0.055, 10, WOOD)
		RoundLooks._board(k, Vector3(0, 0.80, 0.45), Vector3(3.55, 0.20, 0.76), 0.20, 0.06, Color("e7a7a0"))
		RoundLooks._board(k, Vector3(0, 0.915, 0.45), Vector3(3.48, 0.070, 0.70), 0.18, 0.034, Color("fff4e2"))
		for i in 23:
			k.blob(Vector3(-1.66 + i * 0.151, 0.885, 0.815), Vector3(0.062, 0.060 + 0.03 * (i % 3), 0.030), Color("fff4e2"), 6, 10)))
	var fires := MeshKit.new()
	for i in mini(100, things.size()):
		var at := Vector3(-1.60 + 0.1333 * (i % 25), 0.945, 0.70 - 0.165 * (i / 25))
		_thing(root, things[i], at, 0.185, 0.2 * sin(i * 1.3))
		_flame(fires, at + Vector3(0.006, 0.180, 0), 0.72)
	_drawn(root, fires.commit())
	_person(root, look_of("Gran"), Vector3(0.52, 0.40, -0.42), Vector3(0.2, 0, 4.0), func(c: Critter) -> void:
		c.talking = 0.6)
	_person(root, look_of("Nell"), Vector3(-0.85, 0.34, -0.46), Vector3(0.3, 0, 3.0), func(c: Critter) -> void:
		c.wave = Vector2(1.5, 0.3)
		c.talking = 0.6)


## A room with one wall: enough for a drawing.
static func _room(root: Node3D, wall := WALL) -> void:
	_drawn(root, _made(func(k: MeshKit) -> void:
		k.box(Vector3(0, -0.05, 0.6), Vector3(9.0, 0.1, 5.0), FLOOR)
		for i in 9:
			k.box(Vector3(-4.0 + i, 0.002, 0.6), Vector3(0.022, 0.006, 5.0), FLOOR.darkened(0.16))
		k.box(Vector3(0, 1.8, -1.35), Vector3(9.0, 3.7, 0.1), wall)
		k.box(Vector3(0, 0.10, -1.28), Vector3(9.0, 0.2, 0.06), WOOD)))


static func _jam_on_face(c: Critter, paint: Color) -> void:
	var m := _drawn(c.head, _made(func(k: MeshKit) -> void:
		for one: Array in [[0.17, -0.10, 0.052], [0.10, -0.155, 0.040], [0.215, -0.045, 0.026]]:
			k.blob(Vector3(one[0], one[1], -0.33), Vector3(one[2], one[2] * 0.75, 0.02), paint)))
	m.position = Vector3.ZERO


## Whoever ordered it behind the table, very pleased, and a guest who has been at it with a spoon.
static func _table(root: Node3D, things: Array, host: Dictionary, guest: Dictionary) -> void:
	_room(root)
	_drawn(root, Pieces.plain("dinner_table"), Vector3(0, 0, 0.25))
	var n := mini(things.size(), 10)
	for i in n:
		var row := i / 5
		_thing(root, things[i], Vector3(-0.58 + 0.29 * (i % 5), 0.885, 0.62 - 0.34 * row), 0.31, 0.14 * sin(i * 2.0))
	_person(root, host, Vector3(-0.62, 0.20, -0.62), Vector3(0.1, 0, 4.0), func(c: Critter) -> void:
		c.talking = 0.8
		ClosePose.arm_to(c, 1, Vector3(-0.28, 0.99, -0.12), 1.0)
		ClosePose.arm_to(c, 0, Vector3(-0.86, 0.99, -0.10), 1.0))
	var paint := Goods.color_of(str(Goods.read(things[0]).get("raw", "cherry")))
	_person(root, guest, Vector3(0.98, 0.12, -0.30), Vector3(-0.1, 0, 2.6), func(c: Critter) -> void:
		var spoon := Vector3(0.62, 1.02, 0.22)
		ClosePose.arm_to(c, 0, spoon, 1.0)
		_drawn(root, GoodsLooks.spoon(), spoon + Vector3(0.03, -0.26, 0.03), 0.0, 0.46).rotation = Vector3(PI + 0.5, 0, 0.3)
		_jam_on_face(c, paint))


## A shelf that's a jar too long, with a boot at the end.
static func _shelf(root: Node3D, things: Array, host: Dictionary) -> void:
	_room(root, Color("e9d9b2"))
	_drawn(root, _made(func(k: MeshKit) -> void:
		RoundLooks._board(k, Vector3(0.35, 1.02, -1.02), Vector3(2.62, 0.075, 0.42), 0.10, 0.03, PALE, Basis(Vector3.BACK, 0.020))
		for x: float in [-0.62, 1.32]:
			k.rod(Vector3(x, 0.98, -1.05), Vector3(x, 0.66, -1.24), 0.035, 0.030, 9, WOOD)))
	for i in mini(8, things.size()):
		_thing(root, things[i], Vector3(-0.80 + 0.262 * i, 1.052 + 0.0052 * i, -1.0), 0.27, 0.12 * sin(i * 1.7))
	_drawn(root, _made(func(k: MeshKit) -> void:
		var c := Color("7a4e36")
		k.rod(Vector3(0, 0.02, 0), Vector3(0, 0.26, 0), 0.075, 0.085, 14, c)
		k.blob(Vector3(0, 0.055, 0.075), Vector3(0.078, 0.058, 0.135), c, 8, 14)
		k.hoop(Vector3(0, 0.262, 0), 0.082, 0.017, c.lightened(0.2))
		k.box(Vector3(0, 0.010, 0.05), Vector3(0.15, 0.022, 0.27), Color("3d2a26"))), Vector3(1.40, 1.07, -1.0), 0.5)
	_person(root, host, Vector3(-1.32, 0, -0.35), Vector3(-0.6, 0, 3.0), func(c: Critter) -> void:
		c.talking = 0.7
		ClosePose.arm_to(c, 0, Vector3(-0.92, 1.12, -0.78), 1.0)
		c.head.rotation.y -= 0.35)


## Two in their best clothes, the cake that was sat on, and a wall of jars all the same red.
static func _wedding(root: Node3D, things: Array) -> void:
	_room(root, Color("dfeaf0"))
	var n := mini(things.size(), 25)
	for i in n:
		var row := 0
		var left := i
		var wide := 7
		while left >= wide:
			left -= wide
			wide -= 1
			row += 1
		_thing(root, things[i], Vector3((left - (wide - 1) * 0.5) * 0.36, 0.02 + row * 0.34, -0.80), 0.335, 0.1 * sin(i * 2.3))
	for s: float in [-1.0, 1.0]:
		_drawn(root, PartyLooks.garland(2.6), Vector3(s * 1.32, 2.28, -1.2))
	_drawn(root, _made(func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.40, 0), 0.30, 0.34, 20, WOOD)
		k.rod(Vector3(0, 0.40, 0), Vector3(0, 0.46, 0), 0.42, 0.42, 26, PALE)
		k.blob(Vector3(0, 0.50, 0), Vector3(0.36, 0.09, 0.33), Color("fff4e2"), 8, 20)
		k.blob(Vector3(0.05, 0.55, 0.02), Vector3(0.20, 0.035, 0.17), Color("c02442"), 7, 16)
		k.blob(Vector3(-0.26, 0.55, 0.10), Vector3(0.10, 0.08, 0.10), Color("fff4e2"), 7, 12)), Vector3(0, 0, 0.85))
	_person(root, look_of("Pim"), Vector3(-1.12, 0, 0.35), Vector3(-0.1, 0, 4.0), func(c: Critter) -> void:
		c.talking = 0.8
		c.wave = Vector2(1.5, 0.3))
	_person(root, look_of("Odd"), Vector3(1.12, 0, 0.35), Vector3(0.3, 0, 4.0), func(c: Critter) -> void:
		var cream := _drawn(c, _made(func(k: MeshKit) -> void: k.blob(Vector3(0.10, 0.36, 0.36), Vector3(0.17, 0.12, 0.07), Color("fff4e2"), 7, 12)))
		cream.position = Vector3.ZERO
		c.head.rotation.y += 0.3)
