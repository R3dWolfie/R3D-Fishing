class_name Nights
extends Node3D
## Looks after the six night places (NightPlaces): builds one when somebody comes near, notices
## a lamp that shines on it, gives whoever watched the high point its card, and keeps the free
## sand free. What they do comes from the clock, and what a player has seen is kept with the
## player, so the host has nothing to store and nothing to send.

const FIELDS := ["nights"]
const SOUNDS := ["night_snow", "night_choir", "night_tree", "night_burst", "night_school", "night_sky"]
const LOUD := [-9.0, -7.0, -10.0, -12.0, -11.0, -8.0]
const HEARD := 46.0
const LOOK_UP := [0.12, 0.12, 0.34, 0.85, 0.36, 0.72]      # sat on the stone, to where it happens: the last ones are high up
const LOOK := 0.25
const LAMP_FAR := 40.0               # further away a lamp is only a dot to them
const STILL := 3.0                   # they wait this long after the light has gone
const SCARED := 1.1                  # a lamp has to stay on this long. Shorter is a blink
const BLINKS := 6                    # they can remember that many
const TOLD := 34.0                   # from this close you hear that they are shy
const PAUSE := 1.3                   # after this they know you're done, and answer

var world: World
var bodies := Node3D.new()           # what's solid: the stones and the tree
var shy := PackedFloat32Array()      # 0 to 1 for each place
var _spots := PackedVector3Array()   # where each one is in this world, on the sand
var _spare := PackedByteArray()      # 1 when it's at its second spot, 2 when both are taken
var _stamp := Vector2i(-9, -9)
var _scenes := {}                    # place -> NightScene
var _close: Array[int] = []          # the ones in sight. Empty nearly all the time
var _to_make := {}                   # place -> shapes still to be modelled for it
var _look_left := 0.0
var _lit := PackedFloat32Array()     # how long a lamp has been on each, and when it went
var _dark := PackedFloat32Array()
var _seen := {}                      # what we've seen of the round we're in: {place, round, seconds, at, done}
var _told := {}
var _player: AudioStreamPlayer3D
var _playing := -1
var _popped := -1.0
var _calm := 0.0                     # how long we've been still, for quiet()
var _gaze := Vector2.ZERO
var _said_shy := 0                   # until when a note says that they're shy
var _stone := -1                     # the place whose stone we sit on
# The lamp game at the Night School.
var _blinks: Array[Vector2] = []     # when somebody's lamp went on and off
var _lamp_on := {}                   # peer -> since when
var _answer_at := -1.0
var _answer: Array[Vector2] = []
var _taught := false


func _ready() -> void:
	bodies.name = "Solid"
	add_child(bodies)
	for i in NightPlaces.size():
		shy.append(0.0)
		_lit.append(0.0)
		_dark.append(99.0)
		_spots.append(Vector3.ZERO)
		_spare.append(0)
		_put(i, 0)
	set_process(not Net.dedicated)
	Net.ended.connect(func(_why: String) -> void: _quiet())


func reset() -> void:
	_stamp = Vector2i(-9, -9)
	_seen.clear()
	_told.clear()
	_blinks.clear()
	_answer.clear()
	_lamp_on.clear()
	_answer_at = -1.0
	for i in NightPlaces.size():
		shy[i] = 0.0
		_lit[i] = 0.0
		_dark[i] = 99.0
		if world.air.has("night%d" % i):
			world.air.drop("night%d" % i)
	for scene: NightScene in _scenes.values():
		scene.queue_free()
	_scenes.clear()
	_close.clear()
	_quiet()


func _quiet() -> void:
	_playing = -1
	if _player != null:
		_player.stop()


# ------------------------------------------------------------------ where they are

## Where it is in this world, on the sand.
func spot(i: int) -> Vector3:
	_settle()
	return _spots[i]


## False in a world where somebody has built on both of its spots.
func is_there(i: int) -> bool:
	_settle()
	return _spare[i] < 2


## Old worlds may have something standing there. Then it's at its second spot. Asked again only
## after something was built or taken down, and everybody has the same pieces, so the same answer.
func _settle() -> void:
	var base := world.base
	var stamp := Vector2i(base.pieces.size(), base._next_id)
	if stamp == _stamp:
		return
	_stamp = stamp
	var taken := PackedByteArray()
	taken.resize(NightPlaces.size() * 2)
	for p: Base.Piece in base.pieces.values():
		var at := p.at()
		if at.y > 6.0 or not _round_here(at):
			continue
		for i in NightPlaces.size():
			var row: Dictionary = NightPlaces.LIST[i]
			for n in 2:
				var middle: Vector2 = row.spare if n else row.spot
				if absf(at.x - middle.x) < 11.0 and absf(at.z - middle.y) < 11.0 and _covers(p.kind, at, middle, row.ring):
					taken[i * 2 + n] = 1
	for i in NightPlaces.size():
		var which := 0 if taken[i * 2] == 0 else (1 if taken[i * 2 + 1] == 0 else 2)
		if which != _spare[i]:
			_put(i, which)


## In the same 16 m square as one of the twelve spots, or right beside it: a big base has thousands
## of pieces and hardly ever one here.
static func _round_here(at: Vector3) -> bool:
	if _squares.is_empty():
		for place: Dictionary in NightPlaces.LIST:
			for middle: Vector2 in [place.spot, place.spare]:
				for x: float in [-11.0, 0.0, 11.0]:
					for z: float in [-11.0, 0.0, 11.0]:
						_squares[Vector2i(floori((middle.x + x) / 16.0), floori((middle.y + z) / 16.0))] = true
	return _squares.has(Vector2i(floori(at.x / 16.0), floori(at.z / 16.0)))


func _covers(kind: String, at: Vector3, middle: Vector2, ring: float) -> bool:
	var wide := 0.4 if Pieces.LIST[kind].slot == "free" else (4.5 if kind == ReefHome.DOME else 1.5)
	var y := world.terrain.height(middle.x, middle.y)
	return Vector2(at.x, at.z).distance_to(middle) < ring + wide and at.y > y - 4.0 and at.y < y + NightPlaces.TALL


func _put(i: int, which: int) -> void:
	var row: Dictionary = NightPlaces.LIST[i]
	var at: Vector2 = row.spare if which == 1 else row.spot
	_spare[i] = which
	_spots[i] = Vector3(at.x, world.terrain.height(at.x, at.y), at.y)
	if _scenes.has(i):
		_scenes[i].queue_free()
		_scenes.erase(i)
	var old := bodies.get_node_or_null(str(i))
	if old != null:
		bodies.remove_child(old)
		old.queue_free()
	if which < 2:
		_make_solid(i)


## So nobody swims through the stone or the tree.
func _make_solid(i: int) -> void:
	var body := StaticBody3D.new()
	body.name = str(i)
	body.collision_layer = World.ROCK
	body.collision_mask = 0
	body.position = _spots[i]
	var turn := NightScene.seat_turn(world, _spots[i], NightPlaces.LIST[i])
	var stone := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.45, 0.8, 1.1)
	stone.shape = slab
	stone.transform = turn * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0))
	body.add_child(stone)
	if i == NightPlaces.TREE:
		var trunk := CollisionShape3D.new()
		var pole := CylinderShape3D.new()
		pole.radius = 0.30
		pole.height = NightLooks.TREE_HIGH
		trunk.shape = pole
		trunk.position.y = NightLooks.TREE_HIGH * 0.5 + 0.2
		body.add_child(trunk)
	bodies.add_child(body)


## Why nothing can be built there, "" when it can. The pebbles are the border.
func in_the_way(kind: String, cell: Vector3i, pos: Vector3) -> String:
	var info: Dictionary = Pieces.LIST[kind]
	var free: bool = info.slot == "free"
	var at := pos if free else Pieces.center(cell)
	if at.y > 5.0 or kind in RacePieces.FLOATS or not _round_here(at) or free and world.base.is_room(Pieces.cell_of(pos + Vector3.UP * 0.2)):
		return ""
	_settle()
	var half := 1.5
	if free:
		var size: Vector3 = info.get("size", Vector3.ONE)
		half = maxf(size.x, size.z) * 0.5
	elif kind == ReefHome.DOME:
		half = 4.5
	for i in NightPlaces.size():
		if _spare[i] > 1:
			continue
		var off := Vector2(at.x - _spots[i].x, at.z - _spots[i].z).length()
		var up := at.y - _spots[i].y
		if off < float(NightPlaces.LIST[i].ring) + NightPlaces.FREE + half and up > -4.0 and up < NightPlaces.TALL:
			return "Something sleeps here. Build outside the pebbles"
	return ""


## The nearest place within `reach` of somebody, or -1.
func near(at: Vector3, reach: float) -> int:
	_settle()
	var best := -1
	var gap := reach * reach
	for i in NightPlaces.size():
		var off := (_spots[i] + Vector3.UP * 2.0).distance_squared_to(at)
		if off <= gap and _spare[i] < 2:
			gap = off
			best = i
	return best


# ------------------------------------------------------------------ looking at it

## True when it has the prompt.
func hands(h: Hands) -> bool:
	var p := h.player
	var eye := p.eye()
	var i := near(eye, 14.0)
	if i < 0:
		return false
	var look := p.look_basis() * Vector3.FORWARD
	var stone := _spots[i] + seat(i).origin + Vector3.UP * 0.4
	var to := stone - eye
	if to.length() < 3.6 and to.normalized().dot(look) > 0.86:
		h.prompt = "E  Sit down"
		if Controls.tapped("interact"):
			sit(p, i)
		return true
	# Anything inside the pebbles counts as looking at it.
	var flat := Vector2(look.x, look.z).length()
	var middle := _spots[i] + Vector3.UP * 0.7
	to = middle - eye
	var over := Vector2(to.x, to.z).length() < float(NightPlaces.LIST[i].ring) - 0.6 and look.y < -0.35 and flat < 0.95
	if to.length() > 11.0 or not over and to.normalized().dot(look) < 0.80:
		return false
	var words := words_for(i)
	if words.is_empty() or Time.get_ticks_msec() < _said_shy:
		return false                     # not twice, a note says it right now
	h.prompt = words
	return true


## What it says when you look at it.
func words_for(i: int) -> String:
	var known: bool = Save.nights.seen.has(NightPlaces.LIST[i].id)
	if NightPlaces.phase() < 0.0:
		return "%s\nThey wake when it's dark" % NightPlaces.LIST[i].name if known else "Something wakes here at night"
	if shy[i] > 0.4:
		return "They're shy of the light" + ("\nF  Turn yours off" if _our_lamp() else "")
	return ""


static func _seat_of(w: World, at: Vector3, i: int) -> Transform3D:
	return NightScene.seat_turn(w, at, NightPlaces.LIST[i])


func seat(i: int) -> Transform3D:
	return _seat_of(world, _spots[i], i)


## Room for two on the stone. Snug knows the rest: leaning, a blanket, dozing off.
func sit(p: Player, i: int) -> void:
	var free: Array[Vector3] = []
	for at in _places(i):
		if _who_sits(p, at) == null:
			free.append(at)
	if free.is_empty():
		p.angler.message.emit("There's room for two")
		return
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(p.global_position) < b.distance_squared_to(p.global_position))
	_sit_down(p, i, free[0])
	p.pitch = LOOK_UP[i]
	if p.lamp:
		p.lamp = false
		Sfx.play("click", -6.0)
	Sfx.play("step", -14.0, 0.8)


## Left and right on the stone.
func _places(i: int) -> Array[Vector3]:
	var turn := seat(i)
	var out: Array[Vector3] = []
	for side: float in [-0.60, 0.60]:
		out.append(_spots[i] + turn.origin + turn.basis.x * side + Vector3.UP * (0.41 - 0.34))
	return out


func _who_sits(me: Player, at: Vector3) -> Player:
	for q: Player in world.players.values():
		if q != me and q.sitting and Together.where(q).distance_to(at) <= 0.7:
			return q
	return null


func _sit_down(p: Player, i: int, at: Vector3) -> void:
	var way := -seat(i).basis.z
	p.sit_at(at, atan2(-way.x, -way.z), at + Vector3.UP * 0.75 - way * 0.2)
	p.swimming = false                 # or the others see somebody swim on the spot
	_stone = i
	world.together.snug._sit_edge.rpc_id(1, at, p.yaw)


## Two who sat down in the same moment picked the same side: the later one moves over.
func _make_room(me: Player) -> void:
	if _stone < 0:
		return
	if not me.sitting or me.global_position.distance_to(_spots[_stone] + seat(_stone).origin) > 1.2:
		_stone = -1
		return
	var friend := _who_sits(me, me.global_position)
	if friend == null or friend.id > me.id:
		return
	for at in _places(_stone):
		if at.distance_to(me.global_position) > 0.7 and _who_sits(me, at) == null:
			var looked := Vector2(me.yaw, me.pitch)
			_sit_down(me, _stone, at)
			me.yaw = looked.x
			me.pitch = looked.y
			return


## Seen places on the map: a small moon.
func draw_on(chart: MapPage.Chart) -> void:
	for i in NightPlaces.size():
		if not Save.nights.seen.has(NightPlaces.LIST[i].id):
			continue
		var at := Vector2(spot(i).x + 500.0, spot(i).z + 500.0) / 1000.0 * chart.size
		moon(chart, at)
		chart.mark(at, 7.0, NightPlaces.LIST[i].name)


static func moon(on: Control, at: Vector2) -> void:
	on.draw_circle(at, 7.0, UiKit.INK)
	on.draw_circle(at, 5.2, Color("fff0bd"))
	on.draw_circle(at + Vector2(2.6, -1.6), 4.2, Color("4d5f92"))


# ------------------------------------------------------------------ all the time, on this player's computer

func _process(delta: float) -> void:
	_look_left -= delta
	var now := NightPlaces.phase()
	if _look_left <= 0.0:
		_look_left = LOOK
		_look(LOOK, now)
	for i in _close:
		var school := i == NightPlaces.SCHOOL
		if school and now >= 0.0:
			_blinking()
		var want := 1.0 if _dark[i] < STILL or _lit[i] > SCARED else 0.0
		shy[i] = move_toward(shy[i], want, delta * (0.8 if want > shy[i] else 0.35))
		var reply := _reply() if school else 0.0
		var scene: NightScene = _scenes.get(i)
		if scene != null and scene.visible:
			scene.show_at(now, smoothstep(0.0, 1.0, shy[i]), reply, _listens() if school else 0.0)
	if not _close.is_empty() or _playing >= 0:
		_hear(delta, now)
	var me := world.me
	if me == null or now < 0.0 or watching() < 0:
		_calm = 0.0
		return
	var gaze := Vector2(me.yaw, me.pitch)
	_calm = 0.0 if gaze.distance_squared_to(_gaze) > 0.000004 or Input.is_anything_pressed() else _calm + delta
	_gaze = gaze


## Sat on the stone or in a ship, not moving, with a round going on: then no words stand in front
## of it. The first move of the mouse brings them back.
func quiet() -> bool:
	var me := world.me
	return _calm > 4.0 and watching() >= 0 and me != null and (me.sitting or me.boat() != null) and not me.building() and shy[watching()] < 0.4 and me.eye().distance_to(_spots[watching()]) < NightPlaces.WATCH + 4.0


## Four times a second: what's in sight, whose lamp is on, and what we've seen so far.
func _look(delta: float, now: float) -> void:
	var me := world.me
	if me == null or not Net.active:
		return
	_settle()
	_owe(me)
	_make_room(me)
	var eye := me.eye()
	var drawn := DisplayServer.get_name() != "headless"
	var cam := get_viewport().get_camera_3d() if drawn else null
	var from := cam.global_position if cam != null else eye
	var close := -1
	_close.clear()
	for i in NightPlaces.size():
		var away := from.distance_to(_spots[i])
		if _spare[i] > 1:
			away = INF
		var air := "night%d" % i
		if away < NightScene.FAR * 1.1:
			_close.append(i)
			if drawn and not _scenes.has(i) and _made(i, away < 45.0):
				var scene := NightScene.make(world, i, _spots[i])
				_scenes[i] = scene
				add_child(scene)
			if not world.air.has(air):
				var turn := seat(i)
				var foot := _spots[i] + turn * Vector3(0.9, 0.2, 0.0)
				world.air.put(air, foot, NightScene.bubbles_high(foot), 2.1, SeaAir.STREAM, "to the pebbles")
			_mind_the_lamps(i, delta, now)
			close = i if close < 0 or away < from.distance_to(_spots[close]) else close
		elif away < NightScene.FAR * 1.6:
			if drawn:
				_made(i)
		else:
			shy[i] = 0.0
			_lit[i] = 0.0
			_dark[i] = 99.0
			if _scenes.has(i):
				_scenes[i].queue_free()
				_scenes.erase(i)
			if world.air.has(air):
				world.air.drop(air)
		if _scenes.has(i):
			_scenes[i].visible = away < NightScene.FAR and from.y < 4.0
	if close >= 0:
		_from_shore(me, close, now)
		_watch(me, close, now)
	elif not _seen.is_empty():
		_seen.clear()


## Models one more thing for a place somebody is on their way to, or all that's left when they're
## there already. True when nothing is missing.
func _made(i: int, now := false) -> bool:
	if not _to_make.has(i):
		_to_make[i] = NightScene.shapes(i)
	var left: Array = _to_make[i]
	while not left.is_empty():
		(left.pop_front() as Callable).call()
		if not now:
			break
	return left.is_empty()


func watching() -> int:
	return int(_seen.get("place", -1))


## [who, where, which way] of every lamp that's on: in a paw, on a head or on a ship. Rooms and
## glowing things don't count: nobody minds a lit window.
func _lamps() -> Array:
	var out: Array = []
	for p: Player in world.players.values():
		if p.lamp and p.boat() == null:
			out.append([p.id, p.eye(), p.look_basis() * Vector3.FORWARD])
	for ship: Ship in world.shipyard.ships.values():
		if ship.lamp and ship.berth in [Ship.Berth.FREE, Ship.Berth.HUNG]:
			out.append([-1 - ship.id, ship.global_position + ship.basis * ship.lamp_at(), -ship.global_basis.z])
	return out


func _mind_the_lamps(i: int, delta: float, now: float) -> void:
	var middle := _spots[i] + Vector3.UP * 2.4
	var on := now >= 0.0 and _lamps().any(func(lamp: Array) -> bool: return _lights_up(lamp[1], lamp[2], middle))
	var before := _lit[i]
	_lit[i] = _lit[i] + delta if on else 0.0
	if on and _lit[i] > SCARED:
		_dark[i] = 0.0
		if world.me.eye().distance_to(_spots[i]) < TOLD:       # also for a lamp that was on long before we came this close
			var ours := _our_lamp()
			if not _told.has("shy" if ours else "shy2"):
				_said_shy = Time.get_ticks_msec() + 2600
			_say("shy" if ours else "shy2", "They're shy of the light. %s turns yours off" % Controls.key("lamp") if ours else "They're shy of the light. Somebody's lamp is on")
			if before <= SCARED:
				Sfx.play_at("night_hush", _spots[i] + Vector3.UP * 2.0, -12.0, 1.0, 30.0)
	elif not on:
		_dark[i] = minf(99.0, _dark[i] + delta)


## Is it the one we can turn off ourselves: on our head, or the lantern of a ship we steer?
func _our_lamp() -> bool:
	var ship := world.me.boat()
	return world.me.lamp if ship == null else ship.lamp and ship.crew[0] == world.me.id


static func _lights_up(from: Vector3, way: Vector3, middle: Vector3) -> bool:
	var to := middle - from
	var far := to.length()
	if far > LAMP_FAR:
		return false
	return far < 4.0 or way.normalized().angle_to(to) - asin(clampf(4.5 / far, 0.0, 1.0)) < 0.45


func _say(key: String, words: String) -> void:
	if not _told.has(key) and world.me != null:
		_told[key] = true
		world.me.angler.message.emit(words)


# ------------------------------------------------------------------ who has watched

## We're close to one. By day it's named once a visit, for whoever comes in a ship or a room.
func _watch(me: Player, i: int, now: float) -> void:
	var near_ := me.eye().distance_to(_spots[i] + Vector3.UP * 2.0) < NightPlaces.WATCH
	var id: String = NightPlaces.LIST[i].id
	if near_ and now < 0.0 and not me.under and me.eye().y < -1.0 and not Save.nights.seen.has(id):
		_say("day%d" % i, "Something wakes here at night")
	if now < 0.0 or me.frozen or me.asleep:
		return
	var round_ := Vector2i(Clock.day(), NightPlaces.number())
	if _seen.get("place", -1) != i or _seen.get("round", Vector2i.ZERO) != round_:
		_seen = {"place": i, "round": round_, "seconds": 0.0, "at": Clock.now, "done": false}
	var passed := clampf(Clock.now - float(_seen.at), 0.0, 2.0)
	_seen.at = Clock.now
	if near_ and now >= NightPlaces.HIGH.x and now <= NightPlaces.HIGH.y and shy[i] < 0.5:
		_seen.seconds += passed
	var enough := (NightPlaces.HIGH.y - NightPlaces.HIGH.x) * NightPlaces.round_long() * NightPlaces.EASY
	if near_ and not _seen.done and _seen.seconds >= enough and now >= NightPlaces.HIGH.y - 0.04:
		_seen.done = true
		saw(i, me)


## Somebody who has seen none of them stands on the pier or a beach and looks at the glow: a word
## about it, once, or they take it for something wrong with the picture.
func _from_shore(me: Player, i: int, now: float) -> void:
	if now < 0.30 or now > 0.80 or not Save.nights.seen.is_empty() or me.under or me.eye().y < 0.8 or shy[i] > 0.4 or not Settings.now.tips:
		return
	var to := _spots[i] - me.eye()
	if to.length() < 80.0 and to.normalized().dot(me.look_basis() * Vector3.FORWARD) > 0.90 and me.line != Player.Line.FIGHT:
		_say("shore", "Something glows on the sea floor over there")


## This player has seen that one's high point.
func saw(i: int, me: Player) -> void:
	var id: String = NightPlaces.LIST[i].id
	var card: String = NightCards.KIND + id
	var row: Dictionary = Save.nights.seen.get(id, {"day": 0, "with": false})
	var first: bool = not Save.nights.seen.has(id)
	var again: bool = int(row.day) != Clock.day()
	# Together with whoever we belong with, the card remembers it.
	var mate: Player = world.players.get(world.together.pairs.mate())
	if mate != null and not mate.asleep and Together.where(mate).distance_to(_spots[i]) < NightPlaces.WATCH + 4.0:
		row["with"] = true
	row["day"] = Clock.day()
	Save.nights.seen[id] = row
	if again and Save.count(card) == 0:
		_owed(card)
	if first and Save.nights.seen.size() == NightPlaces.size() and not Save.nights.globe:
		Save.nights.globe = true
		_owed(NightGlobe.KIND)
	Save.touch()
	_owe(me)


func _owed(item: String) -> void:
	if not Save.nights.owed.has(item):
		Save.nights.owed.append(item)


## Into the pack as soon as there's room for it, so nothing is lost to a full one.
func _owe(me: Player) -> void:
	if Save.nights.owed.is_empty() or me.frozen:
		return
	var item: String = Save.nights.owed[0]
	if not Items.LIST.has(item):
		Save.nights.owed.pop_front()
		return
	if not Save.room_for({item: 1}):
		_say("full", "Your pack is full. Make room and there's a card for it")
		return
	Save.nights.owed.pop_front()
	world.base.gave.emit({item: 1})
	Sfx.play("night_card", -7.0)
	if item == NightGlobe.KIND:
		me.angler.message.emit("All six. This one's for your shelf")
	else:
		me.angler.message.emit("A picture of tonight. Hang it up or give it to somebody" if Save.nights.seen.size() == 1 else "A picture of tonight for you")


## Only what a player may have seen, whatever is in the file.
static func tidy(raw: Variant) -> Dictionary:
	var out := {"seen": {}, "owed": [], "globe": false}
	if raw is not Dictionary:
		return out
	out.globe = raw.get("globe") == true
	var seen: Variant = raw.get("seen")
	if seen is Dictionary:
		for id: Variant in seen:
			if id is String and NightPlaces.index_of(id) >= 0 and seen[id] is Dictionary:
				var day: Variant = seen[id].get("day", 0)
				out.seen[id] = {"day": clampi(int(day), 0, 1_000_000_000) if day is int or day is float and is_finite(day) else 0, "with": seen[id].get("with") == true}
	var owed: Variant = raw.get("owed")
	if owed is Array:
		for item: Variant in owed.slice(0, NightPlaces.size() + 1):
			if item is String and (NightCards.ours(item)) and not out.owed.has(item):
				out.owed.append(item)
	return out


# ------------------------------------------------------------------ the school answers

## Lamps that go on and off again near the squid. Short ones are words.
func _blinking() -> void:
	var middle := _spots[NightPlaces.SCHOOL] + Vector3.UP * 2.4
	var lit := {}
	for lamp: Array in _lamps():
		if _lights_up(lamp[1], lamp[2], middle):
			lit[lamp[0]] = true
			if not _lamp_on.has(lamp[0]):
				_lamp_on[lamp[0]] = Clock.now
	for who: int in _lamp_on.keys():
		if lit.has(who):
			continue
		var since: float = _lamp_on[who]
		_lamp_on.erase(who)
		if Clock.now - since < SCARED + 0.2 and _answer_at < 0.0:
			_blinks.append(Vector2(since, Clock.now))
			if _blinks.size() > BLINKS:
				_blinks.pop_front()
	if _answer_at < 0.0 and not _blinks.is_empty() and _lamp_on.is_empty() and Clock.now - _blinks[-1].y > PAUSE:
		_answer.clear()
		var from := _blinks[0].x
		for b in _blinks:
			_answer.append(Vector2(b.x - from, maxf(b.y - from, b.x - from + 0.30)))
		_blinks.clear()
		_answer_at = Clock.now + 0.35
		Sfx.play_at("night_reply", _spots[NightPlaces.SCHOOL] + Vector3.UP * 3.0, -9.0, 1.0, 34.0)


## How bright they answer right now, 0 to 1.
func _reply() -> float:
	if _answer_at < 0.0:
		return 0.0
	var t := Clock.now - _answer_at
	if t > _answer[-1].y + 0.6:
		_answer_at = -1.0
		if not _taught:
			_taught = true
			_say("school", "They said it back")
		return 0.0
	var lit := 0.0
	for b in _answer:
		lit = maxf(lit, smoothstep(b.x, b.x + 0.12, t) * (1.0 - smoothstep(b.y, b.y + 0.22, t)))
	return lit


func _listens() -> float:
	return 1.0 if _answer_at >= 0.0 or not _blinks.is_empty() else 0.0


func answering() -> bool:
	return _answer_at >= 0.0


# ------------------------------------------------------------------ what you hear

## True while one of them sings close by, so the quiet music makes room.
func sings() -> bool:
	return _playing >= 0


func _hear(_delta: float, now: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var i := -1
	if now >= 0.0 and cam != null and world.me != null:
		var best := HEARD
		for n in _close:
			var far := cam.global_position.distance_to(_spots[n])
			if far < best and cam.global_position.y < 2.0:
				best = far
				i = n
	if i != _playing:
		_playing = i
		if i < 0:
			_quiet()
			return
		if _player == null:
			_player = AudioStreamPlayer3D.new()
			_player.bus = "Nature"
			_player.unit_size = 11.0
			_player.max_distance = HEARD + 6.0
			add_child(_player)
		_player.stream = _song(i)
		_player.global_position = _spots[i] + Vector3.UP * 3.0
		_player.volume_db = -50.0
	if i < 0:
		return
	# Louder toward the high point, and only a hum while they're shy.
	var on := smoothstep(0.02, 0.16, now) * (1.0 - smoothstep(0.86, 0.97, now))
	var level := lerpf(-30.0, float(LOUD[i]) - 3.0 * (1.0 - smoothstep(0.45, 0.60, now)), on) - 14.0 * shy[i]
	_player.volume_db = level
	if _player.stream == null:
		return
	var at := fposmod(now * NightPlaces.round_long(), _player.stream.get_length())
	if on > 0.01 and not _player.playing:
		_player.play(at)
	elif on <= 0.0 and _player.playing:
		_player.stop()
	elif _player.playing and absf(_player.get_playback_position() - at) > 0.4 and absf(_player.get_playback_position() - at) < _player.stream.get_length() - 0.4:
		_player.seek(at)                 # the singers and the song stay together
	if i == NightPlaces.BURST and _scenes.has(i):
		_pops(now)


## Each firework opens with a soft low note of its own.
func _pops(now: float) -> void:
	if _popped > now or now - _popped > 0.05:
		_popped = now
		return
	var n := 0
	for when: float in _scenes[NightPlaces.BURST].burst_times():
		if when > _popped and when <= now and shy[NightPlaces.BURST] < 0.5:
			var from: Vector4 = _scenes[NightPlaces.BURST]._bursts[n]
			Sfx.play_at("night_bloom", _spots[NightPlaces.BURST] + Vector3(from.x, from.y, from.z), -9.0, [1.0, 1.122, 0.891, 1.26, 1.335, 0.749, 1.498, 0.841][n % 8], 52.0)
		n += 1
	_popped = now


static var _songs := {}
static var _squares := {}


static func _song(i: int) -> AudioStream:
	if not _songs.has(i):
		var s: AudioStreamWAV = load("res://assets/sounds/%s.wav" % SOUNDS[i])
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		_songs[i] = s
	return _songs[i]
