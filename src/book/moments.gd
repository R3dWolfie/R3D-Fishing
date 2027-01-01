class_name Moments
extends Node
## Draws what just happened. When something is done for the first time, or when you press the key
## for a picture, a camera finds itself a good place in front of whoever is there, takes the
## picture without anything written on it, and the Sketcher makes a drawing of it for the book.

signal drawn(deed: String, id: int)

const OURS := 1 << 22            # what only this camera sees: ourselves, from outside
const NAMES := 1 << 19           # names over heads, which it doesn't
const NEAR := 8.0                # friends this close are in the picture
const LENS := 50.0
const TRIES := 4                 # places looked at before it's the thing on paper instead
const CLOSE := 3.2               # a friend this near: two heads in one picture
## Ways to look at us. turns: how far round from straight ahead. ups: how far from above.
## far: how much further off than it takes. face: how much we turn to it.
const WAYS := {
	"front": {"turns": [18.0, -18.0, 36.0, -36.0, 58.0, -58.0, 4.0, 84.0, -84.0, 118.0, -118.0, 150.0], "ups": [0.10, 0.30, 0.02], "far": 1.0, "face": 0.6},
	"side": {"turns": [62.0, -62.0, 50.0, -50.0, 78.0, -78.0, 96.0, -96.0], "ups": [0.05, 0.18], "far": 1.12, "face": 0.46},
	"above": {"turns": [34.0, -34.0, 58.0, -58.0, 12.0, 90.0, -90.0], "ups": [0.56, 0.42], "far": 1.15, "face": 0.8},
	"wide": {"turns": [48.0, -48.0, 78.0, -78.0, 24.0, 112.0, -112.0, 150.0], "ups": [0.26, 0.42, 0.12], "far": 1.25, "face": 0.6},
	"close": {"turns": [6.0, -10.0, 24.0, -24.0, 45.0, -45.0, 70.0, -70.0], "ups": [0.03, 0.14], "far": 1.12, "face": 0.85},
}
const SUITS := {
	"front": ["sell", "idea", "tank", "line"],
	"above": ["bench", "bed", "cook", "farm", "harvest", "helper", "lines", "sparks", "animal"],
	"wide": ["roof", "boat", "hazelnut", "walnut", "coconut", "balloon", "crumpet", "reef", "neighbour", "cafe", "shells"],
}
const ROUND := ["side", "front", "above", "side", "wide", "front"]
## What belongs in the picture besides us. Pieces by kind, the rest by name.
const THINGS := {
	"bench": ["workbench"], "roof": ["roof", "skylight"], "bed": ["bed", "big_bed", "deck_bed"], "cook": ["campfire", "stove", "long_stove", "fireplace"],
	"helper": ["windup_crab"], "lines": ["windup_crab", "chest"], "sparks": ["hand_crank", "spark_jar"], "cafe": ["cafe_sign"], "shells": ["cafe_sign"],
	"animal": ["duck_house", "bee_hive", "bee_house", "otter_den"], "neighbour": ["welcome_mat"], "reef": ["pod"], "farm": ["planter", "flower_bed", "greenhouse", FieldData.ROW], "harvest": ["planter", "greenhouse", FieldData.ROW],
}
const SHOP := ["sell", "idea", "tank", "line"]
const SHIPS := ["boat", "hazelnut", "walnut", "coconut", "balloon"]
const IN_PAW := ["wood", "tool", "harvest", "present", "music", "treasure", "farm"]
const GLAD := ["fish", "big_one", "roof", "lamp", "boat", "cafe", "bench", "lens"]
const WAVES := ["boat", "hazelnut", "walnut", "coconut", "roof", "islander", "crumpet", "neighbour"]
const FISH := ["fish", "ten", "kinds", "hundred", "big_one", "grumpy", "nightblooms", "twains", "gobs", "echo", "all_kinds"]

var hud: Hud
var pen := Sketcher.new()
var _busy := false
var _next: Array = []
var _look_left := 4.0


func _ready() -> void:
	add_child(pen)
	add_to_group("moments")
	pen.warm_up.call_deferred()
	Controls.photo_pressed.connect(func() -> void: _wait_for([{"id": "photo"}, ""]))
	hud.world.deeds.came.connect(func(id: String, who: String) -> void: _wait_for([DeedList.row(id), who]))


func _wait_for(job: Array) -> void:
	if DisplayServer.get_name() == "headless" or not Settings.now.drawings and job[0].id != "photo" or _next.size() > 3:
		return
	_next.append(job)


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0 and hud.world.me != null and Net.active and not hud.world.great.showing():
		_look_left = 4.0
		var id := MovingDrawing.morning()
		if id > 0:
			hud.world.together.told.emit("Somebody taped a drawing into your book")
	if _busy or _next.is_empty() or hud.world.me == null or not Net.active:
		return
	_busy = true
	var job: Array = _next.pop_front()
	await _take(job[0])
	_busy = false


func _take(one: Dictionary) -> void:
	var me := hud.world.me
	var picture: Image
	var words := ""
	var with := friends(me)
	var names := ", ".join(with.map(func(q: Player) -> String: return Net.name_of(q.id)))
	var at: Array = []                              # where it was, unless it's only the thing on paper
	if one.id == "photo":
		picture = await _shoot(me.camera.global_transform, me.camera.fov, false, {})
		words = "With %s" % Net.name_of(with[0].id) if with.size() == 1 else ("%d of us" % (with.size() + 1) if not with.is_empty() else "Day %d" % Clock.day())
	else:
		var it := thing(me, one.id)
		words = DeedList.title(one)
		var from := Transform3D()
		var how := way_for(one.id, me, with, it, Album.rows().size())
		var ways: Array = [how, "front"] if how != "front" else ["front"]
		if Album.has_today(me.global_position, names):
			ways = []                                   # we've been drawn here today: this time it's the thing itself
		for way: String in ways:
			for one_place: Transform3D in places(hud.world, me, with, it, way, absi(hash(one.id)) % 2 == 0, TRIES):
				if from == Transform3D() and await _clear(one_place, WAYS[way].face):
					from = one_place
					how = way
				if not is_instance_valid(me):
					return
			if from != Transform3D():
				break
		if from != Transform3D():
			at = [me.global_position.x, me.global_position.z]
		picture = await _shoot(from, LENS, true, one, WAYS[how].face) if from != Transform3D() else await _still(one)
	if picture == null or not is_instance_valid(me):
		return
	var out := await pen.draw(picture, float(Album.rows().size() % 40) + 1.0)
	var bytes: PackedByteArray = await pen.aside(Album.press.bind(out))
	var id := Album.add(out, words, {"deed": one.id if one.id != "photo" else "", "with": names, "at": at}, bytes)
	if id > 0:
		drawn.emit(one.id, id)


## A picture from the box on three legs becomes a drawing as well.
func from_box(photo: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var view := PhotoBooth.stage(photo)
	view.msaa_3d = Viewport.MSAA_DISABLED            # see _shoot
	add_child(view)
	for c: Node in view.find_children("*", "Node3D", true, false):
		if c is Critter:
			PhotoBooth._settle(c)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	view.queue_free()
	var out := await pen.draw(picture)
	Album.add(out, PictureBox.caption(photo), {}, await pen.aside(Album.press.bind(out)))


## The thing by itself as a little drawing with nothing round it, for the left page of the book.
func doodle(one: Dictionary) -> Texture2D:
	if DisplayServer.get_name() == "headless" or not Sketcher.able():
		return null
	var plain := await _still(one, true)
	if plain == null:
		return null
	var drawn_ := await pen.draw(plain, 2.0)
	var out: Image = await pen.aside(_cut_out.bind(drawn_, plain))
	return ImageTexture.create_from_image(out)


## Paper falls away where the thing isn't, with a soft hand.
static func _cut_out(out: Image, mask: Image) -> Image:
	out.convert(Image.FORMAT_RGBA8)
	var small := Vector2i(180, 180)
	out = out.get_region(Rect2i(150, 0, 600, 600))
	if mask.get_width() != Sketcher.SIZE.x:
		mask.resize(Sketcher.SIZE.x, Sketcher.SIZE.y, Image.INTERPOLATE_BILINEAR)
	mask = mask.get_region(Rect2i(150, 0, 600, 600))
	out.resize(small.x, small.y, Image.INTERPOLATE_LANCZOS)
	mask.resize(45, 45, Image.INTERPOLATE_BILINEAR)
	mask.resize(small.x, small.y, Image.INTERPOLATE_CUBIC)
	for y in small.y:
		for x in small.x:
			var c := out.get_pixel(x, y)
			c.a = smoothstep(0.05, 0.42, mask.get_pixel(x, y).a)
			out.set_pixel(x, y, c)
	out.generate_mipmaps()
	return out


## An islander's face for beside their letters, drawn once.
func face(index: int) -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Sketcher.SIZE
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var person: Dictionary = IsleStories.PEOPLE[index]
	var c := Critter.new()
	var outfit := Wardrobe.of_animal(person.animal)
	outfit.wear = person.wear.duplicate(true)
	outfit.fur = person.fur
	c.look = outfit
	view.add_child(c)
	c.rotation.y = PI + 0.35
	PhotoBooth._settle(c)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(person.color).lerp(Color("efe6d0"), 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.65
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 30.0
	view.add_child(cam)
	cam.global_position = c.head.global_position + Vector3(0, 0.18, 3.1)
	cam.look_at(c.head.global_position + Vector3(0, 0.07, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	view.add_child(sun)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	view.queue_free()
	if picture == null or picture.is_empty():
		return null
	if Sketcher.able():
		picture = await pen.draw(picture, 2.0)
	picture = picture.get_region(Rect2i(150, 0, 600, 600))
	picture.resize(200, 200, Image.INTERPOLATE_LANCZOS)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


# ------------------------------------------------------------------ finding a place

static func friends(me: Player) -> Array:
	var out := me.world.players.values().filter(func(q: Player) -> bool: return q != me and not q.asleep and q.global_position.distance_to(me.global_position) < NEAR)
	out.sort_custom(func(a: Player, b: Player) -> bool: return a.global_position.distance_to(me.global_position) < b.global_position.distance_to(me.global_position))
	return out.slice(0, 4)


## What this one is about: [where, how big], [] when there's nothing near to show.
static func thing(me: Player, id: String) -> Array:
	var world := me.world
	var at := Vector3.INF
	var big := 0.6
	if id in SHOP and world.at_shop(me):
		at = world.scenery.shopkeeper.global_position + Vector3.UP * 0.9
		big = 1.0
	elif id in SHIPS:
		for ship: Ship in world.shipyard.ships.values():
			if ship.global_position.distance_to(me.global_position) < at.distance_to(me.global_position):
				at = ship.global_position + Vector3.UP
		big = 2.6
	elif id == "crumpet":
		at = me.global_position + Vector3.UP * 1.5
		big = 3.0
	elif THINGS.has(id):
		for p: Base.Piece in world.base.pieces.values():
			if p.kind in THINGS[id] and p.at().distance_to(me.global_position) < at.distance_to(me.global_position):
				at = p.at() + Vector3.UP * 0.5
				big = clampf(Pieces.LIST[p.kind].get("size", Vector3(2.4, 2.0, 2.4)).length() * 0.45, 0.5, 2.0)
	return [at, big] if at.is_finite() and at.distance_to(me.global_position) < 11.0 else []


## Which way suits it. A house or a boat from far off, a bench from above, two friends close
## together; what has nothing to show goes round, so the pages don't all look the same.
static func way_for(id: String, me: Player, with: Array, it: Array, before: int) -> String:
	if not it.is_empty():
		for way: String in SUITS:
			if id in SUITS[way]:
				return way
	if not with.is_empty() and (with[0] as Player).global_position.distance_to(me.global_position) < CLOSE:
		return "close"
	return ROUND[before % ROUND.size()]


## Where to stand for it: everybody's face to be seen, nothing in between, not in a wall and not
## under the ground, and the open sea behind us where that can be had. The best first, none when
## there's no such place.
static func places(world: World, me: Player, with: Array, it: Array, how := "front", other_side := false, most := 1) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var unseen: Array[Transform3D] = []            # we can be seen, but not what it's about
	var way: Dictionary = WAYS[how]
	var heads: Array[Vector3] = [me.eye()]
	for q: Player in with.slice(0, 1) if how == "close" else with:
		heads.append(q.eye())
	var middle := Vector3.ZERO
	for h in heads:
		middle += h
	middle /= heads.size()
	var wide := 1.0
	for h in heads:
		wide = maxf(wide, h.distance_to(middle) + 0.7)
	if not it.is_empty():
		var to: Vector3 = it[0]
		# Us in front, the thing beside or behind us.
		middle = middle.lerp(to, clampf(0.32 + 0.06 * float(it[1]), 0.0, 0.5))
		wide = maxf(wide, middle.distance_to(to) * 0.6 + float(it[1]))
	middle.y -= 0.34
	var far := clampf(wide / tan(deg_to_rad(LENS * 0.5)) * 1.02, 2.0, 13.0) * float(way.far)
	var front := Basis(Vector3.UP, me.yaw) * Vector3.FORWARD
	if how == "close" and heads.size() > 1:
		# Square to the two of us, on whichever side we look to, so nobody's head hides the other's.
		var across := (heads[1] - heads[0]) * Vector3(1, 0, 1)
		var square := across.cross(Vector3.UP).normalized()
		if square.length() > 0.5:
			front = square if square.dot(front) >= 0.0 else -square
	var wet := me.eye().y < Ocean.height(me.global_position.x, me.global_position.z) - 0.1
	for near: float in [1.0, 0.78, 1.25, 0.6]:
		for up: float in way.ups:
			var some: Array[Transform3D] = []
			for turn: float in way.turns:
				var from := front.rotated(Vector3.UP, deg_to_rad(-turn if other_side else turn))
				var at := middle + (from + Vector3.UP * up).normalized() * far * near
				if in_front(at, heads[0], it) or not good(world, me, at, heads, wet):
					continue
				if not it.is_empty() and not _shows(me, at, it):
					unseen.append(Transform3D(Basis.IDENTITY, at).looking_at(middle, Vector3.UP))
					continue
				var one := Transform3D(Basis.IDENTITY, at).looking_at(middle, Vector3.UP)
				var beyond := middle - from * 32.0
				if world.terrain.height(beyond.x, beyond.z) < -0.4:
					some.push_front(one)
				else:
					some.append(one)
			for one in some:
				if out.all(func(t: Transform3D) -> bool: return t.origin.distance_to(one.origin) > 0.7):
					out.append(one)
					if out.size() >= most:
						return out
	return out if not out.is_empty() else unseen.slice(0, most)


## Whether the thing it's about can be seen from there, and not only the wall in front of it.
static func _shows(me: Player, at: Vector3, it: Array) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at, it[0], me.collision_mask)
	ray.exclude = [me.get_rid()]
	var hit := me.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or (hit.position as Vector3).distance_to(it[0]) < float(it[1]) + 0.35


## The thing it's about stands between the camera and our face.
static func in_front(at: Vector3, head: Vector3, it: Array) -> bool:
	if it.is_empty():
		return false
	var to: Vector3 = (it[0] as Vector3) + Vector3.UP * 0.3 - at
	var us := head - at
	return to.length() < us.length() and to.angle_to(us) < atan2(float(it[1]) + 0.25, maxf(to.length(), 0.1))


static func good(world: World, me: Player, at: Vector3, heads: Array[Vector3], wet: bool) -> bool:
	if at.y < world.ground_at(at) + 0.3:
		return false
	var sea := Ocean.height(at.x, at.z)
	if wet and at.y > sea - 0.35 and not world.sheltered(at) or not wet and at.y < sea + 0.35 and not world.sheltered(at):
		return false
	var space := me.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = ball
	room.transform = Transform3D(Basis.IDENTITY, at)
	room.collision_mask = me.collision_mask
	if not space.intersect_shape(room, 1).is_empty():
		return false
	var hidden := 0
	for i in heads.size():
		if i > 0:
			var one := heads[0] - at
			var two := heads[i] - at
			if one.angle_to(two) < atan2(0.62, minf(one.length(), two.length())):
				hidden += 1                  # one head behind the other
				continue
		var ray := PhysicsRayQueryParameters3D.create(at, heads[i], me.collision_mask)
		ray.exclude = [me.get_rid()]
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and (hit.position as Vector3).distance_to(heads[i]) > 0.45:
			if i == 0:
				return false
			hidden += 1
	return hidden * 2 <= heads.size() - 1


# ------------------------------------------------------------------ taking it

func _camera(view: SubViewport, at: Transform3D, lens: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = lens
	cam.near = 0.08
	cam.far = hud.world.me.camera.far
	cam.environment = hud.world.me.camera.environment
	cam.attributes = hud.world.me.camera.attributes
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(cam)
	cam.global_transform = at
	return cam


## A tiny look through the lens, with us and without us in the same moment: where the two differ we
## can be seen. A post or a leaf has no body to bump into, so only a picture knows it's in the way.
func _clear(at: Transform3D, face_: float) -> bool:
	var me := hud.world.me
	var views: Array[SubViewport] = []
	Sketcher.note("a look through the lens")
	var ourselves := _ourselves(me, at.origin, {}, face_)
	var cam: Camera3D
	for with_us: bool in [true, false]:
		var view := SubViewport.new()
		view.size = Vector2i(150, 100)
		view.world_3d = me.get_world_3d()
		view.positional_shadow_atlas_size = 0
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(view)
		cam = _camera(view, at, LENS)
		cam.cull_mask = 0xFFFFF & ~NAMES & ~RodModel.HELD_LAYER | (OURS if with_us else 0)
		views.append(view)
	await RenderingServer.frame_post_draw
	Sketcher.note("reading the look")
	var a := views[0].get_texture().get_image()
	var b := views[1].get_texture().get_image()
	var head := cam.unproject_position(ourselves.head.global_position + Vector3.UP * 0.1)
	var wide := absf(cam.unproject_position(ourselves.head.global_position + cam.global_basis.x * 0.30).x - cam.unproject_position(ourselves.head.global_position).x)
	for view in views:
		view.queue_free()
	ourselves.queue_free()
	if a == null or b == null or a.is_empty() or b.is_empty():
		return false
	var seen := 0
	var all := 0
	for x in range(int(head.x - wide), int(head.x + wide) + 1):
		for y in range(int(head.y - wide), int(head.y + wide) + 1):
			if Vector2(x, y).distance_to(head) > wide:
				continue
			all += 1
			if x >= 2 and y >= 2 and x < 148 and y < 98:
				var c := a.get_pixel(x, y)
				var d := b.get_pixel(x, y)
				if absf(c.r - d.r) + absf(c.g - d.g) + absf(c.b - d.b) > 0.07:
					seen += 1
	return all > 6 and seen > all * 0.72


func _shoot(at: Transform3D, lens: float, outside: bool, one: Dictionary, face_ := 0.6) -> Image:
	await get_tree().process_frame               # looking and drawing ourselves again is too much for one
	Sketcher.note("the picture")
	var me := hud.world.me
	if not is_instance_valid(me):
		return null
	var view := SubViewport.new()
	view.size = Sketcher.shot()
	# No smoothing of edges, on no setting: for that the graphics card builds every shader in sight
	# once more, and that's a second of standing still. The pencil smooths them anyway.
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.positional_shadow_atlas_size = 0 if Sketcher.light() else 1024
	view.world_3d = me.get_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var cam := _camera(view, at, lens)
	cam.cull_mask = 0xFFFFF & ~NAMES
	for q: Player in hud.world.players.values():
		if q._name_tag != null:
			q._name_tag.layers = NAMES
	var ourselves: Critter
	if outside:
		cam.cull_mask = cam.cull_mask & ~RodModel.HELD_LAYER | OURS
		ourselves = _ourselves(me, at.origin, one, face_)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	Sketcher.note("reading the picture")
	var out := view.get_texture().get_image()
	view.queue_free()
	if is_instance_valid(ourselves):
		ourselves.queue_free()
	return out if out != null and not out.is_empty() else null


## Us, from outside, for this one picture: where we are, turned a little towards it.
func _ourselves(me: Player, camera_at: Vector3, one: Dictionary, face_ := 0.6) -> Critter:
	var deed: String = one.get("id", "")
	var c := me._myself(Critter.Seen.WHOLE)
	var as_: Critter = me._shadow
	var to := camera_at - as_.global_position
	var turn := lerp_angle(as_.global_rotation.y, atan2(-to.x, -to.z), face_ if not as_.sitting else 0.0)
	c.global_transform = Transform3D(Basis(Vector3.UP, turn), as_.global_position)
	for what: String in ["sitting", "riding", "floating", "swimming", "recline"]:
		c.set(what, as_.get(what))
	c.recline = 0.0
	c.lean_on(me._seat_kind())
	var seen_from := c.global_transform.affine_inverse() * camera_at
	var aside := atan2(-seen_from.x, -seen_from.z)          # how far round from our front the camera is
	if deed in FISH and not Save.bag.is_empty():
		c.holding = 1.0
		var last: Dictionary = Save.bag.back()
		var fish := MeshInstance3D.new()
		fish.mesh = FishMesh.get_mesh(int(last.species))
		fish.material_override = Scenery.material()
		var long := maxf(fish.mesh.get_aabb().get_longest_axis_size(), 0.1)
		c.add_child(fish)
		fish.scale = Vector3.ONE * clampf(float(FishDB.get_species(int(last.species)).length) * FishDB.scale_of(int(last.species), float(last.weight)), 0.45 / long, 1.3 / long)
		fish.position = Vector3(0, 0.62, -0.52).rotated(Vector3.UP, aside * 0.45)
		fish.rotation.y = PI * 0.5 + 0.2 + aside           # its flat side to the camera, or it's only a line
	elif deed in IN_PAW:
		var mesh := Items.mesh_of(one.pic)
		if mesh != null:
			var held := MeshInstance3D.new()
			held.mesh = mesh
			held.material_override = Scenery.material()
			c.add_child(held)
			held.basis = (Basis(Vector3.UP, PI + aside) * Basis.from_euler(Vector3(0.45, 0.6, 0.0))).scaled(Vector3.ONE * 0.66 / maxf(mesh.get_aabb().get_longest_axis_size(), 0.01))
			held.position = Vector3(0, 0.66, -0.52).rotated(Vector3.UP, aside * 0.45) - held.basis * mesh.get_aabb().get_center()
			c.holding = 1.0
	# Not the same face every time: a laugh for something big, a tilt of the head, a wave from far off.
	var n := Album.rows().size()
	c.talking = 0.85 if deed in GLAD or n % 3 == 1 else 0.0
	if deed in WAVES and c.holding <= 0.0 and not c.sitting:
		c.wave = Vector2(1.55, 0.35)
	PhotoBooth._settle(c)
	c.head.rotation += Vector3(clampf((camera_at.y - c.head.global_position.y) / maxf(Vector2(to.x, to.z).length(), 0.5), -0.1, 0.6) * 0.5, [0.14, -0.10, 0.0, -0.18][n % 4], [0.10, -0.12, 0.04, 0.0, -0.07][n % 5])
	for mi: Node in c.find_children("*", "VisualInstance3D", true, false):
		(mi as VisualInstance3D).layers = OURS
	return c


## No good place for a camera: the thing itself on a sheet of paper.
func _still(one: Dictionary, clear := false) -> Image:
	var icons := hud.icons
	var pic: String = one.pic
	if pic == "$":
		pic = "piece:cafe_board"
	elif pic.begins_with("@"):
		pic = "fish:%d" % maxi(0, FishDB.ids().find(pic.trim_prefix("@")))
	var view := icons._draw(pic)
	view.size = Sketcher.shot()
	view.transparent_bg = clear
	view.msaa_3d = Viewport.MSAA_DISABLED
	for cam: Node in view.find_children("*", "Camera3D", true, false):
		(cam as Camera3D).size *= 1.12
		(cam as Camera3D).environment.background_color = Color(Color("efe6d0"), 0.0 if clear else 1.0)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out := view.get_texture().get_image()
	view.queue_free()
	return out
