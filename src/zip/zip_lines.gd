class_name ZipLines
extends Node3D
## Zip lines. Two posts, one of them higher, and the rope ties itself between them. E hangs on, W is
## the push, E or Space lets go. A friend can hang on beside you and then you go together.
##
## Which post is tied to which is written in the upper one. The host says who hangs where and when
## they went, and from then on every computer works out from the world's clock where they are.

const KIND := ZipLooks.KIND
const PIECES := {
	"zip_post": {"name": "Zip line", "tab": "Garden", "slot": "free", "cost": {"wood": 5, "rope": 2}, "size": Vector3(1.04, 3.45, 1.04), "dry": true,
		"about": "Set one post up high and another one lower down. The rope ties itself, and down you go"},
}
const IDEAS := {
	"zip": {"name": "Zip lines", "price": 75, "branch": "Workshop", "card": Vector2i(2, 2), "pieces": ["zip_post"],
		"about": "Hang on and whoosh down, alone or with a friend", "tip": "Set a zip line post up on the hill, walk down and set the other one. The rope comes along"},
}
const ABOARD := "The rope would pull the boat over"
const REACH := 3.4
const GAP := 1.4                     # seconds until the next one may go
const MOST_IN := 3                   # ropes that end at one post
const ALOFT := 0.30                  # how high over a neighbour's shortcut pays: seconds a metre

var outings: Outings
var world: World
var riders := {}                     # peer -> {post, began, beside}. began 0: hanging there and waiting
var _courses := {}                   # upper post -> [key, ZipCourse]
var _why := {}                       # upper post -> [layout, what's in the way]
var _ropes := {}                     # upper post -> {node, key, pad}
var _handles := {}                   # what's drawn for a ride: key -> {root, wheel, two}
var _went := {}                      # host: post -> when the last one went
var _asked := {}
var _from := 0                       # building: the post the rope in our paws is tied to
var _wait_for := []                  # [where a post will stand, until]
var _ghost := MeshInstance3D.new()
var _ghost_left := 0.0
var _ghost_why := ""
var _own: Array = []                 # our two rings
var _streaks := MultiMeshInstance3D.new()
var _hum: AudioStreamPlayer
var _bent: Array = []
var _shown_pace := 0.0
var _was := Vector3.INF               # where we put ourselves last


func _init() -> void:
	name = "Zips"


func _ready() -> void:
	world = outings.world
	Net.roster_changed.connect(func() -> void:
		for peer: int in riders.keys():
			if not Net.roster.has(peer):
				riders.erase(peer))
	Net.left.connect(func(peer: int, _who: String) -> void: _asked.erase(peer))
	if DisplayServer.get_name() == "headless":
		add_child(_ghost)                # empty, so they go when we go
		add_child(_streaks)
		return
	_ghost.top_level = true
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.material_override = paint
	_ghost.hide()
	add_child(_ghost)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	many.mesh = quad
	many.instance_count = 16
	_streaks.multimesh = many
	var air := StandardMaterial3D.new()
	air.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	air.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	air.albedo_color = Color(1, 1, 1, 0.20)
	air.cull_mode = BaseMaterial3D.CULL_DISABLED
	_streaks.material_override = air
	_streaks.top_level = true
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 900, 8000))
	_streaks.hide()
	add_child(_streaks)


func reset() -> void:
	riders.clear()
	_courses.clear()
	_why.clear()
	_went.clear()
	_asked.clear()
	_from = 0
	_wait_for = []
	for row: Dictionary in _ropes.values() + _handles.values():
		for n: Variant in row.values():
			if n is Node and is_instance_valid(n):
				n.queue_free()
	_ropes.clear()
	_handles.clear()
	_bent.clear()


func send_to(peer: int) -> void:
	for who: int in riders:
		_hangs.rpc_id(peer, who, riders[who].post, riders[who].began, riders[who].beside)


# ------------------------------------------------------------------ the ropes

func posts() -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(KIND, [])


## The post this one's rope goes down to, or null.
func lower(p: Base.Piece) -> Base.Piece:
	if p == null or p.kind != KIND:
		return null
	var other: Variant = p.data.get("zip_to", 0)
	var q: Base.Piece = world.base.pieces.get(other) if other is int else null
	return q if q != null and q.kind == KIND and q != p else null


## The post whose rope ends here, or null.
func upper(p: Base.Piece) -> Base.Piece:
	for q: Base.Piece in posts():
		if q != p and lower(q) == p:
			return q
	return null


func course(p: Base.Piece) -> ZipCourse:
	var q := lower(p)
	if q == null:
		_courses.erase(p.id)
		return null
	var key := [p.pos, q.pos]
	var kept: Array = _courses.get(p.id, [])
	if kept.is_empty() or kept[0] != key:
		kept = [key, ZipCourse.between(p.pos, q.pos)]
		_courses[p.id] = kept
		_why.erase(p.id)
	return kept[1]


## What has come in the way since the rope was tied. Looked at again when something was built.
func in_the_way(p: Base.Piece) -> String:
	var c := course(p)
	if c == null:
		return ""
	var kept: Array = _why.get(p.id, [])
	var layout := world.neighbours._layout
	if kept.is_empty() or kept[0] != layout or Clock.now > float(kept[2]) + 20.0 or Clock.now < float(kept[2]):
		kept = [layout, c.blocked(world, [p.id, lower(p).id]), Clock.now]
		_why[p.id] = kept
	return kept[1]


static func _is_in_the_way(what: String) -> String:
	return "%s is in the way" % what


## Why these two can't be tied, or "".
func why_not(a: Vector3, b: Vector3, but: Array) -> String:
	var c := ZipCourse.between(a, b)
	var why := c.why_shape()
	if why:
		return why
	var what := c.blocked(world, but)
	return _is_in_the_way(what) if what else ""


static func _words(c: ZipCourse) -> String:
	return "%d m long, %d m down" % [roundi(c.long), roundi(c.from.y - c.to.y)]


# ------------------------------------------------------------------ setting the posts

## From Hands, with the hammer on zip lines. True when it was ours, else the builder does its own.
func build(h: Hands, aimed: Base.Piece) -> bool:
	var me := h.player
	var b := h.builder
	if _from != 0 and not world.base.pieces.has(_from):
		_from = 0
	var first: Base.Piece = world.base.pieces.get(_from)
	h.keys = "LMB  Set a post    RMB  Pieces    X  %s" % ("Let the rope go" if first != null else "Take away")
	if first != null and Controls.tapped("take_down"):
		_from = 0
		return true
	var on: Base.Piece = aimed if aimed != null and aimed.kind == KIND else null
	if on != null and not Controls.tapped("take_down") and not Controls.tapped("pick_piece"):
		b._ghost.visible = false
		if first == null or on == first:
			h.prompt = "LMB  Start a rope here"
			if Controls.tapped("reel"):
				_from = on.id if on != first else 0
				Sfx.play("click", -6.0)
			return true
		_look(first.pos, on.pos, [first.id, on.id])
		h.prompt = _ghost_why if _ghost_why else "LMB  Tie it here, %s" % _words(ZipCourse.between(first.pos, on.pos))
		if Controls.tapped("reel"):
			if _ghost_why:
				h._say(_ghost_why)
				Sfx.play("tick", -4.0, 0.6)
			else:
				me.swing()
				_ask_tie.rpc_id(1, first.id, on.id)
				_from = 0
		return true
	if first != null and b._ghost.visible:
		_look(first.pos, b._pos, [first.id])
		if _ghost_why and Controls.tapped("reel"):
			h._say(_ghost_why)
			Sfx.play("tick", -4.0, 0.6)
			h.prompt = _ghost_why
			return true
	b.run(aimed)
	if first != null and b._ghost.visible:
		h.prompt = b.why if b.why else (_ghost_why if _ghost_why else "LMB  Set the other post, %s" % _words(ZipCourse.between(first.pos, b._pos)))
		if _ghost_why:
			b._mat.set_shader_parameter("tone", Color(1.0, 0.4, 0.35))
	if b.why.is_empty():
		if first == null:
			h.prompt = "LMB  Set the first post"
		if Controls.tapped("reel"):
			_wait_for = [b._pos, Clock.now + 4.0, _from]
	return true


## Is it any good? Not on every tick, it looks at the whole way.
func _look(a: Vector3, b: Vector3, but: Array) -> void:
	_ghost_left -= get_physics_process_delta_time()
	if _ghost_left > 0.0 and _ghost.has_meta("to") and (_ghost.get_meta("to") as Vector3).distance_to(b) < 0.02:
		return
	if _ghost_left > 0.0 and _ghost_left < 0.12:
		return
	_ghost_left = 0.22
	_ghost_why = why_not(a, b, but)
	_ghost.set_meta("to", b)
	if DisplayServer.get_name() == "headless":
		return
	var c := ZipCourse.between(a, b)
	if c.long < 160.0:
		_ghost.mesh = ZipLooks.line(c)
		_ghost.global_position = c.from
	(_ghost.material_override as StandardMaterial3D).albedo_color = Color("ffcf6a") if _ghost_why.is_empty() else Color("f07a72")


## A post we set stands now: tie it, or start the rope there.
func _new_post() -> void:
	if _wait_for.is_empty():
		return
	for p: Base.Piece in posts():
		if p.pos.distance_to(_wait_for[0]) < 0.3:
			if int(_wait_for[2]) == 0:
				_from = p.id
				world.together.noted.emit("Now the other post, lower down")
			else:
				_ask_tie.rpc_id(1, _wait_for[2], p.id)
				_from = 0
			_wait_for = []
			return
	if Clock.now > float(_wait_for[1]) or Clock.now < float(_wait_for[1]) - 10.0:
		_wait_for = []


@rpc("any_peer", "reliable", "call_local")
func _ask_tie(a: int, b: int) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server() or not Net.active:
		return
	var p: Base.Piece = world.base.pieces.get(a)
	var q: Base.Piece = world.base.pieces.get(b)
	var who: Player = world.players.get(peer)
	if p == null or q == null or p == q or p.kind != KIND or q.kind != KIND or who == null or who.frozen or who.asleep or _soon(peer, 0.3):
		return
	var near := minf(Together.where(who).distance_to(p.pos), Together.where(who).distance_to(q.pos))
	var why := why_not(p.pos, q.pos, [p.id, q.id]) if near < Builder.REACH + 1.0 else "Stand close to one of the posts"
	var top := p if p.pos.y >= q.pos.y else q
	var low := q if top == p else p
	if why.is_empty() and lower(top) != low and posts().filter(func(x: Base.Piece) -> bool: return lower(x) == low).size() >= MOST_IN:
		why = "No more ropes fit on that post"
	if why.is_empty() and lower(low) == top:
		why = "They're tied already"
	if why:
		_told.rpc_id(peer, why)
		return
	top.data["zip_to"] = low.id
	world.base._tell(top)
	_tied.rpc(top.id, low.id)


@rpc("authority", "reliable", "call_local")
func _told(why: String) -> void:
	if world.me != null:
		world.me.angler.message.emit(why)


@rpc("authority", "reliable", "call_local")
func _tied(a: int, _b: int) -> void:
	var p: Base.Piece = world.base.pieces.get(a)
	if Net.dedicated or p == null:
		return
	Sfx.play_at("build", p.pos + Vector3.UP * 2.5, -6.0, 1.2, 30.0)


func _soon(peer: int, seconds: float) -> bool:
	var last := float(_asked.get(peer, -99.0))
	if Clock.now < last + seconds and Clock.now >= last:
		return true
	_asked[peer] = Clock.now
	return false


# ------------------------------------------------------------------ hanging on

## Before friends: we hang on a rope.
func first(h: Hands, _delta: float) -> bool:
	var p := h.player
	if not riders.has(p.id):
		return _join(h)
	var mine: Dictionary = riders[p.id]
	if float(mine.began) <= 0.0:
		var friend := _friend_of(p.id)
		h.prompt = "W  Off you go%s" % (" with %s" % Net.name_of(friend) if friend != 0 else "")
		h.keys = "E  Let go"
		if Controls.tapped("forward") or Controls.held("forward") and not Input.is_action_just_pressed("interact"):
			_ask_go.rpc_id(1)
	else:
		h.prompt = ""
		h.keys = "E  Let go"
	if Controls.tapped("interact") or Controls.tapped("up") or Controls.tapped("take_down"):
		_ask_off.rpc_id(1)
	return true


func _friend_of(peer: int) -> int:
	for other: int in riders:
		if other != peer and riders[other].post == riders[peer].post and riders[other].began == riders[peer].began:
			return other
	return 0


## Somebody hangs there and waits, and we look at them: beside them there's room.
func _join(h: Hands) -> bool:
	var p := h.player
	if not _free(p):
		return false
	for other: int in riders:
		var row: Dictionary = riders[other]
		var friend: Player = world.players.get(other)
		if float(row.began) > 0.0 or friend == null or _friend_of(other) != 0:
			continue
		var to := friend.global_position + Vector3.UP * 0.9 - p.eye()
		if to.length() < REACH and (p.look_basis() * Vector3.FORWARD).angle_to(to) < 0.55:
			h.prompt = "E  Hang on beside %s" % Net.name_of(other)
			if Controls.tapped("interact"):
				_ask_hang.rpc_id(1, row.post)
			return true
	return false


func _free(p: Player) -> bool:
	return outings.snow._free(p) and not p.sitting and not p.building()


## After friends: looking at a post.
func hands(h: Hands, _delta: float) -> bool:
	var p := h.player
	if not _free(p):
		return false
	var post := h.aimed_piece()
	if post == null or post.kind != KIND:
		return false
	var c := course(post)
	if c == null:
		var up := upper(post)
		h.prompt = "The end of the zip line. It starts at the other post" if up != null else "A post with no rope yet. Set another one lower down with the hammer"
		return true
	var what := in_the_way(post)
	if what:
		h.prompt = _is_in_the_way(what)
		return true
	if _full(post.id):
		h.prompt = "They're about to go"
		return true
	h.prompt = "E  Hang on\nZip line, %s" % _words(c)
	if Controls.tapped("interact"):
		_ask_hang.rpc_id(1, post.id)
	return true


func _full(post: int) -> bool:
	return riders.values().filter(func(r: Dictionary) -> bool: return r.post == post and float(r.began) <= 0.0).size() >= 2


# ------------------------------------------------------------------ the host

@rpc("any_peer", "reliable", "call_local")
func _ask_hang(post: int) -> void:
	var peer := Net.sender()
	if not multiplayer.is_server() or not Net.active or riders.has(peer) or _full(post):
		return
	var p: Base.Piece = world.base.pieces.get(post)
	var who: Player = world.players.get(peer)
	if p == null or p.kind != KIND or who == null or who.frozen or who.asleep or who.swimming or who.sitting or Together.where(who).distance_to(p.pos) > REACH + 1.4:
		return
	if course(p) == null or not in_the_way(p).is_empty():
		return
	if outings.snow.has_snow(peer):
		outings.snow._paws_are.rpc(peer, 0)
	# The second one makes room for two.
	for other: int in riders:
		if riders[other].post == post and float(riders[other].began) <= 0.0:
			_hangs.rpc(other, post, 0.0, -1)
			_hangs.rpc(peer, post, 0.0, 1)
			return
	_hangs.rpc(peer, post, 0.0, 0)


@rpc("any_peer", "reliable", "call_local")
func _ask_go() -> void:
	var peer := Net.sender()
	if not multiplayer.is_server() or not riders.has(peer) or float(riders[peer].began) > 0.0:
		return
	var post: int = riders[peer].post
	if Clock.now < float(_went.get(post, -99.0)) + GAP and Clock.now >= float(_went.get(post, -99.0)):
		return
	_went[post] = Clock.now
	for other: int in riders.keys():
		if riders[other].post == post and float(riders[other].began) <= 0.0:
			_hangs.rpc(other, post, Clock.now, riders[other].beside)


@rpc("any_peer", "reliable", "call_local")
func _ask_off() -> void:
	if multiplayer.is_server() and riders.has(Net.sender()):
		_off(Net.sender())


func _off(peer: int) -> void:
	var row: Dictionary = riders[peer]
	_lets_go.rpc(peer)
	# Whoever still waits there alone hangs in the middle again.
	if float(row.began) <= 0.0:
		for other: int in riders:
			if other != peer and riders[other].post == row.post and float(riders[other].began) <= 0.0:
				_hangs.rpc(other, row.post, 0.0, 0)


func _physics_process(_delta: float) -> void:
	if not Net.active:
		return
	_new_post()
	if world.hosting and Engine.get_physics_frames() % 6 == 0:
		for peer: int in riders.keys():
			var p: Base.Piece = world.base.pieces.get(riders[peer].post)
			var who: Player = world.players.get(peer)
			var c := course(p) if p != null else null
			if c == null or who == null or who.frozen or who.asleep or float(riders[peer].began) > 0.0 and Clock.now - float(riders[peer].began) > c.seconds() + 0.15:
				_off(peer)


# ------------------------------------------------------------------ everybody hears

@rpc("authority", "reliable", "call_local")
func _hangs(peer: int, post: int, began: float, beside: int) -> void:
	var fresh := not riders.has(peer)
	var goes := began > 0.0 and (fresh or float(riders[peer].began) <= 0.0)
	riders[peer] = {"post": post, "began": began, "beside": beside}
	var p: Base.Piece = world.base.pieces.get(post)
	var c := course(p) if p != null else null
	var me := world.me
	if me == null or c == null:
		return
	if me.id == peer:
		if fresh:
			_was = Vector3.INF
			me.rest_paws()
			me.velocity = Vector3.ZERO
			me.yaw = c.turn()
			me.pitch = -0.12
			me._sway.clear()
		if goes:
			Save.tally_up("zipped")
	if not Net.dedicated and Clock.now - began < 1.0 or fresh and not Net.dedicated:
		Sfx.play_at("zip_click", c.rope(ZipCourse.START), -6.0, 1.15 if goes else 0.9, 24.0)


@rpc("authority", "reliable", "call_local")
func _lets_go(peer: int) -> void:
	if not riders.has(peer):
		return
	var pace := _pace(peer)
	var c := _course_of(peer)
	riders.erase(peer)
	var me := world.me
	if me == null or me.id != peer:
		return
	me.take_up_again()
	me.reset_physics_interpolation()
	if c != null:
		# With some of the speed, so it's a real leap when there's water below.
		me.velocity = c.way * pace * 0.80 + Vector3.UP * minf(1.6, pace * 0.18)


func _course_of(peer: int) -> ZipCourse:
	var p: Base.Piece = world.base.pieces.get(riders[peer].post) if riders.has(peer) else null
	return course(p) if p != null else null


func _along(peer: int) -> float:
	var c := _course_of(peer)
	var began := float(riders[peer].began)
	return ZipCourse.START if c == null or began <= 0.0 else c.reached(maxf(0.0, Clock.now - began))


func _pace(peer: int) -> float:
	var c := _course_of(peer)
	return 0.0 if c == null or float(riders[peer].began) <= 0.0 else c.pace(maxf(0.0, Clock.now - float(riders[peer].began)))


# ------------------------------------------------------------------ our own way down

## True while we hang on one.
func riding(p: Player, delta: float) -> bool:
	if not riders.has(p.id):
		return false
	var c := _course_of(p.id)
	if c == null or p.frozen:
		return false
	if _was.is_finite() and p.global_position.distance_to(_was) > 6.0:
		_was = Vector3.INF
		_ask_off.rpc_id(1)                        # somebody put us somewhere else
		riders.erase(p.id)
		return false
	p.swimming = false
	p.climbing = false
	p.sitting = false
	p.velocity = Vector3.ZERO
	p.global_position = c.feet(_along(p.id), riders[p.id].beside)
	_was = p.global_position
	p._facing = c.turn()
	p._breathe(delta)
	p._get_hungry(delta)
	return true


## Air in the face: wider eyes, a lean into it, and a little swing.
func view(p: Player, delta: float) -> void:
	var pace := _pace(p.id) if riders.has(p.id) else 0.0
	_shown_pace = lerpf(_shown_pace, pace, 1.0 - exp(-5.0 * delta))
	if not riders.has(p.id):
		return
	var much: float = Settings.now.shake
	var t := Clock.now - float(riders[p.id].began)
	var fast := clampf(_shown_pace / 11.0, 0.0, 1.0)
	p.camera.fov += 15.0 * fast * much
	p.camera.global_basis = p.camera.global_basis * Basis(Vector3.BACK, (0.045 * sin(t * 1.9) + 0.012 * sin(t * 4.7)) * (0.35 + fast) * much)
	p.camera.global_position += Vector3(0, sin(Clock.now * 33.0) * 0.005 * fast * much, 0)


# ------------------------------------------------------------------ neighbours take it when it's on their way

## Host, from Neighbours._travel: a plan that goes over a rope, or {} when walking is as good.
func shortcut(from: Vector3, to: Vector3, job: String, target: int, face: Vector3) -> Dictionary:
	var village := world.neighbours
	if from.distance_to(to) < 16.0:
		return {}
	for p: Base.Piece in posts():
		var c := course(p)
		if c == null or c.long < 14.0 or p.pos.distance_to(from) > 26.0:
			continue
		var foot := c.to + Vector3.DOWN * ZipCourse.PIN
		if foot.distance_to(to) > from.distance_to(to) - 10.0 or riders.values().any(func(r: Dictionary) -> bool: return r.post == p.id) or not in_the_way(p).is_empty():
			continue
		var off := c.feet(c.long - ZipCourse.STOP)
		var land := village.walk.stand(NeighbourRoom.cell_at(Vector3(off.x, foot.y, off.z)))
		var up := village.walk.stand(NeighbourRoom.cell_at(p.pos - c.way * 1.1))
		if not land.is_finite() or not up.is_finite() or land.distance_to(foot) > 3.5 or up.distance_to(p.pos) > 3.5:
			continue
		var there := village.walk.route(from, up)
		var on := village.walk.route(land, to) if not there.is_empty() else {}
		if on.is_empty():
			continue
		return _plan(c, p.id, there, on, job, target, face)
	return {}


func _plan(c: ZipCourse, post: int, there: Dictionary, on: Dictionary, job: String, target: int, face: Vector3) -> Dictionary:
	var first := NeighbourPose.make(there, job, target, face)
	var points: PackedVector3Array = first.points
	var times: PackedFloat32Array = first.times
	var doors: Dictionary = first.doors
	points.append(c.feet(ZipCourse.START))
	times.append(times[-1] + 0.6)
	var began := times[-1] + 0.7
	points.append(c.feet(ZipCourse.START))
	times.append(began)
	var on_rope := points.size() - 1
	var t := 0.25
	while t < c.seconds():
		points.append(c.feet(c.reached(t)))
		times.append(began + t)
		t += 0.25
	points.append(c.feet(c.long - ZipCourse.STOP))
	times.append(began + c.seconds())
	var off := points.size() - 1
	var second := NeighbourPose.make(on, job, target, face)
	var start: float = times[-1] + 0.45
	for i in second.points.size():
		points.append(second.points[i])
		times.append(start + second.times[i])
	for id: int in second.doors:
		doors[id] = start + float(second.doors[id])
	first.points = points
	first.times = times
	first.doors = doors
	first["zip"] = [post, times[on_rope], times[off]]
	return first


## Is whoever follows this plan on a rope right now?
static func flies(plan: Dictionary) -> bool:
	if not plan.has("zip"):
		return false
	var t := NeighbourPose.elapsed(plan)
	return t > float(plan.zip[1]) - 0.7 and t < float(plan.zip[2])


# ------------------------------------------------------------------ what it looks like

func pose(delta: float) -> void:
	_ropes_up()
	var rides := {}
	for peer: int in riders:
		var c := _course_of(peer)
		if c == null:
			continue
		var row: Dictionary = riders[peer]
		var key := "%d %.3f %d" % [row.post, row.began, peer if float(row.began) <= 0.0 and int(row.beside) == 0 else 0]
		var ride: Dictionary = rides.get_or_add(key, {"c": c, "s": _along(peer), "pace": _pace(peer), "two": int(row.beside) != 0, "bodies": []})
		var p: Player = world.players.get(peer)
		if p != null:
			ride.bodies.append([p, int(row.beside)])
	for id: int in world.neighbours.actors:
		var actor: NeighbourActor = world.neighbours.actors[id]
		if not actor.plan.is_empty() and actor.visible and flies(actor.plan):
			var post: Base.Piece = world.base.pieces.get(actor.plan.zip[0])
			var c := course(post) if post != null else null
			if c != null:
				var t := NeighbourPose.elapsed(actor.plan) - float(actor.plan.zip[1])
				rides["n%d" % id] = {"c": c, "s": c.reached(maxf(0.0, t)), "pace": c.pace(t) if t > 0.0 else 0.0, "two": false, "bodies": [[actor, 0]]}
	for key: String in _handles.keys():
		if not rides.has(key):
			_handles[key].root.queue_free()
			_handles.erase(key)
	var here: Array = []
	for key: String in rides:
		_show(key, rides[key], here, delta)
	_bent = _bent.filter(func(c: Variant) -> bool: return is_instance_valid(c))
	for c: Critter in _bent:
		if c not in here:
			ClosePose.let_be(c)
	_bent = here
	_own_rings()
	_whoosh(delta)
	var me := world.me
	_ghost.visible = me != null and me.building() and me.hands.builder.kind == KIND and _from != 0 and _ghost.mesh != null


func _ropes_up() -> void:
	var there := {}
	for p: Base.Piece in posts():
		var c := course(p)
		if c == null or p.node == null:
			continue
		there[p.id] = true
		var row: Dictionary = _ropes.get(p.id, {})
		if row.get("key") == [c.from, c.to] and is_instance_valid(row.node):
			continue
		for n: Variant in row.values():
			if n is Node and is_instance_valid(n):
				n.queue_free()
		var node := MeshInstance3D.new()
		node.mesh = ZipLooks.line(c)
		node.material_override = Critter.felt()
		node.position = c.from
		Settings.draw_until(node, 260.0)
		add_child(node)
		var pad := MeshInstance3D.new()
		pad.mesh = ZipLooks.pad()
		pad.material_override = Critter.felt()
		pad.position = c.to + Vector3.DOWN * ZipCourse.PIN
		pad.rotation.y = c.turn()
		Settings.draw_until(pad, 90.0)
		add_child(pad)
		_ropes[p.id] = {"key": [c.from, c.to], "node": node, "pad": pad}
	for id: int in _ropes.keys():
		if not there.has(id):
			_ropes[id].node.queue_free()
			_ropes[id].pad.queue_free()
			_ropes.erase(id)


## The handle on the rope and whoever hangs from it. It all swings about the rope.
func _show(key: String, ride: Dictionary, here: Array, delta: float) -> void:
	var c: ZipCourse = ride.c
	var row: Dictionary = _handles.get(key, {})
	if row.is_empty() or row.two != ride.two:
		if not row.is_empty():
			row.root.queue_free()
		var root := Node3D.new()
		var bar := MeshInstance3D.new()
		bar.mesh = ZipLooks.handle(ride.two)
		bar.material_override = Critter.felt()
		root.add_child(bar)
		var wheel := MeshInstance3D.new()
		wheel.mesh = ZipLooks.wheel()
		wheel.material_override = Critter.felt()
		wheel.position = Vector3(0, 0.075, 0)
		root.add_child(wheel)
		add_child(root)
		row = {"root": root, "wheel": wheel, "bar": bar, "two": ride.two, "back": 0.0, "hum": null}
		_handles[key] = row
	var fast := clampf(float(ride.pace) / 11.0, 0.0, 1.0)
	row.back = lerpf(row.back, 0.30 * fast, 1.0 - exp(-3.0 * delta))
	var swing := Basis(Vector3.UP, c.turn()) * Basis(Vector3.RIGHT, float(row.back)) * Basis(Vector3.BACK, 0.075 * sin(Clock.now * 2.3) * (0.4 + fast))
	var at := c.rope(ride.s)
	row.root.global_transform = Transform3D(swing, at)
	row.wheel.rotation.x -= float(ride.pace) * delta / 0.09
	_sing(row, ride)
	for pair: Array in ride.bodies:
		var beside: int = pair[1]
		var foot: Vector3 = at + swing * Vector3(ZipLooks.APART * beside, -ZipCourse.HANG, 0)
		var body: Node3D = pair[0]
		var bodies: Array = [body._critter, body._shadow] if body is Player and body.local else ([body._critter] if body is Player else [body.critter])
		if not (body is Player and body.local):
			body.global_position = foot
			body.rotation.y = c.turn()
		for k: Critter in bodies:
			if k == null:
				continue
			here.append(k)
			# Our own body stays under our own eyes, the rest swings.
			var own: bool = body is Player and body.local and k.seen == Critter.Seen.INSIDE
			_hang(k, Transform3D(Basis(Vector3.UP, c.turn()), c.feet(ride.s, beside)) if own else Transform3D(swing, foot), at, swing, beside, fast)


func _hang(k: Critter, place: Transform3D, at: Vector3, swing: Basis, beside: int, fast: float) -> void:
	var scale_ := k.scale
	k.global_transform = place
	k.be_still()
	k.scale = scale_
	k._body.position.y = 0.0
	k._body.rotation = Vector3(-0.10 - 0.10 * fast, 0, 0) if k.seen != Critter.Seen.INSIDE else Vector3(Critter.LEAN * 0.9, 0, 0)
	# Legs out in front, kicking a little.
	for i in 2:
		k._legs[i].rotation.x = 0.55 + 0.75 * fast + 0.16 * sin(Clock.now * 5.0 + i * 2.2)
	if k.seen == Critter.Seen.INSIDE:
		for i in 2:
			k._legs[i].rotation.x = 0.95 + 0.14 * sin(Clock.now * 5.0 + i * 2.2)
		return
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ring := Vector3((ZipLooks.APART * beside + ZipLooks.RING_OUT * side) if beside == 0 or signf(beside) == side else 0.0, -ZipLooks.RING_DOWN - 0.09, 0)
		if beside != 0 and signf(beside) != side:
			ring.x = 0.035 * beside                    # both hold the ring in the middle, and each other
		ClosePose.arm_to(k, i, at + swing * ring, 1.0)
	k.head.rotation.x = maxf(k.head.rotation.x, 0.10 * fast)


func _sing(row: Dictionary, ride: Dictionary) -> void:
	if row.hum == null:
		row.hum = AudioStreamPlayer3D.new()
		var sound: AudioStreamWAV = Sfx._streams["zip_whirr"]
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = int(sound.get_length() * sound.mix_rate)
		row.hum.stream = sound
		row.hum.bus = "Effects"
		row.hum.max_distance = 60.0
		row.hum.unit_size = 10.0
		row.hum.volume_db = -60.0
		row.root.add_child(row.hum)
		row.hum.play()
	var fast := clampf(float(ride.pace) / 11.0, 0.0, 1.1)
	row.hum.volume_db = lerpf(-40.0, -7.0, sqrt(minf(fast, 1.0))) if ride.pace > 0.3 else -60.0
	row.hum.pitch_scale = 0.55 + 0.75 * fast


## Our own two rings at the top of the picture, with our paws in them.
func _own_rings() -> void:
	var me := world.me
	var on := me != null and riders.has(me.id) and not Controls.clean
	if _own.is_empty() and on:
		for i in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = ZipLooks.own_ring()
			mi.material_override = Critter.felt()
			mi.layers = RodModel.HELD_LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			me._grip.add_child(mi)
			_own.append(mi)
	if not _own.is_empty() and not is_instance_valid(_own[0]):
		_own.clear()
		return
	for i in _own.size():
		_own[i].visible = on
		if on:
			_own[i].transform = Transform3D(Basis(Vector3.BACK, -0.10 * (-1.0 if i == 0 else 1.0)), _ring_at(i) + Vector3(0, 0.055, -0.01))
	# The handle over our head is the one we hold: no second pair of rings beside our ears.
	for key: String in _handles:
		_handles[key].root.visible = true
	if on:
		for key: String in _handles:
			var c := _course_of(me.id)
			if c != null and (_handles[key].root as Node3D).global_position.distance_to(c.rope(_along(me.id))) < 0.05:
				_handles[key].bar.visible = _friend_of(me.id) != 0 or me.camera != get_viewport().get_camera_3d()


func _ring_at(i: int) -> Vector3:
	var s := -1.0 if i == 0 else 1.0
	return Vector3(0.36 * s, 0.075 + 0.012 * sin(Clock.now * 3.1 + i), -0.56)


func paws_at(who: Player, want: Array[Vector3], sure: Array) -> void:
	if not riders.has(who.id):
		return
	for i in 2:
		want[i] = _ring_at(i) + Vector3(0, -0.035, 0.02)
		sure[i] = true


## Thin streaks of air that rush past, only for the one who flies.
func _whoosh(_delta: float) -> void:
	var me := world.me
	var c := _course_of(me.id) if me != null and riders.has(me.id) else null
	var fast := clampf((_shown_pace - 4.5) / 6.0, 0.0, 1.0)
	_streaks.visible = c != null and fast > 0.02 and _streaks.multimesh != null
	if not _streaks.visible:
		return
	(_streaks.material_override as StandardMaterial3D).albedo_color.a = 0.17 * fast
	var eye := me.camera.global_position
	var way := c.along(_along(me.id))
	var up := way.cross(c.side).normalized()
	for i in _streaks.multimesh.instance_count:
		var n := fposmod(i * 0.6180339, 1.0)
		var part := fposmod(Clock.now * (1.5 + 0.7 * n) + n * 7.3, 1.0)
		var a := TAU * fposmod(i * 0.381966 + floorf(Clock.now * (1.5 + 0.7 * n) + n * 7.3) * 0.27, 1.0)
		var out := c.side * cos(a) + up * sin(a)
		var at := eye + out * (1.5 + 1.7 * n) + way * lerpf(9.0, -3.0, part)
		var flat := out.cross(way).normalized()
		_streaks.multimesh.set_instance_transform(i, Transform3D(Basis(flat * 0.014, way * (0.7 + 1.5 * fast), out), at))
