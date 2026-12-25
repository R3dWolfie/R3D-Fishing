class_name DawnBeach
extends Node3D
## Waking up on the beach of the home bay: wet, with a bundle beside us and the hat out in the
## shallows. The host says who lies where, so the others see them lie there. And for worlds that
## began at sea, the bow of the small boat, which stays in the sand for good. It has room for one.

## Side by side on the sand, east of the pier: from there one sees the pier, the shop and the lighthouse.
const SPOTS := [Vector2(11.4, -26.3), Vector2(13.0, -26.0), Vector2(12.1, -24.7), Vector2(14.6, -25.1), Vector2(10.4, -24.6), Vector2(13.7, -23.7), Vector2(16.1, -24.2), Vector2(11.6, -23.2)]
const BOW := Vector2(8.9, -27.2)
const OPEN := 4.6                       # seconds until the eyes are open
const LIE := 11.0                       # and so long we lie there at most
const UP := 1.7

var dawn: Dawn
var waking := false
var lying := {}                         # who -> {spot, hat, sack}
var bow: Node3D
var _t := 0.0
var _rise := -1.0
var _props := {}                        # who -> {hat: Node3D, sack: Node3D}
var _tidy_left := 5.0


func _ready() -> void:
	process_priority = 40                # after the players, before what's drawn for all of it


func reset() -> void:
	waking = false
	_rise = -1.0
	for who: int in _props.keys():
		_drop(who)
	lying.clear()
	if bow != null:
		bow.queue_free()
		bow = null


## Host: this one wakes up on the beach.
func wash(peer: int) -> void:
	var used := []
	for who: int in lying:
		if who != peer:
			used.append(int(lying[who].spot))
	var spot := 0
	while used.has(spot):
		spot += 1
	_washed(peer, spot, true)
	for other: int in multiplayer.get_peers():
		if Net.roster.has(other):
			_washed.rpc_id(other, peer, spot, true)


func send_to(peer: int) -> void:
	for who: int in lying:
		if who != peer:
			_washed.rpc_id(peer, who, lying[who].spot, false)
			_took.rpc_id(peer, who, lying[who].hat, lying[who].sack)
	_named.rpc_id(peer, dawn.whose)


@rpc("authority", "reliable")
func _named(whose: String) -> void:
	dawn.whose = whose
	if not dawn.running():
		show_bow()


@rpc("authority", "reliable")
func _washed(peer: int, spot: int, now: bool) -> void:
	_drop(peer)
	lying[peer] = {"spot": spot, "hat": true, "sack": true, "since": Clock.now}
	if not Net.dedicated:
		_lay_out(peer)
	var me := dawn.world.me
	if not now or me == null or peer != me.id:
		return
	waking = true
	Save.tally_most("dawn", 1)
	_t = 0.0
	_rise = -1.0
	me.angler.cancel()
	me.frozen = false
	me.teleport(place(spot))
	me.swimming = false
	me.asleep = true
	me.lamp = false
	me.rest_paws()
	var to := Vector3(-30.0, 0, -29.5) - me.global_position
	me.yaw = atan2(-to.x, -to.z)
	me.pitch = 0.02
	Sfx.play("dawn_gulls", -8.0)


func place(spot: int) -> Vector3:
	var at: Vector2 = SPOTS[spot % SPOTS.size()] + Vector2(0.5, 0.45) * (spot / SPOTS.size())
	return Vector3(at.x, dawn.world.terrain.height(at.x, at.y) + 0.05, at.y)


## Out where it's knee-deep, near whoever lost it.
func _afloat(spot: int) -> Vector3:
	var x: float = [10.6, 11.9, 12.6, 6.9, 9.9, 4.2, 3.2, 11.2][spot % SPOTS.size()] + 0.3 * (spot / SPOTS.size())
	var z := -27.0
	while z > -48.0 and dawn.world.terrain.height(x, z) > -0.40 - 0.08 * (spot % 3):
		z -= 0.1
	return Vector3(x, 0, z)


func _hat_of(peer: int) -> Array:
	var look := Net.character_of(Net.roster.get(peer, {}))
	return look.get("wear", {}).get("hat", [])


func _lay_out(peer: int) -> void:
	var spot: int = lying[peer].spot
	var at := place(spot)
	var sack := MeshInstance3D.new()
	sack.mesh = DawnBoatModel.bundle()
	sack.material_override = Scenery.material()
	add_child(sack)
	sack.position = at + Vector3(-2.1, 0, 1.15)
	sack.position.y = dawn.world.terrain.height(sack.position.x, sack.position.z) - 0.04
	sack.rotation = Vector3(0.12, 0.7 + spot, 0.18)
	var hat := DawnBoatModel.hat(_hat_of(peer))
	add_child(hat)
	hat.position = _afloat(spot)
	hat.position.y = Ocean.height(hat.position.x, hat.position.z)
	_props[peer] = {"hat": hat, "sack": sack}


func _drop(peer: int) -> void:
	for node: Node3D in _props.get(peer, {}).values():
		node.queue_free()
	_props.erase(peer)


@rpc("any_peer", "reliable")
func _takes(what: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and lying.has(peer) and what in ["hat", "sack"]:
		_give(peer, what)


## Host: it's theirs again.
func _give(peer: int, what: String) -> void:
	var row: Dictionary = lying[peer]
	row[what] = false
	_took(peer, row.hat, row.sack)
	for other: int in multiplayer.get_peers():
		if Net.roster.has(other):
			_took.rpc_id(other, peer, row.hat, row.sack)


@rpc("authority", "reliable")
func _took(peer: int, hat: bool, sack: bool) -> void:
	if not lying.has(peer):
		return
	lying[peer].hat = hat
	lying[peer].sack = sack
	for what: String in ["hat", "sack"]:
		var node: Node3D = _props.get(peer, {}).get(what)
		if node != null and not lying[peer][what]:
			node.queue_free()
			_props[peer].erase(what)
	if not hat:
		var p: Player = dawn.world.players.get(peer)
		if p != null:
			p._dress_rod()               # and it's back on


# ------------------------------------------------------------------ waking up

func wake_hands() -> void:
	if _t < OPEN * 0.75 or _rise >= 0.0:
		return
	for key: String in ["interact", "reel", "up", "sprint"]:
		if Controls.tapped(key):
			_rise = 0.0
	if Controls.move_vector() != Vector2.ZERO or _t > LIE:
		_rise = 0.0


func _process(delta: float) -> void:
	_bob(delta)
	_tidy_left -= delta
	if _tidy_left < 0.0:
		_tidy_left = 5.0
		_tidy()
	var me := dawn.world.me
	if not waking:
		return
	if me == null or not Net.active:
		waking = false
		return
	_t += delta
	if _rise < UP * 0.75:
		# So low down there's nothing to see of ourselves but the inside.
		me._critter.visible = false
		me._paws.visible = false
		me.view_rod.visible = false
	if _rise >= 0.0:
		if _rise == 0.0:
			me.asleep = false
			me.take_up_again()
			Sfx.play("dawn_aboard", -13.0, 1.15)
		_rise += delta
		if _rise >= UP:
			waking = false
			_rise = -1.0
			if Dawn.once_more:
				dawn.view.close_again()


## How shut our eyes are: they open, fall shut once more, and open.
func shut() -> float:
	if not waking:
		return 0.0
	var a := 1.0 - smoothstep(1.0, 2.0, _t) * 0.72
	a = maxf(a, 0.92 * smoothstep(2.0, 2.45, _t)) if _t < 2.6 else 0.92 * (1.0 - smoothstep(2.6, OPEN, _t))
	return clampf(a, 0.0, 1.0)


## With one cheek in the sand, and then up.
func eyes(p: Player, _delta: float) -> void:
	if not waking:
		return
	var up := smoothstep(0.0, UP, _rise) if _rise >= 0.0 else 0.0
	var low := place(lying.get(p.id, {}).get("spot", 0)).y + 0.24 + 0.012 * sin(_t * 1.5)
	var high := p.camera.global_position.y if _rise >= 0.0 else low
	p.camera.global_position.y = lerpf(low, high, up) + 0.05 * sin(PI * up)
	var roll := (1.0 - up) * (1.16 + 0.02 * sin(_t * 1.5))
	p.camera.global_basis = p.camera.global_basis * Basis(Vector3.BACK, roll)


## The hats drift a little and never get away.
func _bob(_delta: float) -> void:
	for who: int in _props:
		var hat: Node3D = _props[who].get("hat")
		if hat == null or not lying.has(who):
			continue
		var home := _home_of(who)
		var t := Ocean.clock
		var at := home + Vector3(0.16 * sin(t * 0.37), 0, 0.12 * sin(t * 0.29 + 1.0))
		at.y = Ocean.height(at.x, at.z) - 0.015
		hat.position = at
		var lean := Ocean.slope(at.x, at.z, 0.3)
		hat.rotation = Vector3(-lean.y * 0.8 + 0.05 * sin(t * 1.1), 0.5 * sin(t * 0.21) + who, lean.x * 0.8 + 0.06 * sin(t * 0.9))
		var p: Player = dawn.world.players.get(who)
		if p != null and lying[who].hat and p._critter.look.get("wear", {}).has("hat"):
			var bareheaded: Dictionary = p._critter.look.duplicate(true)
			bareheaded.wear.erase("hat")
			for c: Critter in [p._critter, p._shadow] if p.local else [p._critter]:
				c.dress(bareheaded)


## Host: what nobody has picked up is gone the next day, and with whoever has left.
func _tidy() -> void:
	if not Net.active or not multiplayer.is_server():
		return
	for who: int in lying.keys():
		if not Net.roster.has(who) or Clock.day() > 1 and Clock.now - float(lying[who].get("since", 0.0)) > Clock.DAY * 0.5:
			_gone(who)
			for other: int in multiplayer.get_peers():
				if Net.roster.has(other):
					_gone.rpc_id(other, who)


@rpc("authority", "reliable")
func _gone(who: int) -> void:
	_drop(who)
	lying.erase(who)
	var p: Player = dawn.world.players.get(who)
	if p != null:
		p._dress_rod()


var _homes := {}


func _home_of(who: int) -> Vector3:
	var spot: int = lying[who].spot
	if not _homes.has(spot):
		_homes[spot] = _afloat(spot)
	return _homes[spot]


# ------------------------------------------------------------------ what lies about there

func hands(h: Hands) -> bool:
	var me := h.player
	if me.sitting or me.swimming and me.under or not me.held_item.is_empty() and me.building():
		return false
	var eye := me.eye()
	var ahead := me.look_basis() * Vector3.FORWARD
	for what: String in ["sack", "hat"]:
		var node: Node3D = _props.get(me.id, {}).get(what)
		if node == null:
			continue
		var to := node.global_position + Vector3.UP * 0.15 - eye
		if to.length() > 3.6 or ahead.dot(to.normalized()) < 0.93:
			continue
		h.prompt = "E  Take your bundle" if what == "sack" else "E  Fish out your hat"
		if Controls.tapped("interact"):
			Sfx.play("pickup" if what == "sack" else "splash", -8.0 if what == "sack" else -14.0, 1.0 if what == "sack" else 1.3)
			if multiplayer.is_server():
				_give(me.id, what)
			else:
				_takes.rpc_id(1, what)
		return true
	if bow != null and me.angler.state == Angler.State.IDLE:
		var seat := bow.global_position + Vector3.UP * 0.75
		var to := seat - eye
		if to.length() < 3.2 and ahead.dot(to.normalized()) > 0.92 and not _taken():
			h.prompt = "E  Sit on %s boat" % ("your" if dawn.whose == Net.name_of(me.id) else dawn.whose + "'s")
			if Controls.tapped("interact"):
				var pose := bow_seat()
				var out := pose.origin + pose.basis * Vector3(1.0, 0, -0.9)
				out.y = dawn.world.terrain.height(out.x, out.z) + 0.05
				me.sit_at(pose.origin, pose.basis.get_euler().y, out)
			return true
	return false


func _taken() -> bool:
	var at := bow_seat().origin
	for p: Player in dawn.world.players.values():
		if p != dawn.world.me and p.sitting and p.global_position.distance_squared_to(at) < 0.6:
			return true
	return false


## On the little deck in the bow, looking out over the bay.
func bow_seat() -> Transform3D:
	var at := bow.global_transform * Vector3(0, 0.56, -1.04)
	var out := bow.global_basis * Vector3.FORWARD
	return Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), at + Vector3.DOWN * 0.34)


## The boat lies there with its stern deep in the sand.
func show_bow() -> void:
	if bow != null:
		bow.queue_free()
		bow = null
	if dawn.whose.is_empty() or dawn.running() or not Net.active:
		return
	bow = Node3D.new()
	add_child(bow)
	var ground := dawn.world.terrain.height(BOW.x, BOW.y)
	bow.position = Vector3(BOW.x, ground - 0.42, BOW.y)
	bow.basis = Basis(Vector3.UP, 0.62) * Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, 0.36)
	if not Net.dedicated:
		DawnBoatModel.wreck(bow, dawn.whose)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for p: Vector3 in DawnBoatModel.rim(1.02):
		if p.z < 0.25:
			points.append_array([p, p * Vector3(-1, 1, 1), Vector3(p.x * 0.6, 0.0, p.z * 0.86), Vector3(-p.x * 0.6, 0.0, p.z * 0.86)])
	shape.points = points
	col.shape = shape
	body.add_child(col)
	bow.add_child(body)
