extends Bot
## The stage for the trailer. Nobody here is a puppet: friends are real players as everybody else sees
## them, with the game's own movements, boats, guests and light.
##   tools/shots.sh /folder trailer:02,05          the picture for the storyboard of these shots
##   tools/shots.sh /folder trailer:02@1-4/10      frames from second 1 to 4, every tenth
##   tools/shots.sh /folder trailer:02@2.5         the frame at second 2.5
## SIZE=640x360 makes it small, PIXELS=600 sets the game's pixel size.

const Shot := preload("res://tests/trailer/shot.gd")
const FPS := 60.0
const Clip := preload("res://tests/trailer/clip.gd")
## The same four friends all the way through. The otter is you.
const CAST := {
	"otter": [2, "Olive", {"eyes": 13, "body": "ball", "wear": {"hat": ["bucket_hat", 3], "neck": ["scarf", 1]}}],
	"fox": [3, "Hazel", {"mouth": "smile", "wear": {"neck": ["scarf", 16], "top": ["short_sweater", 14]}}],
	"dragon": [4, "Moss", {"eyes": 10, "body": "rounder", "mouth": "open", "wear": {"neck": ["bandana", 1], "hat": ["straw_hat", 10]}}],
	"sheep": [5, "Clover", {"wear": {"top": ["raincoat", 10], "feet": ["rain_boots", 1]}}],
}

var out := ""
var pixels := 600
var checks := false                  # --check: nothing is drawn, every frame is searched for clipping
var cam := Camera3D.new()
var base: Base
var draws := DisplayServer.get_name() != "headless"


func _ready() -> void:
	var plan := ""
	var views := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			plan = arg.trim_prefix("--only=")
		elif arg.begins_with("--pixels="):
			pixels = arg.trim_prefix("--pixels=").to_int()
		elif arg == "--check":
			checks = true
		elif arg.begins_with("--views="):
			views = arg.trim_prefix("--views=")
	_drawing(false)
	for one: String in plan.split(",", false):
		seed(11)
		await _open()
		await _run(one, views)
		await _shut()
	finish()


## With the whole render loop off every frame takes half a second here, with only the world off none does.
func _drawing(on: bool) -> void:
	get_tree().root.disable_3d = not on


func _open() -> void:
	if world == null:
		await start()
		base = world.base
		world.add_child(cam)
		cam.far = 1600.0
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Settings.now.pixels = pixels
	main._fit_pixels()
	for row: Array in [["pause", 0], ["tips", false], ["build_help", false], ["places", false], ["idle_fps", 0], ["fps_cap", 0], ["vsync", 0],
			["shadows", 3 if get_window().size.y > 900 else 2], ["distance", 1.8], ["edges", 0]]:
		Settings.put(row[0], row[1])
	# Not the game's own "Smooth edges": that draws a white line round everything in front of the sea.
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if pixels == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0, "scary": false, "free_ideas": true, "free_building": true}
	var me_: Array = CAST.otter
	Save.player_name = me_[1]
	Save.look_of_me = look_of("otter")
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.finds.set_physics_process(false)      # no bottle that drifts into the picture by chance
	for secret: String in ["little", "great"]:       # not in any picture
		if secret in world:
			world.get(secret).process_mode = Node.PROCESS_MODE_DISABLED
			world.get(secret).set("visible", false)
	# No cards for things done for the first time, and no line for beginners: not in the middle of a fight.
	for extra: String in ["deeds", "first_line"]:
		if extra in main.hud:
			(main.hud.get(extra) as CanvasItem).process_mode = Node.PROCESS_MODE_DISABLED
			(main.hud.get(extra) as CanvasItem).hide()
	# The rock arch far out belongs to the big night as well, so it isn't in the film either.
	var gate := world.get_node_or_null("SeaGate") as Node3D
	if gate != null:
		gate.hide()
	world.neighbours.visits.process_mode = Node.PROCESS_MODE_DISABLED      # no guests while hours fly by
	world.racing.hide()                  # its notice floats beside the pier, right where the cameras look


var moved: Array = []                  # plants a shot took out of the way: [which, number, where]


func _shut() -> void:
	let_go()
	for one: Array in moved:
		(one[0] as MultiMesh).set_instance_transform(one[1], one[2])
	moved.clear()
	# Rings and drops of this shot run out before the next one, or they lie in its sea.
	for i in 140 if draws or checks else 0:
		await get_tree().process_frame
	for thing: Node in get_tree().get_nodes_in_group("trailer"):       # fish, stones and cups a shot brought along
		thing.queue_free()
	for page: Node in find_children("*", "CanvasLayer", false, false):
		page.queue_free()
	Net.leave()
	for extra: Node in world.get_children():
		if extra is Critter:
			extra.queue_free()
	await get_tree().process_frame
	# Every shot starts in a new world.
	for end: String in ["", ".bak"]:
		if FileAccess.file_exists(World.world_path(Save.world_slot) + end):
			DirAccess.remove_absolute(World.world_path(Save.world_slot) + end)


func _run(one: String, views: String) -> void:
	var name_ := one.get_slice("@", 0)
	var shot: Shot = load("res://tests/trailer/shots/s%s.gd" % name_).new()
	shot.s = self
	shot.world = world
	shot.base = base
	Clock.now = Clock.DAY * (shot.day + shot.part)
	outside()
	# By day the lamp at the end of the pier lays a white streak over the sea.
	world.scenery._pier_light.visible = shot.part > 0.62
	await shot.build()
	Clock.now = Clock.DAY * (shot.day + shot.part)
	var from := shot.still
	var to := shot.still
	var every := 1
	if "@" in one:
		var span := one.get_slice("@", 1)
		if "/" in span:
			every = span.get_slice("/", 1).to_int()
			span = span.get_slice("/", 0)
		from = span.get_slice("-", 0).to_float()
		to = span.get_slice("-", 1).to_float() if "-" in span else from
	var first := roundi(from * FPS)
	var last := roundi(to * FPS)
	var scouting: Array = JSON.parse_string(FileAccess.get_file_as_string(views)).get(name_, []) if views else []
	print("NOTE  shot %s, frames %d to %d, ready after %.0f s" % [name_, first, last, Time.get_ticks_msec() / 1000.0])
	# A run-up on the spot, or the first picture has no light and no legs yet.
	if shot.runs_up > 0 and (draws or checks):
		if draws:
			_drawing(true)
			get_viewport().scaling_3d_scale = 0.25
		for i in shot.runs_up:
			shot.play(0.0, 0.0)
			if not shot.eyes:
				var at := shot.look(0.0)
				see(at[0], at[1], at[2], at[3] if at.size() > 3 else 0.0)
			await get_tree().process_frame
	var clip: RefCounted = Clip.new(self, name_, shot.holds) if checks else null
	for frame in last + 1:
		var t := frame / FPS
		shot.play(t, 1.0 / FPS)
		if not shot.eyes:
			var at := shot.look(t)
			see(at[0], at[1], at[2], at[3] if at.size() > 3 else 0.0)
		var keep := frame >= first and (frame - first) % every == 0
		if checks:
			await get_tree().process_frame
			if frame >= first:
				clip.step(frame, get_viewport().get_camera_3d())
			continue
		# Drops, bubbles and foam only fly while something is drawn, so shots with those want a second before.
		var warm := frame >= first - shot.warm
		if warm and not keep:
			get_viewport().scaling_3d_scale = 0.1
			_drawing(true)
		# In a film every picture is one step of the game, or everything on a clock runs too fast.
		if keep and last > first and scouting.is_empty():
			await _keep("%s_%05d" % [name_, frame])
			continue
		var began := Time.get_ticks_msec()
		await get_tree().process_frame
		if warm and not keep:
			print("NOTE  warming up, %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
		if frame == first:
			_who_is_where()
		if keep and scouting.is_empty():
			await _keep(name_)
	if checks:
		clip.tell()
	for v: Array in scouting:
		see(Vector3(v[1], v[2], v[3]), Vector3(v[4], v[5], v[6]), v[7])
		cam.make_current()
		if v.size() > 8:
			Clock.now = Clock.DAY * float(v[8])
			await _pass(0.6)
		await _keep(name_ + "_" + str(v[0]))
	_drawing(false)


## Where everybody is in the picture, in hundredths of it, to set up a camera without drawing anything.
func _who_is_where() -> void:
	var by := get_viewport().get_camera_3d()
	var size := get_viewport().get_visible_rect().size
	var spots := {}
	for p: Player in world.players.values():
		if p != me():
			spots[Net.name_of(p.id)] = [p.global_position, p.global_position + Vector3.UP * 1.55]
	for ship: Ship in world.shipyard.ships.values():
		spots[ship.title] = [ship.global_position - Vector3.UP * 0.5, ship.global_position + Vector3.UP * (4.0 if ship.kind == Ship.WILLOW else 3.0)]
	var space := cam.get_world_3d().direct_space_state
	for title: String in spots:
		var low: Vector3 = spots[title][0]
		var high: Vector3 = spots[title][1]
		if by.is_position_behind(high):
			print("WHERE ", title, " is behind the camera")
			continue
		var a := by.unproject_position(high) / size * 100.0
		var b := by.unproject_position(low) / size * 100.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(by.global_position, high - Vector3.UP * 0.4, World.SOLID))
		if not draws:
			a.x = 50.0 + (a.x - 50.0) * 9.0 / 16.0           # without a screen the picture is square
		print("WHERE %s: across %.0f, top %.0f, feet %.0f, %.1f m away%s" % [title, a.x, a.y, b.y, by.global_position.distance_to(high), "" if hit.is_empty() else ", hidden behind %s" % hit.collider.name])


func _pass(seconds: float) -> void:
	_drawing(false)
	for i in roundi(seconds * FPS):
		await get_tree().process_frame


## Draws this frame at full size and writes it down.
func _keep(title: String) -> void:
	main._fit_pixels()
	_drawing(true)
	var began := Time.get_ticks_msec()
	await get_tree().process_frame
	if draws:
		print("NOTE  drawn in %.1f s, %.0f s since the start" % [(Time.get_ticks_msec() - began) / 1000.0, Time.get_ticks_msec() / 1000.0])
		var path := out.path_join(title + ".png")
		print("PICTURE  %s (%s)" % [path, error_string(get_viewport().get_texture().get_image().save_png(path))])
	_drawing(false)


# ------------------------------------------------------------------ the camera

func see(from: Vector3, to: Vector3, fov: float, roll := 0.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.rotate_object_local(Vector3.BACK, roll)
	if not cam.current and not me().camera.current:
		cam.make_current()
	# Some things are only drawn near you, and you are not in the picture.
	me().global_position = from - Vector3.UP * Player.EYE
	me().under = base.is_wet(from)


## A camera beside the players: nothing over the picture, and you aren't in it.
func outside() -> void:
	Controls.clean = true
	main.hud._root.hide()
	me().visible = false
	me().set_physics_process(false)
	cam.make_current()


## Through your own eyes, with the game's screen.
func own_eyes(at: Vector3, to: Vector3) -> void:
	Controls.clean = false
	main.hud._root.show()
	UiKit.clear(main.hud._feed)
	me().visible = true
	me().set_physics_process(true)
	me().teleport(at)
	me().camera.make_current()
	await get_tree().physics_frame
	face(to)


# ------------------------------------------------------------------ friends

func look_of(who: String) -> Dictionary:
	var look := Wardrobe.of_animal(who)
	look.merge(CAST[who][2], true)
	return Wardrobe.tidy(look)


func friend(who: String, at: Vector3, yaw := 0.0, item := "") -> Player:
	var row: Array = CAST[who]
	var id: int = row[0]
	var look := look_of(who)
	if not Net.roster.has(id):
		Net.roster[id] = {"name": row[1], "color": look.fur, "look": {"character": look, "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
		Net.people[id] = {"token": str(id).sha256_text()}
		Net.roster_changed.emit()
	var p: Player = world.players[id]
	p.net_position = at
	p.global_position = at
	p.yaw = yaw
	p.rotation.y = yaw
	hold(p, item)
	return p


func hold(p: Player, item: String) -> void:
	p.held = item if item in Items.HOTBAR else ("item" if item else "hand")
	p.held_item = item if p.held == "item" else ""


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


## Turned towards a spot.
static func toward(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


## A line in the water, as everybody else sees it.
func fishes(p: Player, at: Vector3, deep := 3.0) -> void:
	hold(p, "rod")
	p.line = Player.Line.OUT
	p.bobber = Vector3(at.x, Ocean.height(at.x, at.z), at.z)
	p.hook = p.bobber - Vector3(0, deep, 0)


func gesture(p: Player, kind: int, other := 0, ago := 0.0) -> void:
	world.together.gestures._show(p.id, kind, other, Vector3.ZERO, Clock.now - ago)


## Aboard a ship: `seats` is who sits where.
func crew(ship: Ship, seats: Dictionary) -> void:
	var list := PackedInt32Array()
	list.resize(ship.crew.size())
	for who: String in seats:
		var p := friend(who, ship.global_position)
		list[seats[who]] = p.id
		world.shipyard.riders[p.id] = ship
	ship.crew = list


## On their feet somewhere aboard: `at` in the ship's own space, `turn` from its bow.
func aboard(ship: Ship, who: String, seat: int, at: Vector3, turn: float, sits := false) -> Player:
	var p := friend(who, ship.to_global(at), ship.rotation.y + turn)
	ship.crew[seat] = p.id
	world.shipyard.riders[p.id] = ship
	p.deck.boat = ship
	p.deck.span = ship.deck_span()
	p.deck.up = true
	p.deck.at = at
	p.deck._seen = at
	p.sitting = sits
	return p


func neighbour(id: int, who: String, at: Vector3, face_: Vector3, job := NeighbourPose.VISIT) -> void:
	var village := world.neighbours
	village._receive(id, {"who": who, "mat": 0, "at": at, "plan": NeighbourPose.still(at, job, 0, face_), "welcome": "", "parcel": "", "leaving": false})
	village.actors[id].show_near(true)


## The pier as it is after a few weeks: lanterns, boats, people who come to sit there.
func bay(step: int) -> void:
	world.bay.folk.reset()
	world.bay.earned = maxi(world.bay.earned, step)
	world.bay._places()
	world.bay.step = step
	world.bay._settle()
	world.bay.publish()
	world.bay._wait = 9999.0
