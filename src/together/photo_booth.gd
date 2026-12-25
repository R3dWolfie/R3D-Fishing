class_name PhotoBooth
extends Node
## Paints the pictures: the people as they stood, in front of a small painted place and the light
## of that hour. Each picture is painted once and kept.

enum { DECK, LAND, INSIDE }
const SIZE := Vector2i(384, 256)
const FAR := 15.0

var _done := {}                    # key -> ImageTexture
var _queue: Array = []             # [key, photo, [[weakref, property, aspect]]]
var _busy := false


## Puts the picture on a flat face in the world, cut to the frame's shape.
func show(face: MeshInstance3D, photo: String, aspect: float) -> void:
	hang(face, "", photo, aspect)


## Or in a property of anything else, now or in a moment.
func hang(on: Object, property: String, photo: String, aspect := 1.5) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var key := photo
	on.set_meta("photo", key)
	if _done.has(key):
		_put(on, property, _done[key], aspect)
		return
	for job: Array in _queue:
		if job[0] == key:
			job[2].append([weakref(on), property, aspect])
			return
	_queue.append([key, PictureBox.unpack(photo), [[weakref(on), property, aspect]]])


static func _put(on: Object, property: String, texture: Texture2D, aspect: float) -> void:
	if not property.is_empty():
		on.set(property, texture)
		return
	var face := on as MeshInstance3D
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = texture
	paint.albedo_color = Color(0.86, 0.86, 0.86)          # paper, not a lamp: sunlight washed it out
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paint.roughness = 0.9
	paint.metallic_specular = 0.1
	var cut := aspect / (float(SIZE.x) / SIZE.y)
	if cut < 1.0:
		paint.uv1_scale.x = cut
		paint.uv1_offset.x = (1.0 - cut) * 0.5
	else:
		paint.uv1_scale.y = 1.0 / cut
		paint.uv1_offset.y = (1.0 - 1.0 / cut) * 0.55
	face.material_override = paint
	face.show()


func _process(_delta: float) -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	var job: Array = _queue.pop_front()
	var view := stage(job[1])
	add_child(view)
	for critter: Critter in view.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Critter):
		_settle(critter)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	_busy = false
	if image == null or image.is_empty():
		return
	image.generate_mipmaps()
	if _done.size() > 60:
		_done.clear()
	_done[job[0]] = ImageTexture.create_from_image(image)
	for wall: Array in job[2]:
		var on: Object = wall[0].get_ref()
		if on != null and on.get_meta("photo", "") == job[0]:
			_put(on, wall[1], _done[job[0]], wall[2])


## Nobody moves while it's taken: a few big steps bring everyone into their pose.
static func _settle(c: Critter) -> void:
	c.set_process(false)
	for i in 3:
		c._blink = 3.0
		c._clock = 4.0
		c._t = 0.0
		c._process(0.6)
	c._t = 0.0
	c._blink = 3.0
	c._process(0.001)


# ------------------------------------------------------------------ the little stage

static func stage(photo: Dictionary) -> SubViewport:
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var part := float(photo.part)
	var night := part > Clock.NIGHT_AT
	var dusk := smoothstep(Clock.NIGHT_AT - 0.14, Clock.NIGHT_AT - 0.02, part) if not night else 0.0
	var dawn := 1.0 - smoothstep(0.03, 0.12, part)
	var warm := maxf(dusk, dawn * 0.7)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9fd4ea")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff4e2").lerp(Color("ffcfa8"), warm).lerp(Color("8ea6e0"), 0.8 if night else 0.0)
	env.ambient_light_energy = 0.62 if not night else 0.42
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 44.0
	cam.near = 0.1
	cam.far = 60.0
	view.add_child(cam)
	_frame(cam, photo.who)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff3dc").lerp(Color("ffb887"), warm).lerp(Color("a9c1ff"), 0.85 if night else 0.0)
	sun.light_energy = 0.85 if not night else 0.40
	sun.rotation = Vector3(-0.75, PI + 0.55, 0)          # over the shoulder of whoever looks at it
	view.add_child(sun)
	if night or int(photo.back) == INSIDE:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffcf94")
		lamp.light_energy = 1.3
		lamp.omni_range = 9.0
		lamp.position = Vector3(1.1, 2.4, 0.8)
		view.add_child(lamp)
	view.add_child(_painted(photo, night, warm))
	for who: Dictionary in photo.who:
		view.add_child(_person(who))
	if photo.has("old"):
		view.add_child(LegendLooks.behind(Legends.ORDER[int(photo.old) - 1]))
		cam.position += Vector3(0, 0.25, -0.9)           # room for it over everybody's head
		cam.rotation.x += 0.09
	if photo.has("for"):
		_garlands(view, cam)
	return view


## A party's picture: two strings across the top of it, and a bench for whoever stands behind.
const BENCH := 0.70

static func _garlands(view: SubViewport, cam: Camera3D) -> void:
	var s := Soft.new()
	PresentLooks.round_box(s, Vector3(0, BENCH - 0.10, 4.45), Vector3(6.4, 0.10, 0.80), 0.04, Color("b57a52"))
	for x: float in [-2.7, -0.9, 0.9, 2.7]:
		s.limb(Vector3(x, 0.02, 4.45), Vector3(x, BENCH - 0.08, 4.45), 0.075, 0.065, Color("8a5a40"), true, 10)
	var bench := MeshInstance3D.new()
	bench.mesh = s.commit()
	bench.material_override = Scenery.material()
	view.add_child(bench)
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = PartyLooks.garland(2.4)
		m.material_override = Scenery.material()
		view.add_child(m)
		m.transform = cam.transform * Transform3D(Basis(Vector3.UP, 0.10 - 0.2 * i).scaled(Vector3.ONE * 0.62), Vector3(-1.52 + i * 1.50, 0.74, -2.0))


## Where the box stood, but a step closer when everybody is far away or to one side.
static func _frame(cam: Camera3D, people: Array) -> void:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var near := INF
	for who: Dictionary in people:
		low = low.min(Vector2(who.x, who.z))
		high = high.max(Vector2(who.x, who.z))
		near = minf(near, who.z)
	var middle := (low + high) * 0.5
	var wide := high.x - low.x + 1.5
	var back := maxf(2.5, wide / (2.0 * tan(deg_to_rad(22.0)) * 1.5) + 0.25)
	cam.position = Vector3(middle.x * 0.75, 1.20, near - back)
	cam.look_at_from_position(cam.position, Vector3(middle.x, 0.92, near + (high.y - near) * 0.5))


static func _person(who: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(who.x, clampf(float(who.y), -0.35, 1.2), who.z)
	root.rotation.y = who.turn
	var c := Critter.new()
	c.look = who.look
	c.sitting = who.sit
	c.steered = true                       # they look where the photo has them look
	c.scale = Vector3.ONE * (0.83 if who.small else 1.0)
	root.add_child(c)
	c.head.rotation.x = clampf(float(who.nod), -0.5, 0.5)
	var pose := Gestures.shape(who.act, 1.0)
	var held: String = who.held
	if held in ["", "rod", "hand"]:
		c.ready.connect(func() -> void: Gestures.apply(c, pose))
		return root
	var fish := held.begins_with("catch:")
	var mesh := Items.mesh_of(held)
	if mesh == null or mesh.get_surface_count() == 0:
		return root
	if fish or Items.LIST.has(held):
		pose[1] = Vector3(0.34, 0.12, 0.3)
	c.ready.connect(func() -> void: Gestures.apply(c, pose))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Scenery.material()
	var box := mesh.get_aabb()
	var fit := (0.72 if fish else 0.36) / maxf(box.get_longest_axis_size(), 0.01)
	var turn := Basis(Vector3.UP, 0.4 if not fish else 0.0).scaled(Vector3.ONE * fit)
	mi.transform = Transform3D(turn, Vector3(0, 0.12, -0.05) - turn * box.get_center())
	c.hand.add_child(mi)
	return root


static func _flat(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, low: Color, high: Color) -> void:
	k.quad_out(a, b, c.lerp(b, 0.0), d, low, Vector3(0, 0, 90))
	if low != high:
		var rows := 7
		for i in rows:
			var t0 := float(i) / rows
			var t1 := float(i + 1) / rows
			var push := Vector3(0, 0, -0.01)
			k.quad_out(a.lerp(d, t0) + push, b.lerp(c, t0) + push, b.lerp(c, t1) + push, a.lerp(d, t1) + push, low.lerp(high, (t0 + t1) * 0.5), Vector3(0, 0, 90))


static func _spot(k: MeshKit, at: Vector3, size: Vector2, c: Color) -> void:
	k.blob(at, Vector3(size.x, size.y, 0.03), c, 7, 20)


## Sky, sea and ground as a painted backdrop, with a little of the season in it.
static func _painted(photo: Dictionary, night: bool, warm: float) -> Node3D:
	var root := Node3D.new()
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(photo.day) * 7 + int(float(photo.part) * 50.0)
	var season := int(photo.season)
	var back := int(photo.back)
	if back == INSIDE:
		_room(k, night, rng)
	else:
		var high := Color("6fbde3").lerp(Color("8f8fd0"), warm)
		var low := Color("d9eff2").lerp(Color("ffc79a"), warm)
		if night:
			high = Color("1b2550")
			low = Color("43528c")
		_flat(k, Vector3(-26, 0.2, FAR), Vector3(26, 0.2, FAR), Vector3(26, 13, FAR), Vector3(-26, 13, FAR), low, high)
		var disc := Vector3(-4.6 + 9.0 * fposmod(float(photo.part) * 1.7, 1.0), 4.3 - warm * 2.2, FAR - 0.3)
		_spot(k, disc, Vector2.ONE * (0.75 if not night else 0.6), Color("fff2c4").lerp(Color("ff9f6b"), warm) if not night else Color("f4f0dc"))
		if night:
			for i in 40:
				_spot(k, Vector3(rng.randf_range(-13, 13), rng.randf_range(1.8, 9.0), FAR - 0.2), Vector2.ONE * rng.randf_range(0.025, 0.06), Color("f7f3dd"))
		else:
			for i in 5:
				var at := Vector3(-10.0 + i * 5.0 + rng.randf_range(-1.2, 1.2), rng.randf_range(3.0, 5.6), FAR - 0.5)
				for j in 4:
					_spot(k, at + Vector3((j - 1.5) * 0.62, rng.randf_range(-0.05, 0.18), 0.02 * j), Vector2(0.62, 0.34 + 0.08 * (j % 2)), Color("fffaf0").lerp(Color("ffd9bd"), warm))
		# Hills on the far shore, in the colours of the season.
		var green: Color = [Color("8fc48a"), Color("77b37c"), Color("d99a5b"), Color("dfe9ec")][season]
		for i in 4:
			_spot(k, Vector3(-9.5 + i * 6.2 + rng.randf_range(-1, 1), 0.25, FAR - 0.7), Vector2(rng.randf_range(1.8, 3.0), rng.randf_range(0.6, 1.25)), green.lerp(Color("2a3560"), 0.6 if night else 0.1))
		var sea := Color("3f9fb8").lerp(Color("b07f9a"), warm * 0.45) if not night else Color("24386b")
		_flat(k, Vector3(-26, -4.0, FAR - 1.0), Vector3(26, -4.0, FAR - 1.0), Vector3(26, 0.42, FAR - 1.0), Vector3(-26, 0.42, FAR - 1.0), sea, sea)
		for i in 26:
			var y := rng.randf_range(-1.3, 0.34)
			_spot(k, Vector3(rng.randf_range(-9, 9), y, FAR - 1.1), Vector2(rng.randf_range(0.22, 0.6), 0.022), sea.lightened(0.32))
		if back == DECK:
			for i in 26:
				var z := 0.35 + i * 0.42
				k.box(Vector3(0, -0.06, z), Vector3(4.6, 0.1, 0.39), Pieces.PALE.darkened(0.05 * (i % 3)).lerp(Color("54609a"), 0.35 if night else 0.0))
			for s: float in [-1.0, 1.0]:
				for i in 4:
					k.rod(Vector3(s * 2.2, -0.1, 2.6 + i * 2.5), Vector3(s * 2.2, 0.62, 2.6 + i * 2.5), 0.09, 0.085, 10, Pieces.WOOD)
					k.blob(Vector3(s * 2.2, 0.64, 2.6 + i * 2.5), Vector3(0.115, 0.06, 0.115), Pieces.DARK, 5, 12)
		else:
			var ground: Color = [Color("a9cf86"), Color("ecd7a0"), Color("d8b77c"), Color("f1f5f4")][season]
			k.blob(Vector3(0, -2.62, 5.0), Vector3(9.5, 2.62, 7.4), ground.lerp(Color("54609a"), 0.4 if night else 0.0), 10, 40)
			for i in 34:
				var at := Vector3(rng.randf_range(-3.6, 3.6), 0.0, rng.randf_range(1.2, 8.0))
				at.y = -2.62 + 2.62 * sqrt(maxf(0.0, 1.0 - (at.x / 9.5) ** 2 - ((at.z - 5.0) / 7.4) ** 2))
				var tone: Color = [Color("f58fb0"), Color("fff4d8"), Color("c86a3c"), Color("ffffff")][season]
				k.blob(at, Vector3(0.05, 0.022, 0.05), tone if i % 2 else ground.darkened(0.12), 4, 8)
	# What's in the air.
	if back != INSIDE and season != Seasons.SUMMER:
		var bit: Color = {Seasons.SPRING: Color("ffc2d4"), Seasons.AUTUMN: Color("e2873f"), Seasons.WINTER: Color("ffffff")}[season]
		for i in 26:
			var at := Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(0.2, 3.0), rng.randf_range(1.0, 7.0))
			k.blob(at, Vector3.ONE * (0.022 if season == Seasons.WINTER else 0.030) * Vector3(1.0, 0.55, 1.0), bit, 4, 7)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = _paint()
	root.add_child(mi)
	return root


static func _room(k: MeshKit, night: bool, rng: RandomNumberGenerator) -> void:
	var wall := Color("eac9a0")
	k.quad_out(Vector3(-12, -0.1, 9.0), Vector3(12, -0.1, 9.0), Vector3(12, 7, 9.0), Vector3(-12, 7, 9.0), wall, Vector3(0, 0, 90))
	for i in 25:
		k.box(Vector3(-9.6 + i * 0.8, 0.52, 8.96), Vector3(0.74, 1.15, 0.05), Color("c98f63").darkened(0.04 * (i % 2)))
	k.rod(Vector3(-12, 1.14, 8.9), Vector3(12, 1.14, 8.9), 0.07, 0.07, 8, Color("a86c4a"))
	for i in 40:
		k.box(Vector3(0, -0.06, 0.3 + i * 0.42), Vector3(16, 0.1, 0.39), Color("b98058").darkened(0.05 * (i % 3)))
	k.blob(Vector3(0, 0.0, 4.6), Vector3(2.7, 0.03, 1.8), Color("cf7c67"), 5, 36)
	k.blob(Vector3(0, 0.012, 4.6), Vector3(2.35, 0.03, 1.5), Color("f3dcae"), 5, 36)
	# A round window with the hour behind it, bunting, and a plant.
	var out := Color("9ad3ea") if not night else Color("2b3a70")
	k.rod(Vector3(2.4, 2.9, 8.95), Vector3(2.4, 2.9, 8.85), 1.05, 1.05, 28, Color("a86c4a"))
	k.rod(Vector3(2.4, 2.9, 8.86), Vector3(2.4, 2.9, 8.80), 0.86, 0.86, 28, out)
	k.box(Vector3(2.4, 2.9, 8.76), Vector3(0.08, 1.72, 0.05), Color("a86c4a"))
	k.box(Vector3(2.4, 2.9, 8.76), Vector3(1.72, 0.08, 0.05), Color("a86c4a"))
	for i in 13:
		var x := -5.4 + i * 0.9
		var y := 4.35 - 0.35 * sin(PI * fposmod(i / 6.0, 1.0))
		k.blob(Vector3(x, y, 8.7), Vector3(0.24, 0.27, 0.05), [Color("e78873"), Color("f3c765"), Color("7dbdb2"), Color("b79ad6")][i % 4], 5, 12)
	k.rod(Vector3(-2.9, 0, 7.4), Vector3(-2.9, 0.55, 7.4), 0.30, 0.38, 14, Color("d07f5e"))
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf() * 0.4
		k.blob(Vector3(-2.9 + cos(a) * 0.36, 1.0 + 0.32 * (i % 3), 7.4 + sin(a) * 0.3), Vector3(0.30, 0.42, 0.16), Color("6fa66b").darkened(0.06 * (i % 3)), 5, 10)


static func _paint() -> Material:
	return Critter.felt()
