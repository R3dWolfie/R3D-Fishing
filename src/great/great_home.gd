class_name GreatHome
extends Node
## Her nest behind the rock gate, once that night is over: whether she's in, what still lies about there, who
## sleeps against her. The host decides and remembers, everybody else is told. What it looks like is GreatNest.

const AWAY := 4                      # on about one day in so many she's out
const PEARLS := [Vector3(-21, 0, 26), Vector3(38, 0, 36), Vector3(50, 0, 14), Vector3(-34, 0, 14), Vector3(22, 0, 48)]
const PEARL_WIDE := [0.62, 0.46, 0.54, 0.40, 0.50]
const PEARL_DAYS := 3                # until there's another in its place
const SCALE := Vector3(-8, 0, 47)    # where one lies that she has lost
const SCALE_DAYS := 5
const ROW := Vector3(-11, 0, 43)     # where her collection begins
const GAP := 1.15
const REACH := 3.4
const SUNK := {"umbrellas": 0.16, "tub": 0.07, "clock": 0.06, "piano": 0.05, "door": 0.05, "buoy": 0.16, "boots": 0.18, "lamp": 0.05}
const BED := -7                      # instead of the number of a bed: against her

var great: Great
var nest: GreatNest
var she := true                      # is she in?
var gone := {}                       # what somebody has taken home already
var pearls: Array = [-99, -99, -99, -99, -99]        # the day each was last taken
var scale_day := -99
var opened: Array = []               # [which eye, world time it opened]
var _day := -1
var _look_left := 1.0
var _things := {}                    # what lies there: key -> node
var _drawn := ""
var _asked := {}
var _sleep_left := 0.0


func _ready() -> void:
	name = "Home"


func _exit_tree() -> void:
	GreatNest.open = false


func reset() -> void:
	she = true
	gone.clear()
	pearls = [-99, -99, -99, -99, -99]
	scale_day = -99
	opened.clear()
	_day = -1
	_shut()


func save_state() -> Dictionary:
	return {"gone": gone.keys(), "pearls": pearls, "scale": scale_day}


func load_state(data: Variant) -> void:
	var state: Dictionary = data if data is Dictionary else {}
	gone.clear()
	var list: Variant = state.get("gone")
	if list is Array:
		for what: Variant in list:
			if what is String and GreatHoard.ALL.has(what):
				gone[what] = true
	var days: Variant = state.get("pearls")
	for i in PEARLS.size():
		pearls[i] = GreatOutside._whole(days[i] if days is Array and i < days.size() else null, -99, Clock.day() + 1, -99)
	scale_day = GreatOutside._whole(state.get("scale"), -99, Clock.day() + 1, -99)


func _state() -> Array:
	return [she, gone.keys(), pearls, scale_day]


func send_to(peer: int) -> void:
	_is.rpc_id(peer, _state())


func _tell() -> void:
	_is.rpc(_state())


@rpc("authority", "reliable", "call_local")
func _is(row: Array) -> void:
	if row.size() != 4 or row[0] is not bool:
		return
	she = row[0]
	if not multiplayer.is_server():
		load_state({"gone": row[1], "pearls": row[2], "scale": row[3]})
	_drawn = ""


# ------------------------------------------------------------------ open or not

func _process(delta: float) -> void:
	var on := Net.active and great.done and not great.showing()
	if on != GreatNest.open or on and nest == null:
		if on:
			_open()
		else:
			_shut()
	if not on:
		return
	_listen()
	if multiplayer.is_server():
		_look_left -= delta
		if _look_left <= 0.0:
			_look_left = 1.0
			_think()
	if nest == null or not nest.ready_:
		return
	if nest.home != she:
		nest.set_home(she)
	if she and great.world.me != null and GreatNest.in_hall(great.world.me.global_position):
		MovingDrawing.met()                    # whoever came into this world later
	_eyes()
	_feet()
	var now := "%s %s %s %d" % [she, gone.keys(), pearls.map(func(d: int) -> bool: return Clock.day() - d >= PEARL_DAYS), int(_scale_there())]
	if now != _drawn:
		_drawn = now
		_lay_out()


var _listens := false

## On some evenings one hears something far out (Surprises). From now on one can see what it was.
func _listen() -> void:
	var days: Variant = great.world.get("surprises")
	if _listens or days == null or not (days as Object).has_signal("far"):
		return
	_listens = true
	(days as Object).connect("far", func(what: String) -> void:
		if what == "odd_thud" and great.done:
			leap())


func leap() -> void:
	if Net.dedicated or great.showing() or great.outside.visit != null or has_node("Far"):
		return
	add_child(GreatFar.new(great.world))


func _open() -> void:
	GreatNest.open = true
	if nest == null:
		nest = GreatNest.new()
		nest.world = great.world
		add_child(nest)


func _shut() -> void:
	GreatNest.open = false
	_drawn = ""
	_things.clear()
	if nest != null:
		if great.world != null and great.world.ocean != null and great.world.ocean.mat != null:
			great.world.ocean.mat.set_shader_parameter("inland", Vector4.ZERO)
		nest.queue_free()
		nest = null


## So near that one hears her: 0 far out, 1 in there.
func near() -> float:
	if nest == null or not nest.ready_ or great.world.me == null:
		return 0.0
	var at := nest.to_local(great.world.me.global_position)
	return 1.0 - smoothstep(GreatNest.WIDE, GreatNest.FROM_GATE + 240.0, Vector2(at.x, at.z).length())


## A boat may have been left in there, and the boats are loaded first: they have to know that it's part of the map.
static func before_the_boats(data: Variant) -> void:
	GreatNest.open = data is Dictionary and data.get("done") is bool and data.done


## Host: is she in today? It only changes while nobody's there to see it, and she can't be in two places.
func _think() -> void:
	if she == in_today(Clock.day()) and _day == Clock.day() or anybody_in():
		return
	_day = Clock.day()
	var now := in_today(_day)
	if great.outside.visit != null:
		now = false
	if now != she:
		she = now
		_tell()


static func in_today(day: int) -> bool:
	return posmod(hash("in %d" % day), AWAY) != 0


func anybody_in() -> bool:
	for p: Player in great.world.players.values():
		if GreatNest.within(p.global_position.x, p.global_position.z) > 0.0:
			return true
	return false


# ------------------------------------------------------------------ what lies there

func _scale_there() -> bool:
	return Clock.day() - scale_day >= SCALE_DAYS


## Everything there is, where it belongs: key -> [where in the nest, which way].
func places() -> Dictionary:
	var out := {}
	var x := ROW.x
	for what: String in GreatHoard.ALL:
		var wide: float = GreatHoard.WIDE[what]
		x += wide * 0.5
		if not gone.has(what):
			out[what] = Vector3(x, 0, ROW.z)
		x += wide * 0.5 + GAP
	for i in PEARLS.size():
		if Clock.day() - int(pearls[i]) >= PEARL_DAYS:
			out["pearl%d" % i] = PEARLS[i]
	if _scale_there():
		out["scale"] = SCALE
	return out


func _lay_out() -> void:
	for node: Node in _things.values():
		node.queue_free()
	_things.clear()
	var list := places()
	for key: String in list:
		var at: Vector3 = list[key]
		at.y = nest.sand(at.x, at.z).x
		var node := Node3D.new()
		node.name = key.capitalize().replace(" ", "")
		nest.add_child(node)
		_things[key] = node
		node.position = at
		if not Net.dedicated:
			var model: Node3D
			if key.begins_with("pearl"):
				model = GreatNest.pearl(PEARL_WIDE[int(key.trim_prefix("pearl"))], false)
				model.position.y = 0.10
			elif key == "scale":
				model = GreatThings.model(GreatThings.SCALE)
				model.rotation = Vector3(0.34, 0.5, 0.06)
				model.position.y = -0.60            # half in the sand; the stones are for whoever puts it up at home
			else:
				model = GreatHoard.model(key)
				model.rotation.y = PI
				model.position.y = -SUNK.get(key, 0.03)
			node.add_child(model)
		if GreatHoard.SOLID.has(key):
			var body := StaticBody3D.new()
			for part: Array in GreatHoard.SOLID[key]:
				var box := BoxShape3D.new()
				box.size = part[1]
				var col := CollisionShape3D.new()
				col.shape = box
				col.position = part[0]
				body.add_child(col)
			body.rotation.y = PI
			node.add_child(body)


## What stands on the sand takes a little light away from it.
func _feet() -> void:
	nest.on_sand.clear()
	if Net.dedicated or not nest.visible:
		return
	var list := places()
	for key: String in list:
		var at: Vector3 = list[key]
		var wide: float = 2.3 if key.begins_with("pearl") else 1.15 if key == "scale" else float(GreatHoard.WIDE[key]) * 0.55
		nest.on_sand.append(Vector4(at.x, at.z, wide, 0.78 if not key.begins_with("pearl") else -0.42 * GreatNest.breath(Clock.now)))
	var back := nest.global_transform.affine_inverse()
	for p: Player in great.world.players.values():
		var at := back * p.global_position
		if nest.on_sand.size() < 25 and Vector2(at.x, at.z).length() < GreatNest.WIDE and not p.swimming:
			nest.on_sand.append(Vector4(at.x, at.z, 0.5, 0.5 * clampf(1.0 - (at.y - nest.sand(at.x, at.z).x) * 0.6, 0.0, 1.0)))
	for one in great.world.little.ones:
		if one.body != null and nest.on_sand.size() < 28 and _asleep_here():
			var at := back * one.body.global_position
			nest.on_sand.append(Vector4(at.x, at.z, 1.1, 0.5))


static func item_of(key: String) -> String:
	return GreatThings.PEARL if key.begins_with("pearl") else GreatThings.SCALE if key == "scale" else GreatThings.BUOY if key == "buoy" else GreatHoard.PIECE + key


## What somebody at `eye` who looks that way means, or "".
func aimed(eye: Vector3, look: Vector3) -> String:
	var best := ""
	var most := 0.86
	var list := places()
	for key: String in list:
		var at := nest.global_transform * (list[key] as Vector3)
		at.y = nest.sand(list[key].x, list[key].z).x + (0.12 if key.begins_with("pearl") or key in ["scale", "shoe"] else 0.7)
		var to := at - eye
		if to.length() < REACH and to.normalized().dot(look) > most:
			most = to.normalized().dot(look)
			best = key
	return best


# ------------------------------------------------------------------ what one can do there

func hands(h: Hands) -> bool:
	if nest == null or not nest.ready_:
		return false
	var who := h.player
	if GreatNest.within(who.global_position.x, who.global_position.z) < 1.0:
		return false
	var look := who.look_basis() * Vector3.FORWARD
	var key := aimed(who.eye(), look)
	if key:
		h.prompt = "E  Take " + str(Pieces.LIST[item_of(key)].name).to_lower()
		if Controls.tapped("interact") and h._cooldown <= 0.0:
			h._cooldown = 0.5
			if not Save.room_for({item_of(key): 1}):
				h._say("Your pack is full")
				return true
			who.swing()
			_take.rpc_id(1, key)
		return true
	if not she or gap(who.eye()) > 2.6 or who.swimming:
		return false
	var head := nest.head_at(Clock.now)
	var to := head.affine_inverse() * who.eye()
	if (head.basis.inverse() * look).x * signf(to.x) > 0.35:
		return false                        # away from her
	h.prompt = "E  Sleep here    RMB  Pet" if Clock.is_night() else "E  Pet"
	if Controls.tapped("pick_piece") and h._cooldown <= 0.0 or not Clock.is_night() and Controls.tapped("interact") and h._cooldown <= 0.0:
		h._cooldown = 0.8
		who.swing()
		_pet.rpc_id(1)
	elif Controls.tapped("interact") and h._cooldown <= 0.0:
		h._cooldown = 0.8
		who.asleep = true
		who.bed_id = BED
		_nap.rpc_id(1, true)
	return true


## How far that is from her cheek, about.
func gap(at: Vector3) -> float:
	var p := nest.head_at(Clock.now).affine_inverse() * at
	var z := clampf(p.z, -GreatVisit.TIP, 24.0)
	return Vector2(maxf(absf(p.x) - GreatNest.skin(p.y, z), 0.0), p.z - z).length()


func _near(peer: int, at: Vector3, reach: float) -> Player:
	var p: Player = great.world.players.get(peer)
	return p if p != null and p.eye().distance_to(at) < reach else null


@rpc("any_peer", "reliable", "call_local")
func _take(key: String) -> void:
	if not multiplayer.is_server() or nest == null or not nest.ready_:
		return
	var list := places()
	if not list.has(key):
		return
	var at := nest.global_transform * (list[key] as Vector3)
	at.y = nest.sand(list[key].x, list[key].z).x + 0.4
	var peer := Net.sender()
	if _near(peer, at, REACH + 1.4) == null:
		return
	if key.begins_with("pearl"):
		pearls[int(key.trim_prefix("pearl"))] = Clock.day()
	elif key == "scale":
		scale_day = Clock.day()
	else:
		gone[key] = true
	_yours.rpc_id(peer, item_of(key))
	_tell()
	great.world.save_world()


@rpc("authority", "reliable", "call_local")
func _yours(item: String) -> void:
	if Items.LIST.has(item):
		great.world.base.gave.emit({item: 1})
		Sfx.play("pickup", -6.0)


@rpc("any_peer", "reliable", "call_local")
func _pet() -> void:
	if not multiplayer.is_server() or nest == null or not she:
		return
	var peer := Net.sender()
	var p: Player = great.world.players.get(peer)
	if p == null or gap(p.eye()) > 5.0 or absf(Clock.now - float(_asked.get(peer, -9.0))) < 0.5:
		return
	_asked[peer] = Clock.now
	_petted.rpc(peer, Clock.now)


## She purrs in her sleep, and one eye opens to see who it is.
@rpc("authority", "reliable", "call_local")
func _petted(peer: int, at: float) -> void:
	var p: Player = great.world.players.get(peer)
	if p == null or nest == null:
		return
	if not Net.dedicated:
		var g := great.world.together.gestures
		g.burst(p.eye() + p.look_basis() * Vector3(0.25, 0.1, -1.0), true)
		if g.kind_of(peer) == Gestures.NONE:
			g._show(peer, Gestures.HUG, 0, Vector3.ZERO, at)          # as far round her as two short arms get
	if opened.is_empty() or at - float(opened[1]) > 8.0:
		var side := signf((nest.head_at(at).affine_inverse() * p.eye()).x)
		opened = [2 if side >= 0.0 else 8, at]
	nest.gaze = p.eye()
	nest.purr_at = at


func _eyes() -> void:
	nest.opens.clear()
	if not opened.is_empty():
		var open_ := GreatTimes.between(Clock.now - float(opened[1]), 1.3, 3.0, 8.0, 11.0)          # slowly, she has been asleep for a while
		if open_ > 0.0:
			nest.opens[int(opened[0])] = 0.88 * open_


# ------------------------------------------------------------------ sleeping against her

@rpc("any_peer", "reliable", "call_local")
func _nap(lies: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var base := great.world.base
	if not lies:
		if base.sleepers.get(peer, 0) == BED:
			base.sleepers.erase(peer)
			base._nodded.rpc(base.sleepers.size(), great.world.players.size())
		return
	var p: Player = great.world.players.get(peer)
	if p == null or nest == null or not she or not Clock.is_night() or gap(p.eye()) > 5.0:
		base._wake.rpc_id(peer)
		return
	base.sleepers[peer] = BED
	base._check_sleep()


func rise() -> void:
	_nap.rpc_id(1, false)


# ------------------------------------------------------------------ the three

const BY_HER := [[52.0, 19.4, 0.95], [55.4, 21.6, 2.9], [51.4, 23.0, 4.4]]        # before her face, how far to the side, which way
const IN_HOLLOW := [Vector3(14.0, 0, -13.0), Vector3(19.4, 0, -8.6), Vector3(12.8, 0, -6.4)]

## They sleep in here as long as nobody's by their raft to miss them. True when this one is shown here.
func show_kid(one: LittleOne, delta: float) -> bool:
	if nest == null or not nest.ready_ or one.body == null or not _asleep_here():
		return false
	var at: Vector3
	var turn: float
	if she:
		var row: Array = BY_HER[one.n]
		var b := GreatNest.beside(row[0], row[1])
		at = Vector3(b.x, 0, b.y)
		turn = row[2]
	else:
		at = IN_HOLLOW[one.n]
		turn = [0.6, 2.5, 4.5][one.n]
	at.y = nest.sand(at.x, at.z).x + one.body.height()
	one.body.visible = true
	one.body.global_transform = Transform3D(Basis(Vector3.UP, nest.global_rotation.y + turn), nest.global_transform * at)
	one._mood(delta, true)
	one.body.ember = 0.25
	one.body.fins = LittleBody.Fins.TUCK
	one.body.rest(3.0 if one.n > 0 else -3.0, 0.0, 1.0)
	one.seen = one.body.global_position
	return true


func _asleep_here() -> bool:
	var little := great.world.little
	if little.ones.size() < 3 or not anybody_in():
		return false
	for one in little.ones:
		if not one.carries() or little.rides[one.n].occupied() or one.doing in [LittleOne.Do.OUT, LittleOne.Do.CARRY, LittleOne.Do.PULL]:
			return false
	for p: Player in great.world.players.values():
		if little.ones.any(func(one: LittleOne) -> bool: return one.at.distance_to(p.global_position) < 170.0):
			return false
	return true
