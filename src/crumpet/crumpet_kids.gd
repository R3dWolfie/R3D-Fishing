class_name CrumpetKids
extends RefCounted
## The three small turtles on Crumpet's back, the size of a pillow. They toddle about, tip over
## and get up again, come along after a vegetable, and now and then plop into the sea and swim
## once round the shell. The host moves them, everybody close by hears where they are.

enum { SIT, WALK, TIP, FOLLOW, SEA, SLEEP }

const SEND := 0.2
const NEAR := 95.0
const TODDLE := 0.42
const HURRY := 1.0
const PADDLE := 0.9
const TIPPED := 3.4
const REACH := 3.0
const NEST := [Vector2(-1.02, 0.50), Vector2(-0.42, 0.98), Vector2(-0.30, 0.22)]      # asleep in a heap by the tree
const SKINS := [Color("a9c98a"), Color("b7c27e"), Color("94c0a0")]
const SHELLS := [Color("d08f5c"), Color("c9785a"), Color("b99a55")]


class Kid:
	var at := Vector2.ZERO
	var yaw := 0.0
	var state := SIT
	var left := 1.0
	var goal := Vector2.ZERO
	var round := 0.0                   # how far round the shell
	var node: Node3D
	var feet: Array[Node3D] = []
	var head: Node3D
	var seen := Vector2.ZERO           # as it's drawn
	var seen_yaw := 0.0
	var high := 0.0
	var step := 0.0
	var roll := 0.0
	var glad := 0.0


var c: Crumpet
var all: Array[Kid] = []
var _send_left := 0.0
var _rng := RandomNumberGenerator.new()


func _init(who: Crumpet) -> void:
	c = who
	for i in 3:
		all.append(Kid.new())
	reset()


func reset() -> void:
	_rng.seed = 7
	for i in 3:
		var k := all[i]
		k.at = NEST[i] + Vector2(0.3, 0.2)
		k.seen = k.at
		k.yaw = i * 2.1
		k.state = SIT
		k.left = 1.0 + i * 1.7


# ------------------------------------------------------------------ on the host

func live(delta: float) -> void:
	for i in 3:
		_live(all[i], i, delta)
	_send_left -= delta
	if _send_left <= 0.0:
		_send_left = SEND
		var where := PackedFloat32Array()
		for k in all:
			where.append_array([k.at.x, k.at.y, k.yaw, k.state])
		for peer: int in c.multiplayer.get_peers():
			var p: Player = c.world.players.get(peer)
			if p != null and p.net_position.distance_squared_to(c.global_position) < NEAR * NEAR:
				c._kids_are.rpc_id(peer, where)


func send_to(peer: int) -> void:
	var where := PackedFloat32Array()
	for k in all:
		where.append_array([k.at.x, k.at.y, k.yaw, k.state])
	c._kids_are.rpc_id(peer, where)


static func _free(p: Vector2) -> bool:
	return (p / CrumpetHull.HALF).length() < 0.86 and p.distance_to(CrumpetHull.PUDDLE) > CrumpetHull.PUDDLE_R + 0.5 and p.distance_to(CrumpetHull.TREE) > 0.95


func _somewhere() -> Vector2:
	for i in 12:
		var p := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 0.8 * CrumpetHull.HALF
		if _free(p):
			return p
	return NEST[0]


## Somebody on the shell with a vegetable in their paw.
func _tempting(k: Kid) -> Vector2:
	var best := Vector2.INF
	var least := 7.5
	for p: Player in c.world.players.values():
		if p.held != "item" or not CrumpetData.likes(p.held_item) or c.yard.aboard(p.id) != c or not p.deck.up:
			continue
		var at := Vector2(p.deck.at.x, p.deck.at.z)
		if CrumpetWalk.on_neck(p.deck.at):
			continue
		if at.distance_to(k.at) < least:
			least = at.distance_to(k.at)
			best = at
	return best


func _live(k: Kid, i: int, delta: float) -> void:
	k.left -= delta
	var night := c.face.asleep()
	var bait := _tempting(k) if not night and k.state in [SIT, WALK, FOLLOW] else Vector2.INF
	if bait.is_finite():
		k.state = FOLLOW
		var side := (k.at - bait).normalized() if k.at.distance_to(bait) > 0.05 else Vector2.RIGHT
		k.goal = bait + side.rotated((i - 1) * 0.5) * 0.85
	elif k.state == FOLLOW:
		k.state = SIT
		k.left = 1.5
	match k.state:
		SLEEP:
			if not night:
				k.state = SIT
				k.left = 1.0 + i
		SIT:
			if night:
				k.goal = NEST[i]
				if k.at.distance_to(k.goal) < 0.12:
					k.state = SLEEP
				else:
					k.state = WALK
					k.left = 30.0
			elif k.left <= 0.0:
				k.state = WALK
				k.left = 14.0
				k.goal = _somewhere()
				if _rng.randf() < 0.13:
					# Off to the edge, and in it goes.
					k.goal = k.goal.normalized() * 30.0
		WALK:
			if _toddle(k, HURRY if night else TODDLE, delta) or k.left <= 0.0:
				k.state = SIT
				k.left = _rng.randf_range(2.0, 7.0)
			elif k.state == WALK and not night and _rng.randf() < delta * 0.035:
				k.state = TIP
				k.left = TIPPED
			elif (k.at / CrumpetHull.HALF).length() > 0.99:
				k.state = SEA
				k.round = atan2(k.at.x / CrumpetHull.HALF.x, k.at.y / CrumpetHull.HALF.y)
				k.left = _rng.randf_range(30.0, 55.0)
				c._kid_plop.rpc(i)
		TIP:
			if k.left <= 0.0:
				k.state = WALK                     # up again, and on to where it was going
				k.left = 12.0
		FOLLOW:
			_toddle(k, HURRY, delta)
		SEA:
			# Round the shell and back up where it's low.
			var wide := CrumpetHull.HALF + Vector2.ONE * 1.5
			var was := k.at
			k.round += delta * PADDLE / 7.6
			var on := Vector2(sin(k.round) * wide.x, cos(k.round) * wide.y)
			# In front it goes round the head as well.
			if on.y < -5.0:
				on.y -= 5.7 * (1.0 - smoothstep(1.0, 4.6, absf(on.x)))
			k.at = k.at.move_toward(on, delta * PADDLE * 1.6)
			var way := k.at - was
			if way.length_squared() > 0.0000001:
				k.yaw = lerp_angle(k.yaw, atan2(-way.x, -way.y), 1.0 - exp(-5.0 * delta))
			if (k.left <= 0.0 or night) and absf(k.at.x) < 1.0 and k.at.y > 7.0:
				k.at.y = 7.5                       # up over the low edge
				k.state = WALK
				k.left = 12.0
				k.goal = Vector2(_rng.randf_range(-1.0, 1.0), 4.0)


## A step towards its goal, round the puddle and the tree. True when it's there.
func _toddle(k: Kid, pace: float, delta: float) -> bool:
	var to := k.goal - k.at
	if to.length() < 0.10:
		return true
	var way := to.normalized()
	for lump: Array in [[CrumpetHull.PUDDLE, CrumpetHull.PUDDLE_R + 0.45], [CrumpetHull.TREE, 0.9]]:
		var off: Vector2 = k.at - lump[0]
		if off.length() < float(lump[1]) + 0.25 and way.dot(off) < 0.0:
			var along := off.orthogonal().normalized()
			way = along * (1.0 if along.dot(way) >= 0.0 else -1.0) + off.normalized() * clampf(float(lump[1]) + 0.1 - off.length(), 0.0, 0.5)
			way = way.normalized()
	for other in all:
		if other != k and other.state != SEA:
			var off := k.at - other.at
			if off.length() < 0.55 and off.length() > 0.01:
				way = (way + off.normalized() * 0.9).normalized()
	k.yaw = rotate_toward(k.yaw, atan2(-way.x, -way.y), delta * 2.6)
	var ahead := Vector2(-sin(k.yaw), -cos(k.yaw))
	# Slower close to it, or it would go round and round it.
	k.at += ahead * pace * delta * clampf(ahead.dot(way), 0.10, 1.0) * clampf(to.length() / 0.7, 0.25, 1.0)
	return false


## Host: somebody would like to pet one.
func petted(peer: int, who: Player, data: Dictionary) -> void:
	var n: Variant = data.get("n")
	if n is int and n >= 0 and n < 3 and Shipyard.near(who, _place(all[n].at, all[n].state), REACH + 1.2):
		c._kid_glad.rpc(n, peer)


# ------------------------------------------------------------------ for everybody

func hear(where: PackedFloat32Array) -> void:
	if where.size() != 12:
		return
	for i in 3:
		var k := all[i]
		k.at = Vector2(where[i * 4], where[i * 4 + 1])
		k.yaw = where[i * 4 + 2]
		k.state = clampi(int(where[i * 4 + 3]), SIT, SLEEP)


func glad(n: int) -> void:
	all[n].glad = 2.4
	if not Net.dedicated:
		Sfx.play_at("crumpet_small", _place(all[n].at, all[n].state), -12.0, 1.0 + 0.09 * n, 22.0)


func plop(n: int) -> void:
	if not Net.dedicated:
		Sfx.play_at("plop", _place(all[n].at, SEA), -8.0, 1.2, 26.0)


func _place(at: Vector2, state: int) -> Vector3:
	return c.drawn() * Vector3(at.x, _ground(at, state) + 0.12, at.y)


func _ground(at: Vector2, state: int) -> float:
	return -0.16 if state == SEA or not CrumpetWalk.inside(at, -0.1) else CrumpetHull.height(at.x, at.y)


## The one we look at, close enough to touch, or -1.
func aimed(who: Player) -> int:
	var best := -1
	var most := 0.955
	for i in 3:
		var k := all[i]
		var to := _place(k.seen, k.state) - who.eye()
		if to.length() > REACH:
			continue
		var straight := to.normalized().dot(who.look_basis() * Vector3.FORWARD)
		if straight > most:
			most = straight
			best = i
	return best


func dress(body: Node3D) -> void:
	for i in 3:
		var k := all[i]
		k.node = Node3D.new()
		body.add_child(k.node)
		CrumpetModel._show(k.node, "kid%d" % i, _body_of.bind(i))
		k.head = CrumpetModel._show(k.node, "kid_head%d" % i, _head_of.bind(i), "skin", Vector3(0, 0.155, -0.235))
		for side: float in [-1.0, 1.0]:
			for front: float in [-1.0, 1.0]:
				k.feet.append(CrumpetModel._show(k.node, "kid_foot%d" % i, _foot_of.bind(i), "skin", Vector3(0.185 * side, 0.075, 0.13 * front)))
		for part: Node in k.node.get_children():
			Settings.draw_until(part as GeometryInstance3D, 75.0)


static func _body_of(s: Soft, i: int) -> void:
	s.ball(Vector3(0, 0.090, 0), Vector3(0.226, 0.125, 0.266), CrumpetModel.PALE, Basis.IDENTITY, 9)
	s.ball(Vector3(0, 0.185, 0), Vector3(0.255, 0.175, 0.295), SHELLS[i], Basis.IDENTITY, 12)
	s.ring(Vector3(0, 0.155, 0), Vector2(0.252, 0.292), 0.036, SHELLS[i].lightened(0.16))
	# Its plates are cushions already, with a first bit of moss.
	for n in 6:
		var a := TAU * n / 6.0
		s.ball(Vector3(sin(a) * 0.138, 0.318, cos(a) * 0.160), Vector3(0.070, 0.030, 0.076), SHELLS[i].lightened(0.13), Basis(Quaternion(Vector3.UP, Vector3(sin(a) * 0.55, 1, cos(a) * 0.5).normalized())), 7)
	s.ball(Vector3(0, 0.352, 0), Vector3(0.076, 0.034, 0.082), CrumpetModel.MOSS[i], Basis.IDENTITY, 7)
	s.drop(Vector3(0, 0.12, 0.25), Vector3(0, 0.10, 0.375), 0.042, 0.035, SKINS[i], false, Vector3.UP)
	if i == 1:
		s.flower(Vector3(0.03, 0.40, 0.01), 0.055, Color("fbf6ea"), Color("f7c23a"), Basis(Vector3.RIGHT, PI / 2))


static func _head_of(s: Soft, i: int) -> void:
	s.ball(Vector3(0, 0.0, 0.03), Vector3(0.085, 0.075, 0.11), SKINS[i], Basis.IDENTITY, 7)
	s.ball(Vector3(0, 0.055, -0.095), Vector3(0.138, 0.122, 0.135), SKINS[i], Basis.IDENTITY, 11)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(0.082 * side, 0.082, -0.185), Vector3(0.036, 0.043, 0.026), Color("33221e"), Basis(Vector3.UP, -0.4 * side), 7)
		s.ball(Vector3(0.076 * side, 0.098, -0.209), Vector3(0.012, 0.014, 0.008), MeshKit.glow(Color("fffdf6"), 0.25), Basis.IDENTITY, 5)
		s.ball(Vector3(0.108 * side, 0.030, -0.165), Vector3(0.030, 0.020, 0.018), CrumpetModel.BLUSH, Basis(Vector3.UP, -0.6 * side), 6)
	s.arc(Transform3D(Basis.IDENTITY, Vector3(0, 0.052, -0.228)), Vector2(0.034, 0.026), PI * 1.15, PI * 1.85, 0.0065, CrumpetModel.INK, 6)


static func _foot_of(s: Soft, i: int) -> void:
	s.ball(Vector3(0, -0.015, 0), Vector3(0.068, 0.066, 0.075), SKINS[i].darkened(0.04), Basis.IDENTITY, 7)


func show(delta: float) -> void:
	var ease_in := 1.0 - exp(-9.0 * delta)
	for i in 3:
		var k := all[i]
		var before := k.seen
		k.seen = k.at if k.seen.distance_to(k.at) > 3.0 else k.seen.lerp(k.at, ease_in)
		k.seen_yaw = lerp_angle(k.seen_yaw, k.yaw, ease_in)
		var pace := (k.seen - before).length() / maxf(delta, 0.001)
		k.step += delta * (2.0 + 19.0 * minf(pace, 1.2)) * float(pace > 0.05)
		k.glad = maxf(0.0, k.glad - delta)
		var sea := k.state == SEA
		var ground := _ground(k.seen, k.state)
		if sea:
			ground = Ocean.height(c.global_position.x, c.global_position.z) * 0.3 - 0.19 + 0.03 * sin(Clock.now * 2.0 + i)
		k.high = lerpf(k.high, ground, 1.0 - exp(-(12.0 if not sea else 5.0) * delta))
		k.roll = lerpf(k.roll, float(k.state == TIP), 1.0 - exp(-(5.0 if k.state == TIP else 7.0) * delta))
		var up := Vector3.UP if sea else CrumpetHull.up(k.seen.x, k.seen.y)
		var lean := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, k.seen_yaw)
		var waddle := sin(k.step) * 0.09 * minf(pace * 2.0, 1.0)
		var kick := sin(Clock.now * 9.0 + i) * 0.13 * k.roll
		var hop := absf(sin(k.glad * 7.0)) * 0.13 * minf(k.glad, 1.0)
		var over := k.roll * PI
		# Tipped it lies on the round of its shell.
		var lift := Vector3(0, 0.36 * k.roll + hop, 0)
		k.node.transform = Transform3D(lean * Basis(Vector3.BACK, over + waddle + kick) * Basis(Vector3.UP, sin(k.glad * 9.0) * 0.22 * minf(k.glad, 1.0)), Vector3(k.seen.x, k.high, k.seen.y) + lean * lift)
		var asleep := k.state == SLEEP
		k.head.position = Vector3(0, 0.155 - 0.06 * float(asleep), -0.235 + 0.09 * float(asleep))
		k.head.rotation = Vector3(0.10 * sin(Clock.now * 1.1 + i * 2.0) * float(not asleep) + 0.25 * minf(k.glad, 1.0), 0.22 * sin(Clock.now * 0.7 + i * 1.7) * float(not asleep), 0)
		for f in 4:
			var beat := k.step + (0.0 if f in [0, 3] else PI)
			var foot := k.feet[f]
			var side := -1.0 if f < 2 else 1.0
			var front := -1.0 if f % 2 == 0 else 1.0
			var wave := sin(Clock.now * 12.0 + f * 1.9) * k.roll
			foot.position = Vector3(0.185 * side, 0.075 + maxf(0.0, sin(beat)) * 0.035 * minf(pace * 2.0, 1.0) + 0.02 * wave, 0.13 * front + cos(beat) * 0.045 * minf(pace * 2.0, 1.0) + 0.04 * wave)
