class_name SeaRipples
extends Node
## What touches the water makes waves that go somewhere. A square of small dots follows the
## camera over the sea in whole steps, and the graphics card moves the water in it on by one step
## a picture: rings meet, go through each other, and come back from posts, hulls and the beach.
## Only something to look at, on each computer for itself. Not on a server, and off when the
## picture settings are low.

const SIDE := 256
const SPAN := 40.0
const DOT := SPAN / SIDE
const STEP := DOT * 8.0              # the square moves in steps of eight dots
const MOST := 32
const POSTS := 24
const REACH := SPAN * 0.5 + 3.0

static var now: SeaRipples

var ocean: Ocean
var on := false
var _views: Array[SubViewport] = []
var _paints: Array[ShaderMaterial] = []
var _middles := [Vector2.INF, Vector2.INF]         # where the square lay when each of the two was drawn
var _which := 0
var _owed := 0.0                    # time that has gone by since the last step
var _touches := PackedVector4Array()
var _more := PackedVector4Array()
var _last := {}                      # who -> where they were
var _posts := PackedVector4Array()
var _posts_at := Vector2.INF
var _posts_stamp := -1


func _ready() -> void:
	name = "Ripples"
	now = self
	process_priority = 90                # after everything has moved


func _exit_tree() -> void:
	if now == self:
		now = null


## Something touches the sea here. `hard` in metres a second, up is more; `foam` 0 to 1 a second.
static func touch(at: Vector3, wide: float, hard: float, foam := 0.0) -> void:
	if now != null and now.on:
		now._add(Vector2(at.x, at.z), wide, hard, foam)


## A sound of a splash is a splash: everything that falls in or jumps out ends here.
static func heard(what: String, at: Vector3, loud: float) -> void:
	if now == null or not now.on or what not in ["splash", "plop", "skip", "skip_sink"]:
		return
	if not at.is_finite():               # our own splash
		var cam := now.get_viewport().get_camera_3d()
		if cam == null:
			return
		at = Vector3(cam.global_position.x, Ocean.height(cam.global_position.x, cam.global_position.z), cam.global_position.z)
	if absf(at.y - Ocean.height(at.x, at.z)) < 1.6:
		var big := clampf(db_to_linear(loud) * 2.2, 0.25, 1.4) * (0.45 if what != "splash" else 1.0)
		now._add(Vector2(at.x, at.z), 0.30 + 0.25 * big, -34.0 * big, 18.0 * big)


## Whether the square draws what happens here.
static func covers(at: Vector3) -> bool:
	return now != null and now.on and maxf(absf(at.x - now._middle().x), absf(at.z - now._middle().y)) < SPAN * 0.42


func _add(at: Vector2, wide: float, hard: float, foam: float, way := Vector2.ZERO, long := 0.0) -> void:
	if _touches.size() >= MOST or maxf(absf(at.x - _middle().x), absf(at.y - _middle().y)) > REACH:
		return
	_touches.append(Vector4(at.x, at.y, maxf(wide, DOT * 1.3), hard))
	_more.append(Vector4(way.x, way.y, foam, long))


func _middle() -> Vector2:
	return _middles[_which]


func _wanted() -> bool:
	return bool(Settings.now.ripples) and float(Settings.now.distance) > 0.6


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var want := _wanted() and cam != null and absf(cam.global_position.y - Ocean.height(cam.global_position.x, cam.global_position.z)) < 26.0
	if want != on:
		on = want
		_switch()
	if not on:
		return
	delta = _due(delta)
	if delta <= 0.0:
		return
	var middle := Vector2(snappedf(cam.global_position.x, STEP), snappedf(cam.global_position.z, STEP))
	var before: Vector2 = _middles[_which]
	_which = 1 - _which
	_middles[_which] = middle
	var world := ocean.get_parent() as World
	if world != null:
		_gather(world, delta)
		_find_posts(world, middle)
	var paint := _paints[_which]
	var shift := (middle - before) / DOT if before.is_finite() else Vector2(9999, 9999)
	paint.set_shader_parameter("shift", shift.round())
	paint.set_shader_parameter("box", Vector4(middle.x, middle.y, SPAN, DOT))
	paint.set_shader_parameter("delta", clampf(delta, 0.004, 0.034))
	paint.set_shader_parameter("time", fposmod(Ocean.clock, 1000.0))
	paint.set_shader_parameter("rain", ocean.rain)
	paint.set_shader_parameter("touch_count", _touches.size())
	if not _touches.is_empty():
		# Copies: the material keeps the very array it's given, and ours are emptied for the next picture.
		var touches := _touches.duplicate()
		var more := _more.duplicate()
		touches.resize(MOST)
		more.resize(MOST)
		paint.set_shader_parameter("touches", touches)
		paint.set_shader_parameter("touches_more", more)
		_touches.clear()
		_more.clear()
	_views[_which].render_target_update_mode = SubViewport.UPDATE_ONCE
	ocean.mat.set_shader_parameter("ripple_box", Vector4(middle.x, middle.y, SPAN, 1.0 + _which))


## How long the next step is, or 0 for none. A very fast computer draws more often than the rings
## need, and they'd run too fast: then it's only every few pictures.
func _due(delta: float) -> float:
	_owed += delta
	if _owed < 0.005:
		return 0.0
	delta = _owed
	_owed = 0.0
	return delta


## The two squares are only there while they're used.
func _switch() -> void:
	ocean.mat.set_shader_parameter("ripple_box", Vector4.ZERO)
	_last.clear()
	_touches.clear()
	_more.clear()
	if not on:
		for view in _views:
			view.queue_free()
		_views.clear()
		_paints.clear()
		return
	_middles = [Vector2.INF, Vector2.INF]
	var terrain := ocean.get_parent().get_node_or_null("Terrain") as Terrain
	for i in 2:
		var view := SubViewport.new()
		view.size = Vector2i(SIDE, SIDE)
		view.disable_3d = true
		view.use_hdr_2d = true
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		view.gui_disable_input = true
		var sheet := ColorRect.new()
		sheet.size = Vector2(SIDE, SIDE)
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/sea_ripple_step.gdshader")
		if terrain != null:
			paint.set_shader_parameter("ground", terrain.mat.get_shader_parameter("heights"))
		sheet.material = paint
		view.add_child(sheet)
		add_child(view)
		_views.append(view)
		_paints.append(paint)
	for i in 2:
		_paints[i].set_shader_parameter("before", _views[1 - i].get_texture())
	ocean.mat.set_shader_parameter("ripple_a", _views[0].get_texture())
	ocean.mat.set_shader_parameter("ripple_b", _views[1].get_texture())


## Who's in the water near us, and how they move.
func _gather(world: World, delta: float) -> void:
	var seen := {}
	var middle := _middle()
	for p: Player in world.players.values():
		var at := p.global_position
		if p.riding != null or absf(at.x - middle.x) > REACH or absf(at.z - middle.y) > REACH:
			continue
		var feet := Ocean.height(at.x, at.z) - at.y        # how deep the feet are
		if feet < 0.08 or feet > 2.1:
			continue
		var way := _moved(seen, p.get_instance_id(), at, delta)
		var fast := way.length()
		# Wading makes more of it than floating does.
		var hard := clampf(fast, 0.0, 7.0)
		if hard > 0.25:
			_add(Vector2(at.x, at.z), 0.40, 18.0 + 13.0 * hard, 0.55 * hard * minf(hard, 3.0) if hard > 1.0 else 0.0, way, 0.25)
		elif p.swimming:
			_add(Vector2(at.x, at.z), 0.40, 18.0 * sin(Ocean.clock * 2.6 + p.id), 0.0)
	for ship: Ship in world.shipyard.ships.values():
		var at := ship.global_position
		if absf(at.x - middle.x) > REACH + 4.0 or absf(at.z - middle.y) > REACH + 4.0 or ship is Tractor:
			continue
		var size := _hull(ship)
		if absf(at.y - Ocean.height(at.x, at.z)) > size.z:
			continue
		var way := _moved(seen, ship.get_instance_id(), at, delta)
		var fast := way.length()
		if fast > 0.3:
			_add(Vector2(at.x, at.z), size.x, (0.22 + 0.16 * minf(fast, 9.0)) * size.x, clampf((fast - 1.6) * 0.34, 0.0, 1.9), way, size.y)
		else:
			# It bobs, and rings go out from it.
			_add(Vector2(at.x, at.z), size.x * 1.1, 2.6 * sin(Ocean.clock * 1.7 + ship.id) * size.x, 0.0)
	for friend: Node3D in _friends(world):
		var at := friend.global_position
		if absf(at.x - middle.x) > REACH or absf(at.z - middle.y) > REACH or absf(at.y - Ocean.height(at.x, at.z)) > 0.7:
			continue
		var way := _moved(seen, friend.get_instance_id(), at, delta)
		if way.length() > 0.15:
			_add(Vector2(at.x, at.z), 0.24, 2.0 + 2.6 * minf(way.length(), 6.0), 0.0, way, 0.15)
	_last = seen


## Half its width, half its length without the ends, and how deep below or above the surface it still counts.
static func _hull(ship: Ship) -> Vector3:
	if ship is Crumpet:
		return Vector3(3.6, 3.2, 3.0)
	if ship is LittleRide:
		return Vector3(0.55, 0.8, 1.4)
	if ship.has_deck() and not ship.has_room():
		return Vector3(1.7, 2.6, 2.0)
	if ship.has_room():
		return Vector3(2.4, 1.4, 2.6)
	return Vector3(0.80, 0.85, 1.3)


func _friends(world: World) -> Array:
	var out := []
	for p: Player in world.players.values():
		if p.companion != null and is_instance_valid(p.companion):
			out.append(p.companion)
	return out


func _moved(seen: Dictionary, who: int, at: Vector3, delta: float) -> Vector2:
	seen[who] = at
	if not _last.has(who):
		return Vector2.ZERO
	var before: Vector3 = _last[who]
	var way := Vector2(at.x - before.x, at.z - before.z) / maxf(delta, 0.004)
	return way if way.length() < 30.0 else Vector2.ZERO


## The nearest posts that stand in the water: the pier's, and those under decks.
func _find_posts(world: World, middle: Vector2) -> void:
	var stamp := world.base.pieces.size()
	if middle.distance_to(_posts_at) < 4.0 and stamp == _posts_stamp:
		return
	_posts_at = middle
	_posts_stamp = stamp
	var near := []
	var z := Scenery.PIER_START - 1.0
	while z >= Scenery.PIER_END + 0.1:
		for x: float in [-Scenery.PIER_HALF + 0.1, Scenery.PIER_HALF - 0.1]:
			near.append(Vector2(x, z))
		z -= 6.0
	near = near.filter(func(p: Vector2) -> bool: return maxf(absf(p.x - middle.x), absf(p.y - middle.y)) < REACH)
	near.append_array(world.base.deck.posts_near(Vector3(middle.x, 0, middle.y), REACH) if world.base.deck.has_method("posts_near") else [])
	near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	_posts.resize(POSTS)
	var many := mini(near.size(), POSTS)
	for i in many:
		_posts[i] = Vector4(near[i].x, near[i].y, 0.19, 0)
	for paint in _paints:
		paint.set_shader_parameter("posts", _posts)
		paint.set_shader_parameter("post_count", many)
